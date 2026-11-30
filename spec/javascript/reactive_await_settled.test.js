// Issue #475: a click can wait for the page's pending debounced saves.
//
//   * A debounce timer that has not fired yet is counted (reactiveDebounceCount,
//     <html data-reactive-debouncing>), apart from the activity count, so
//     reactive:idle keeps its meaning.
//   * flushReactiveDebounces() fires every pending debounce on the page now,
//     once each; reactiveSettled() resolves once nothing is waiting or in
//     flight, with the idle edge's errors.
//   * data-reactive-await-settled on a form, its submitter or a link holds the
//     submit/click until the page is settled, then replays it; a failure in
//     that wait keeps it held. on(..., await_settled: true) waits the same way
//     before it enqueues.
//
// Run with: bun test spec/javascript
import { test, expect, mock, beforeAll, beforeEach, afterEach } from "bun:test"
import { Window } from "happy-dom"

const window = new Window({ url: "http://localhost/" })
let runtime
let ReactiveController
const SAVED = {}
const GLOBALS = ["document", "window", "Event", "CustomEvent", "MouseEvent", "MutationObserver", "fetch", "location", "navigator"]

beforeAll(async () => {
  mock.module("@hotwired/stimulus", () => ({ Controller: class {} }))
  runtime = await import("../../app/javascript/phlex/reactive/reactive_controller.js")
  ReactiveController = runtime.default
})

let controllers
let sent // action names in the order their fetch went out
let respond // (action) => response, or a promise of one
let quietConsole

const ok = () => ({
  redirected: false,
  ok: true,
  status: 200,
  headers: { get: (name) => (name.toLowerCase() === "content-type" ? "text/vnd.turbo-stream.html" : null) },
  text: () => Promise.resolve(""),
})
const failed = () => ({ redirected: false, ok: false, status: 500, headers: { get: () => "text/html" }, text: () => Promise.resolve("oops") })

beforeEach(() => {
  for (const key of GLOBALS) SAVED[key] = globalThis[key]
  globalThis.document = window.document
  globalThis.window = window
  globalThis.Event = window.Event
  globalThis.CustomEvent = window.CustomEvent
  globalThis.MouseEvent = window.MouseEvent
  globalThis.MutationObserver = window.MutationObserver
  globalThis.location = window.location
  globalThis.navigator = { onLine: true }
  window.Turbo = { renderStreamMessage: () => {} }
  sent = []
  respond = () => ok()
  // Like the real fetch, a request aborts on its signal (the request
  // timeout), so a reply that never comes does not outlive its test.
  globalThis.fetch = (_url, init) => {
    const action = actionOf(init)
    sent.push(action)
    const aborted = new Promise((_resolve, reject) =>
      init.signal?.addEventListener?.("abort", () => reject(init.signal.reason), { once: true }),
    )
    return Promise.race([Promise.resolve(respond(action)), aborted])
  }
  document.body.innerHTML = ""
  document.head.innerHTML = ""
  runtime.resetReactiveActivity()
  runtime.__resetReactiveDebouncesForTest()
  runtime.__resetReactiveAwaitSettledForTest()
  runtime.registerReactiveAwaitSettled()
  controllers = []
  quietConsole = console.error
  console.error = () => {}
})

afterEach(() => {
  console.error = quietConsole
  for (const controller of controllers) controller.disconnect?.()
  runtime.__resetReactiveAwaitSettledForTest()
  for (const [key, value] of Object.entries(SAVED)) globalThis[key] = value
})

// The action name the request carried (FormData or a JSON body).
function actionOf(init) {
  const body = init.body
  if (body?.get) return body.get("act")
  try {
    return JSON.parse(body).act
  } catch {
    return null
  }
}

const tick = (ms = 0) => new Promise((resolve) => setTimeout(resolve, ms))

function mount(id = "r", inner = '<input id="f" name="title">') {
  const holder = document.createElement("div")
  holder.innerHTML = `<div id="${id}" data-controller="reactive" data-reactive-token-value="tok">${inner}</div>`
  document.body.appendChild(holder.firstElementChild)
  const controller = new ReactiveController()
  controller.element = document.getElementById(id)
  controller.tokenValue = "tok"
  controller.connect()
  controllers.push(controller)
  return controller
}

// A debounced input trigger, as on(:save, event: "input", debounce: ms) fires it.
const type = (controller, target, ms = 500, action = "save") =>
  controller.dispatch({ target, currentTarget: target, params: { action, params: "{}", debounce: ms }, preventDefault() {} })

const marker = () => document.documentElement.hasAttribute("data-reactive-debouncing")

// --- the pending-debounce count ----------------------------------------------

test("an armed debounce is counted and marked on <html>; it leaves the count when it fires", async () => {
  const controller = mount()
  const field = document.getElementById("f")
  type(controller, field, 20)
  expect(runtime.reactiveDebounceCount()).toBe(1)
  expect(marker()).toBe(true)
  expect(runtime.reactiveActivityCount()).toBe(0) // idle keeps its meaning

  await tick(30)
  expect(runtime.reactiveDebounceCount()).toBe(0)
  expect(marker()).toBe(false)
  await controller.queue
  expect(sent).toEqual(["save"])
  expect(runtime.reactiveActivityCount()).toBe(0)
})

test("a newer keystroke replaces the timer without counting it twice", async () => {
  const controller = mount()
  const field = document.getElementById("f")
  type(controller, field, 20)
  type(controller, field, 20)
  type(controller, field, 20)
  expect(runtime.reactiveDebounceCount()).toBe(1)
  await tick(30)
  await controller.queue
  expect(runtime.reactiveDebounceCount()).toBe(0)
  expect(sent).toEqual(["save"])
})

test("a blur flush and a disconnect both leave the count balanced", async () => {
  const controller = mount()
  const field = document.getElementById("f")
  type(controller, field, 5000)
  field.dispatchEvent(new window.Event("blur"))
  expect(runtime.reactiveDebounceCount()).toBe(0)
  await controller.queue
  expect(sent).toEqual(["save"])

  type(controller, field, 5000)
  expect(runtime.reactiveDebounceCount()).toBe(1)
  controller.disconnect()
  expect(runtime.reactiveDebounceCount()).toBe(0)
  expect(marker()).toBe(false)
})

test("two triggers on two roots count separately", () => {
  const a = mount("a", '<input id="fa">')
  const b = mount("b", '<input id="fb">')
  type(a, document.getElementById("fa"), 5000)
  type(b, document.getElementById("fb"), 5000)
  expect(runtime.reactiveDebounceCount()).toBe(2)
  b.disconnect()
  expect(runtime.reactiveDebounceCount()).toBe(1)
  a.disconnect()
  expect(runtime.reactiveDebounceCount()).toBe(0)
})

// --- flushReactiveDebounces ----------------------------------------------------

test("flushReactiveDebounces sends every pending debounce on the page now, once each", async () => {
  const a = mount("a", '<input id="fa">')
  const b = mount("b", '<input id="fb">')
  const fa = document.getElementById("fa")
  type(a, fa, 5000, "save_a")
  type(b, document.getElementById("fb"), 5000, "save_b")

  runtime.flushReactiveDebounces()
  expect(runtime.reactiveDebounceCount()).toBe(0)
  expect(marker()).toBe(false)
  await a.queue
  await b.queue
  expect(sent.sort()).toEqual(["save_a", "save_b"])

  // Its timer and blur listener went with it.
  fa.dispatchEvent(new window.Event("blur"))
  await tick(10)
  await a.queue
  expect(sent).toHaveLength(2)
})

test("flushReactiveDebounces with nothing pending does nothing", () => {
  runtime.flushReactiveDebounces()
  expect(sent).toEqual([])
  expect(runtime.reactiveActivityCount()).toBe(0)
})

// --- reactiveSettled ---------------------------------------------------------

test("reactiveSettled resolves at once when nothing waits or runs", async () => {
  const result = await runtime.reactiveSettled()
  expect(result).toEqual({ count: 0, errors: [] })
})

test("reactiveSettled waits for the in-flight request and carries its errors", async () => {
  const controller = mount()
  respond = () => failed()
  controller.dispatch({ params: { action: "save" }, preventDefault() {} })
  expect(runtime.reactiveActivityCount()).toBe(1)
  const result = await runtime.reactiveSettled()
  expect(result.errors).toEqual([{ action: "save", kind: "http", status: 500, root: "r" }])
  expect(runtime.reactiveActivityCount()).toBe(0)
})

test("reactiveSettled waits through a pending debounce: the timer firing is not the settle", async () => {
  const controller = mount()
  type(controller, document.getElementById("f"), 15)
  let settled = false
  const done = runtime.reactiveSettled().then((result) => ((settled = true), result))
  await tick(20) // the timer fired and its request went out
  expect(sent).toEqual(["save"])
  const result = await done
  expect(settled).toBe(true)
  expect(result.errors).toEqual([])
  expect(runtime.reactiveActivityCount()).toBe(0)
  await controller.queue
})

test("reactiveSettled({ timeout }) gives up and says so", async () => {
  const controller = mount()
  let answer
  respond = () => new Promise((resolve) => (answer = resolve)) // no answer within the wait
  controller.dispatch({ params: { action: "save" }, preventDefault() {} })
  const result = await runtime.reactiveSettled({ timeout: 20 })
  expect(result.timedOut).toBe(true)
  answer(ok())
  await controller.queue
})

// --- the declarative hold: forms ---------------------------------------------

function form(html = '<button id="go" type="submit" name="step" value="next">Continue</button>', attrs = "data-reactive-await-settled") {
  const holder = document.createElement("div")
  holder.innerHTML = `<form id="form" action="/advance" method="post" ${attrs}>${html}</form>`
  document.body.appendChild(holder.firstElementChild)
  const el = document.getElementById("form")
  const replays = []
  // The replay goes through requestSubmit: record it, and check that a real
  // replay passes the hold (the bypass) by dispatching the submit it would.
  el.requestSubmit = (submitter) => {
    replays.push({ submitter: submitter ?? null, sent: sent.slice() })
    const event = new window.Event("submit", { bubbles: true, cancelable: true })
    el.dispatchEvent(event)
    replays[replays.length - 1].passed = !event.defaultPrevented
  }
  return { el, replays }
}

function submit(el, submitter = null) {
  const event = new window.Event("submit", { bubbles: true, cancelable: true })
  Object.defineProperty(event, "submitter", { value: submitter })
  el.dispatchEvent(event)
  return event
}

test("a held form submit sends the pending save first, then replays with its submitter", async () => {
  const controller = mount()
  const { el, replays } = form()
  type(controller, document.getElementById("f"), 5000)
  const go = document.getElementById("go")

  const event = submit(el, go)
  expect(event.defaultPrevented).toBe(true)
  expect(el.hasAttribute("data-reactive-awaiting")).toBe(true)
  await controller.queue
  await tick(5)

  expect(replays).toHaveLength(1)
  expect(replays[0].submitter).toBe(go)
  expect(replays[0].sent).toEqual(["save"]) // the save went out before the replay
  expect(replays[0].passed).toBe(true) // the replay is not held again
  expect(el.hasAttribute("data-reactive-awaiting")).toBe(false)
})

test("a submit another capture listener already cancelled is not held, nor replayed", async () => {
  const controller = mount()
  const { el, replays } = form()
  type(controller, document.getElementById("f"), 5000)
  const cancel = (event) => event.preventDefault()
  window.addEventListener("submit", cancel, true)
  // Registered after ours in the real page would run after it; re-register
  // ours last so the cancel comes first, as an earlier capture listener's does.
  runtime.__resetReactiveAwaitSettledForTest()
  runtime.registerReactiveAwaitSettled()
  try {
    submit(el, document.getElementById("go"))
    expect(el.hasAttribute("data-reactive-awaiting")).toBe(false)
    runtime.flushReactiveDebounces()
    await controller.queue
    await tick(5)
    expect(replays).toHaveLength(0)
  } finally {
    window.removeEventListener("submit", cancel, true)
  }
})

test("a reactive:idle listener that starts a request does not hide the failure from the hold", async () => {
  const controller = mount()
  const { el, replays } = form()
  respond = (action) => (action === "save" ? failed() : ok())
  let started = false
  const restart = () => {
    if (started) return
    started = true
    controller.dispatch({ params: { action: "refresh" }, preventDefault() {} })
  }
  document.addEventListener("reactive:idle", restart)
  try {
    type(controller, document.getElementById("f"), 5000)
    submit(el, document.getElementById("go"))
    await controller.queue
    await tick(5)
    await controller.queue
    await tick(5)
    expect(sent).toEqual(["save", "refresh"])
    expect(replays).toHaveLength(0)
  } finally {
    document.removeEventListener("reactive:idle", restart)
  }
})

test("a submit with nothing pending is left alone", () => {
  const { el, replays } = form()
  const event = submit(el, document.getElementById("go"))
  expect(event.defaultPrevented).toBe(false)
  expect(replays).toHaveLength(0)
})

test("a form without the marker is never held", async () => {
  const controller = mount()
  const { el, replays } = form(undefined, "")
  type(controller, document.getElementById("f"), 5000)
  const event = submit(el, document.getElementById("go"))
  expect(event.defaultPrevented).toBe(false)
  expect(replays).toHaveLength(0)
  controller.disconnect()
})

test("the marker on the submitter alone holds the submit", async () => {
  const controller = mount()
  const { el, replays } = form('<button id="go" type="submit" data-reactive-await-settled>Continue</button>', "")
  type(controller, document.getElementById("f"), 5000)
  const event = submit(el, document.getElementById("go"))
  expect(event.defaultPrevented).toBe(true)
  await controller.queue
  await tick(5)
  expect(replays).toHaveLength(1)
})

test("a requestSubmit with no submitter replays without one", async () => {
  const controller = mount()
  const { el, replays } = form()
  type(controller, document.getElementById("f"), 5000)
  submit(el, null)
  await controller.queue
  await tick(5)
  expect(replays).toHaveLength(1)
  expect(replays[0].submitter).toBeNull()
})

test("a second submit while held is swallowed: one replay", async () => {
  const controller = mount()
  const { el, replays } = form()
  type(controller, document.getElementById("f"), 5000)
  submit(el, document.getElementById("go"))
  const again = submit(el, document.getElementById("go"))
  expect(again.defaultPrevented).toBe(true)
  await controller.queue
  await tick(5)
  expect(replays).toHaveLength(1)
})

test("a failed save keeps the form held: no replay, the root keeps its error marker", async () => {
  const controller = mount()
  const { el, replays } = form()
  respond = () => failed()
  type(controller, document.getElementById("f"), 5000)
  submit(el, document.getElementById("go"))
  await controller.queue
  await tick(5)
  expect(replays).toHaveLength(0)
  expect(document.getElementById("r").getAttribute("data-reactive-error")).toBe("http")
  expect(el.hasAttribute("data-reactive-awaiting")).toBe(false) // a later click can try again
})

test("a form the save's reply removed is not replayed", async () => {
  const controller = mount()
  const { el, replays } = form()
  respond = () => {
    el.remove()
    return ok()
  }
  type(controller, document.getElementById("f"), 5000)
  submit(el, document.getElementById("go"))
  await controller.queue
  await tick(5)
  expect(replays).toHaveLength(0)
})

test("a submitter the reply removed is not pressed for the user: no replay", async () => {
  const controller = mount()
  const { el, replays } = form()
  const go = document.getElementById("go")
  respond = () => {
    go.remove()
    return ok()
  }
  type(controller, document.getElementById("f"), 5000)
  submit(el, go)
  await controller.queue
  await tick(5)
  expect(replays).toHaveLength(0)
})

test("a held submit is stopped before any other listener hears it; the replay is heard", async () => {
  const controller = mount()
  const { el } = form()
  const heard = []
  const listen = (event) => heard.push(event.defaultPrevented)
  document.addEventListener("submit", listen)
  try {
    type(controller, document.getElementById("f"), 5000)
    submit(el, document.getElementById("go"))
    expect(heard).toEqual([])
    await controller.queue
    await tick(5)
    expect(heard).toEqual([false])
  } finally {
    document.removeEventListener("submit", listen)
  }
})

test("an in-flight save (already flushed by a blur) holds the submit too", async () => {
  const controller = mount()
  const { el, replays } = form()
  let answer
  respond = () => new Promise((resolve) => (answer = resolve))
  const field = document.getElementById("f")
  type(controller, field, 5000)
  field.dispatchEvent(new window.Event("blur"))
  await tick(0)
  expect(runtime.reactiveActivityCount()).toBe(1)

  const event = submit(el, document.getElementById("go"))
  expect(event.defaultPrevented).toBe(true)
  await tick(5)
  expect(replays).toHaveLength(0)
  answer(ok())
  await controller.queue
  await tick(5)
  expect(replays).toHaveLength(1)
})

test("a save that times out is a failure: the hold does not replay over it", async () => {
  document.head.innerHTML = '<meta name="phlex-reactive-timeout" content="30">'
  const controller = mount()
  const { el, replays } = form()
  // A server that never answers: the request's own timeout aborts it.
  globalThis.fetch = (_url, init) =>
    new Promise((_resolve, reject) => init.signal.addEventListener("abort", () => reject(init.signal.reason)))
  type(controller, document.getElementById("f"), 5000)
  submit(el, document.getElementById("go"))
  await tick(120)
  expect(replays).toHaveLength(0)
  expect(document.getElementById("r").getAttribute("data-reactive-error")).toBe("timeout")
})

test("a wait past twice the request timeout is released without a replay; a later click waits again", async () => {
  document.head.innerHTML = '<meta name="phlex-reactive-timeout" content="20">'
  const controller = mount()
  const { el, replays } = form()
  // Stuck in flight past its own timeout (a fetch that ignores its signal).
  let answer
  globalThis.fetch = () => new Promise((resolve) => (answer = resolve))
  controller.dispatch({ params: { action: "slow" }, preventDefault() {} })
  submit(el, document.getElementById("go"))
  await tick(30)
  expect(el.hasAttribute("data-reactive-awaiting")).toBe(true) // past one timeout: still waiting
  await tick(30)
  expect(replays).toHaveLength(0)
  expect(el.hasAttribute("data-reactive-awaiting")).toBe(false)
  expect(submit(el, document.getElementById("go")).defaultPrevented).toBe(true)
  answer(ok())
  await controller.queue
  await tick(5)
})

test("a held form inside the root a plain replace re-renders is replayed on the new form, with its submitter", async () => {
  const markup = '<input id="f" name="title"><form action="/advance" method="post" data-reactive-await-settled><button type="submit" name="step" value="next">Go</button></form>'
  const controller = mount("r", markup)
  const replays = []
  respond = () => {
    // The reply replaces the root: a new node on the same id.
    const fresh = document.createElement("div")
    fresh.id = "r"
    fresh.innerHTML = markup
    document.getElementById("r").replaceWith(fresh)
    const next = fresh.querySelector("form")
    next.requestSubmit = (submitter) => replays.push({ form: next, submitter })
    return ok()
  }
  type(controller, document.getElementById("f"), 5000)
  const old = document.querySelector("form")
  submit(old, old.querySelector("button"))
  await controller.queue
  await tick(5)
  expect(replays).toHaveLength(1)
  expect(replays[0].form.isConnected).toBe(true)
  expect(replays[0].submitter.value).toBe("next")
  expect(replays[0].submitter.isConnected).toBe(true)
})

// A reply that re-renders the root around a held form, with `markup` as the
// new content; each form in it records its replay.
function rerenderOnSave(markup, replays) {
  respond = () => {
    const fresh = document.createElement("div")
    fresh.id = "r"
    fresh.innerHTML = markup
    document.getElementById("r").replaceWith(fresh)
    for (const next of fresh.querySelectorAll("form")) {
      next.requestSubmit = (submitter) => replays.push({ action: next.getAttribute("action"), value: submitter?.value ?? null })
    }
    for (const next of fresh.querySelectorAll("a")) next.click = () => replays.push({ href: next.getAttribute("href") })
    return ok()
  }
}

const HELD = '<form action="/advance" method="post" data-reactive-await-settled><button type="submit" name="step" value="back">Back</button><button type="submit" name="step" value="next">Next</button></form>'

test("a reply that puts another form before the held one: the replay still goes to the held one", async () => {
  const controller = mount("r", `<input id="f" name="title">${HELD}`)
  const replays = []
  rerenderOnSave(`<input id="f" name="title"><form action="/rows/2/delete" method="post"><button type="submit">Delete</button></form>${HELD}`, replays)
  type(controller, document.getElementById("f"), 5000)
  const old = document.querySelector("form")
  submit(old, old.querySelectorAll("button")[1])
  await controller.queue
  await tick(5)
  expect(replays).toEqual([{ action: "/advance", value: "next" }])
})

test("a reply that drops the held form replays nothing — never the form now at its place", async () => {
  const controller = mount("r", `<input id="f" name="title">${HELD}`)
  const replays = []
  rerenderOnSave('<input id="f" name="title"><form action="/account/delete" method="post"><button type="submit" name="step" value="next">Delete</button></form>', replays)
  type(controller, document.getElementById("f"), 5000)
  const old = document.querySelector("form")
  submit(old, old.querySelectorAll("button")[1])
  await controller.queue
  await tick(5)
  expect(replays).toEqual([])
})

test("two held forms with the same target after the reply: not certain which, no replay", async () => {
  const controller = mount("r", `<input id="f" name="title">${HELD}`)
  const replays = []
  rerenderOnSave(`<input id="f" name="title">${HELD}${HELD}`, replays)
  type(controller, document.getElementById("f"), 5000)
  const old = document.querySelector("form")
  submit(old, old.querySelectorAll("button")[1])
  await controller.queue
  await tick(5)
  expect(replays).toEqual([])
})

test("the submitter is found again by name and value, not by its place", async () => {
  const controller = mount("r", `<input id="f" name="title">${HELD}`)
  const replays = []
  // The re-rendered form gains a hidden input before its buttons.
  rerenderOnSave(`<input id="f" name="title">${HELD.replace('data-reactive-await-settled>', 'data-reactive-await-settled><input type="hidden" name="token" value="x">')}`, replays)
  type(controller, document.getElementById("f"), 5000)
  const old = document.querySelector("form")
  submit(old, old.querySelectorAll("button")[1])
  await controller.queue
  await tick(5)
  expect(replays).toEqual([{ action: "/advance", value: "next" }])
})

test("a reply that puts another link before the held one: the replay clicks the held one", async () => {
  const held = '<a href="/next" data-reactive-await-settled>Next</a>'
  const controller = mount("r", `<input id="f" name="title">${held}`)
  const replays = []
  rerenderOnSave(`<input id="f" name="title"><a href="/logout">Log out</a>${held}`, replays)
  type(controller, document.getElementById("f"), 5000)
  click(document.querySelector("a"))
  await controller.queue
  await tick(5)
  expect(replays).toEqual([{ href: "/next" }])
})

// A morph reply that keeps the held node but makes it another element, as
// Idiomorph does when it pairs same-tag siblings without ids: the old nodes
// are rewritten in place and the real stand-in is a fresh node after them.
test("a morph that turns the held form's node into another form: the replay goes to the held one", async () => {
  const controller = mount("r", `<input id="f" name="title">${HELD}`)
  const replays = []
  const old = document.querySelector("form")
  const record = (next) => (next.requestSubmit = (submitter) => replays.push({ action: next.getAttribute("action"), value: submitter?.value ?? null }))
  respond = () => {
    old.setAttribute("action", "/rows/2/delete")
    old.removeAttribute("data-reactive-await-settled")
    const holder = document.createElement("div")
    holder.innerHTML = HELD
    const fresh = holder.firstElementChild
    old.after(fresh)
    record(old)
    record(fresh)
    return ok()
  }
  type(controller, document.getElementById("f"), 5000)
  submit(old, old.querySelectorAll("button")[1])
  await controller.queue
  await tick(5)
  expect(replays).toEqual([{ action: "/advance", value: "next" }])
})

test("a morph that rewrites the pressed button's value: the replay presses the one the user pressed", async () => {
  const controller = mount("r", `<input id="f" name="title">${HELD}`)
  const replays = []
  const old = document.querySelector("form")
  old.requestSubmit = (submitter) => replays.push(submitter?.value ?? null)
  const [back, next] = old.querySelectorAll("button")
  respond = () => {
    // The nodes swap roles: the node pressed as "next" now says "back".
    next.value = "back"
    back.value = "next"
    return ok()
  }
  type(controller, document.getElementById("f"), 5000)
  submit(old, next)
  await controller.queue
  await tick(5)
  expect(replays).toEqual(["next"])
  expect(replays).toHaveLength(1)
})

test("a morph that turns the held link's node into another link: the held one is clicked, or none", async () => {
  const held = '<a href="/next" data-reactive-await-settled>Next</a>'
  const controller = mount("r", `<input id="f" name="title">${held}`)
  const clicked = []
  const old = document.querySelector("a")
  respond = () => {
    old.setAttribute("href", "/logout")
    old.removeAttribute("data-reactive-await-settled")
    old.click = () => clicked.push("/logout")
    return ok()
  }
  type(controller, document.getElementById("f"), 5000)
  click(old)
  await controller.queue
  await tick(5)
  expect(clicked).toEqual([])
})

test("a Turbo visit during the hold drops it: nothing is replayed on the next page", async () => {
  const controller = mount()
  const { el, replays } = form()
  let answer
  respond = () => new Promise((resolve) => (answer = resolve))
  type(controller, document.getElementById("f"), 5000)
  submit(el, document.getElementById("go"))
  await tick(0)
  document.dispatchEvent(new window.CustomEvent("turbo:visit", { bubbles: true }))
  answer(ok())
  await controller.queue
  await tick(5)
  expect(replays).toHaveLength(0)
})

test("a page render during an await_settled wait drops the action", async () => {
  const row = mount("row", '<input id="f">')
  const step = mount("step", '<button id="advance">Continue</button>')
  let answer
  respond = (action) => (action === "save" ? new Promise((resolve) => (answer = resolve)) : ok())
  type(row, document.getElementById("f"), 5000)
  const button = document.getElementById("advance")
  step.dispatch({ target: button, currentTarget: button, params: { action: "advance", params: "{}", awaitSettled: true }, preventDefault() {} })
  await tick(0)
  document.dispatchEvent(new window.CustomEvent("turbo:before-render", { bubbles: true }))
  answer(ok())
  await row.queue
  await tick(5)
  expect(sent).toEqual(["save"])
})

test("a click on the re-rendered twin while a hold waits supersedes it: one replay", async () => {
  const controller = mount("r", `<input id="f" name="title">${HELD}`)
  const replays = []
  let second
  let calls = 0
  respond = () => {
    calls++
    if (calls === 1) {
      const fresh = document.createElement("div")
      fresh.id = "r"
      fresh.innerHTML = `<input id="f" name="title">${HELD}`
      document.getElementById("r").replaceWith(fresh)
      const next = fresh.querySelector("form")
      next.requestSubmit = (submitter) => replays.push(submitter?.value ?? null)
      return ok()
    }
    return new Promise((resolve) => (second = resolve))
  }
  type(controller, document.getElementById("f"), 5000)
  controller.dispatch({ params: { action: "other" }, preventDefault() {} }) // a second request, still to come
  const old = document.querySelector("form")
  submit(old, old.querySelectorAll("button")[1])
  await tick(5) // the first reply re-rendered the root; the second is in flight
  const twin = document.querySelector("form")
  submit(twin, twin.querySelectorAll("button")[1])
  second(ok())
  await controller.queue
  await tick(5)
  expect(replays).toEqual(["next"])
})

test("a held link with an id that a reply re-rendered is replayed on the new link", async () => {
  const markup = '<input id="f" name="title"><a id="next" href="/next" data-reactive-await-settled>Next</a>'
  const controller = mount("r", markup)
  const clicked = []
  respond = () => {
    const fresh = document.createElement("div")
    fresh.id = "r"
    fresh.innerHTML = markup
    document.getElementById("r").replaceWith(fresh)
    const next = document.getElementById("next")
    next.click = () => clicked.push(next)
    return ok()
  }
  type(controller, document.getElementById("f"), 5000)
  click(document.getElementById("next"))
  await controller.queue
  await tick(5)
  expect(clicked).toHaveLength(1)
  expect(clicked[0].isConnected).toBe(true)
})

test("a newer keystroke does not re-mark <html>: the count never touches 0 between timers", async () => {
  const controller = mount()
  const field = document.getElementById("f")
  const changes = []
  const observer = new window.MutationObserver((records) => changes.push(...records))
  observer.observe(document.documentElement, { attributes: true, attributeFilter: ["data-reactive-debouncing"] })
  type(controller, field, 5000)
  type(controller, field, 5000)
  type(controller, field, 5000)
  await tick(0)
  observer.disconnect()
  expect(changes).toHaveLength(1)
  controller.disconnect()
})

// --- the declarative hold: links ---------------------------------------------

function link(attrs = "data-reactive-await-settled") {
  const holder = document.createElement("div")
  holder.innerHTML = `<a id="next" href="/next" ${attrs}><span id="label">Next</span></a>`
  document.body.appendChild(holder.firstElementChild)
  const el = document.getElementById("next")
  const replays = []
  const heard = []
  // What Turbo's click observer (a document listener) would see.
  const listen = (event) => {
    heard.push(event)
    event.preventDefault() // no navigation in happy-dom
  }
  document.addEventListener("click", listen)
  el.click = () => {
    replays.push(sent.slice())
    el.dispatchEvent(new window.MouseEvent("click", { bubbles: true, cancelable: true }))
  }
  return { el, replays, heard, done: () => document.removeEventListener("click", listen) }
}

const click = (el, init = {}) => {
  const event = new window.MouseEvent("click", { bubbles: true, cancelable: true, button: 0, ...init })
  el.dispatchEvent(event)
  return event
}

test("a held link click waits for the save, then replays as a click Turbo hears", async () => {
  const controller = mount()
  const { replays, heard, done } = link()
  try {
    type(controller, document.getElementById("f"), 5000)
    click(document.getElementById("label")) // a click on the link's child
    expect(heard).toHaveLength(0)
    await controller.queue
    await tick(5)
    expect(replays).toEqual([["save"]])
    expect(heard).toHaveLength(1)
  } finally {
    done()
  }
})

test("a modified or middle click, or a link to another window, is never held", () => {
  const controller = mount()
  const { el, heard, done } = link()
  try {
    type(controller, document.getElementById("f"), 5000)
    click(el, { metaKey: true })
    click(el, { ctrlKey: true })
    click(el, { shiftKey: true })
    click(el, { button: 1 })
    el.setAttribute("target", "_blank")
    click(el)
    expect(heard).toHaveLength(5)
  } finally {
    done()
    controller.disconnect()
  }
})

test("a marked link is never prefetched: a prefetch would read the page before the saves land", () => {
  const { el, done } = link()
  const plain = document.createElement("a")
  plain.href = "/other"
  document.body.appendChild(plain)
  try {
    const prefetch = (target) => {
      const event = new window.CustomEvent("turbo:before-prefetch", { bubbles: true, cancelable: true })
      target.dispatchEvent(event)
      return event.defaultPrevented
    }
    expect(prefetch(el)).toBe(true)
    expect(prefetch(plain)).toBe(false)
  } finally {
    done()
  }
})

test("a failed save keeps the link click held", async () => {
  const controller = mount()
  const { replays, done } = link()
  try {
    respond = () => failed()
    type(controller, document.getElementById("f"), 5000)
    click(document.getElementById("next"))
    await controller.queue
    await tick(5)
    expect(replays).toHaveLength(0)
  } finally {
    done()
  }
})

// --- on(..., await_settled: true) ----------------------------------------------

test("an await_settled trigger enqueues only after the page's pending saves settled", async () => {
  const row = mount("row", '<input id="f">')
  const step = mount("step", '<button id="advance">Continue</button>')
  type(row, document.getElementById("f"), 5000)
  const button = document.getElementById("advance")

  step.dispatch({ target: button, currentTarget: button, params: { action: "advance", params: "{}", awaitSettled: true }, preventDefault() {} })
  await row.queue
  await tick(5)
  await step.queue
  expect(sent).toEqual(["save", "advance"])
})

test("an await_settled trigger is not sent when the awaited save failed", async () => {
  const row = mount("row", '<input id="f">')
  const step = mount("step", '<button id="advance">Continue</button>')
  respond = (action) => (action === "save" ? failed() : ok())
  type(row, document.getElementById("f"), 5000)
  const button = document.getElementById("advance")
  step.dispatch({ target: button, currentTarget: button, params: { action: "advance", params: "{}", awaitSettled: true }, preventDefault() {} })
  await row.queue
  await tick(5)
  await step.queue
  expect(sent).toEqual(["save"])
})

test("an await_settled trigger on the root a plain replace re-renders goes out through the new root", async () => {
  const markup = '<input id="f" name="title"><button id="advance">Continue</button>'
  const row = mount("row", markup)
  respond = (action) => {
    if (action === "save") {
      // The default reply: a plain replace — a new root node on the same id.
      const fresh = document.createElement("div")
      fresh.id = "row"
      fresh.setAttribute("data-controller", "reactive")
      fresh.innerHTML = markup
      document.getElementById("row").replaceWith(fresh)
      const next = new ReactiveController()
      next.element = fresh
      next.tokenValue = "fresh"
      next.connect()
      controllers.push(next)
    }
    return ok()
  }
  type(row, document.getElementById("f"), 5000)
  const button = document.getElementById("advance")
  row.dispatch({ target: button, currentTarget: button, params: { action: "advance", params: "{}", awaitSettled: true }, preventDefault() {} })
  await row.queue
  await tick(5)
  await controllers.at(-1).queue
  expect(sent).toEqual(["save", "advance"])
})

test("a controller disconnected in place (its element kept) hands the action to the root's current one", async () => {
  const row = mount("row", '<input id="f"><button id="advance">Continue</button>')
  let fresh
  respond = (action) => {
    if (action === "save") {
      // A dormant morph-back: the same element, a new controller.
      row.disconnect()
      fresh = new ReactiveController()
      fresh.element = document.getElementById("row")
      fresh.tokenValue = "fresh"
      fresh.connect()
      controllers.push(fresh)
    }
    return ok()
  }
  type(row, document.getElementById("f"), 5000)
  const button = document.getElementById("advance")
  row.dispatch({ target: button, currentTarget: button, params: { action: "advance", params: "{}", awaitSettled: true }, preventDefault() {} })
  await row.queue
  await tick(5)
  await fresh.queue
  expect(sent).toEqual(["save", "advance"])
  expect(fresh.queue).toBeDefined()
})

test("a wait left over from the last page does not swallow the same trigger on this one", async () => {
  const row = mount("row", '<input id="f">')
  const step = mount("step", '<button id="advance">Continue</button>')
  let answer
  respond = (action) => (action === "save" ? new Promise((resolve) => (answer = resolve)) : ok())
  type(row, document.getElementById("f"), 5000)
  const fire = () => {
    const button = document.getElementById("advance")
    step.dispatch({ target: button, currentTarget: button, params: { action: "advance", params: "{}", awaitSettled: true }, preventDefault() {} })
  }
  fire()
  await tick(0)
  document.dispatchEvent(new window.CustomEvent("turbo:visit", { bubbles: true }))
  fire() // on the new page, while the old wait still waits
  answer(ok())
  await row.queue
  await tick(5)
  await step.queue
  expect(sent).toEqual(["save", "advance"]) // the old page's wait sent nothing; this page's did
})

test("a waiting await_settled trigger carries data-reactive-awaiting", async () => {
  const row = mount("row", '<input id="f">')
  const step = mount("step", '<button id="advance">Continue</button>')
  type(row, document.getElementById("f"), 5000)
  const button = document.getElementById("advance")
  step.dispatch({ target: button, currentTarget: button, params: { action: "advance", params: "{}", awaitSettled: true }, preventDefault() {} })
  expect(button.hasAttribute("data-reactive-awaiting")).toBe(true)
  await row.queue
  await tick(5)
  await step.queue
  expect(button.hasAttribute("data-reactive-awaiting")).toBe(false)
})

test("a second click on a waiting await_settled trigger is swallowed", async () => {
  const row = mount("row", '<input id="f">')
  const step = mount("step", '<button id="advance">Continue</button>')
  type(row, document.getElementById("f"), 5000)
  const button = document.getElementById("advance")
  const fire = () => step.dispatch({ target: button, currentTarget: button, params: { action: "advance", params: "{}", awaitSettled: true }, preventDefault() {} })
  fire()
  fire()
  await row.queue
  await tick(5)
  await step.queue
  expect(sent).toEqual(["save", "advance"])
})

test("two await_settled triggers with the same action and different (parsed) params wait apart", async () => {
  const row = mount("row", '<input id="f">')
  const step = mount("step", '<button id="one">1</button><button id="two">2</button>')
  type(row, document.getElementById("f"), 5000)
  for (const [id, n] of [["one", 1], ["two", 2]]) {
    const button = document.getElementById(id)
    // Stimulus typecasts data-reactive-params-param: an object, not the JSON.
    step.dispatch({ target: button, currentTarget: button, params: { action: "advance", params: { step: n }, awaitSettled: true }, preventDefault() {} })
  }
  await row.queue
  await tick(5)
  await step.queue
  expect(sent).toEqual(["save", "advance", "advance"])
})

test("an await_settled trigger with nothing pending goes out at once", async () => {
  const step = mount("step", '<button id="advance">Continue</button>')
  const button = document.getElementById("advance")
  step.dispatch({ target: button, currentTarget: button, params: { action: "advance", params: "{}", awaitSettled: true }, preventDefault() {} })
  await tick(0)
  await step.queue
  expect(sent).toEqual(["advance"])
})
