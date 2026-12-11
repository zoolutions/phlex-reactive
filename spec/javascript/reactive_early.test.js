// Unit tests for the early-event capture (issue #273): phlex/reactive/early
// records a trigger event that reaches a reactive root BEFORE its controller
// connects, and the controller's connect() replays it. Wire contract:
//
//   early.js     one capture listener per trigger event type on document; it
//                records { event, el (the descriptor's element), root, descs,
//                at } on the queue at window[Symbol.for("phlex-reactive.early")]
//                and preventDefaults where dispatch()/runOps() would.
//   connect()    marks the root (data-reactive-connected + the shared
//                `connected` WeakSet), emits a bubbling reactive:connect, then
//                drains its own entries: dropped when older than the TTL or
//                when the element left the root (warned under verbose),
//                replayed otherwise — once per descriptor, `:once` consumed.
//
// Run with: bun test spec/javascript
import { test, expect, mock, beforeAll, beforeEach, afterEach } from "bun:test"
import { gzipSync } from "bun"
import { readFileSync } from "node:fs"
import { join } from "node:path"
import { Window } from "happy-dom"

const KEY = Symbol.for("phlex-reactive.early")
const window = new Window()
let startEarly
let ReactiveController

beforeAll(async () => {
  globalThis.document = window.document
  globalThis.CustomEvent = window.CustomEvent
  globalThis.MutationObserver = window.MutationObserver
  mock.module("@hotwired/stimulus", () => ({ Controller: class {} }))
  ;({ startEarly } = await import("../../app/javascript/phlex/reactive/early.js"))
  ReactiveController = (await import("../../app/javascript/phlex/reactive/reactive_controller.js")).default
})

const realWarn = console.warn
let warns = []

beforeEach(() => {
  globalThis.document = window.document
  globalThis.CustomEvent = window.CustomEvent
  document.head.innerHTML = ""
  document.body.innerHTML = ""
  state().queue.length = 0
  startEarly(document)
  warns = []
  console.warn = (...args) => warns.push(args.join(" "))
})

afterEach(() => {
  console.warn = realWarn
  performance.now = realNow
})

// Age the queued entries: move the clock both modules read (performance.now).
const realNow = performance.now
function advanceClock(ms) {
  const base = realNow.call(performance)
  performance.now = () => base + ms
}

const state = () => globalThis[KEY]
const flush = () => new Promise((resolve) => setTimeout(resolve, 0))

// Mount markup and let the MutationObserver register its trigger event types.
// happy-dom delivers mutation records on its own timers: wait for them rather
// than for one tick. (The intermittent miss this once blamed on timing was a
// garbage-collected observer in a stale happy-dom, issue #331.)
async function mount(html) {
  document.body.innerHTML = html
  await window.happyDOM.waitUntilComplete()
  await flush()
  return document.body.firstElementChild
}

function click(el) {
  const event = new window.MouseEvent("click", { bubbles: true, cancelable: true })
  el.dispatchEvent(event)
  return event
}

function connect(root) {
  const controller = new ReactiveController()
  controller.element = root
  const calls = []
  controller.dispatch = (event) => calls.push({ method: "dispatch", event })
  controller.runOps = (event) => calls.push({ method: "runOps", event })
  controller.connect()
  return { controller, calls }
}

// --- early.js: recording ------------------------------------------------------

test("records a click on an on() trigger inside a root that has not connected", async () => {
  const root = await mount(`
    <div id="panel" data-controller="reactive">
      <button data-action="click->reactive#dispatch" data-reactive-action-param="load"><span>Go</span></button>
    </div>`)
  const button = root.querySelector("button")
  const event = click(button.querySelector("span"))

  expect(state().queue).toHaveLength(1)
  const [entry] = state().queue
  expect(entry.el).toBe(button)
  expect(entry.root).toBe(root)
  expect(entry.event).toBe(event)
  expect(event.defaultPrevented).toBe(true)
})

// Issue #331: happy-dom before 20.11.2 held a MutationObserver's callback only
// through a WeakRef, so any garbage collection between startEarly() and the
// markup arriving silently killed the scan, and the click above was never
// recorded (about one full-suite run in sixteen). A browser keeps an observer
// alive while its target lives, so early.js holding no reference is correct.
test("still records a trigger whose markup arrives after a garbage collection", async () => {
  Bun.gc(true)
  // focusin: a type no earlier test installs, so only the observer's scan can add its listener.
  const root = await mount(`
    <div id="gc" data-controller="reactive">
      <button data-action="focusin->reactive#dispatch">Go</button>
    </div>`)
  root.querySelector("button").dispatchEvent(new window.FocusEvent("focusin", { bubbles: true }))

  expect(state().queue).toHaveLength(1)
})

test("records a custom event fired on the root itself", async () => {
  const root = await mount(`<div id="panel" data-controller="reactive" data-action="panel:opened->reactive#dispatch:once"></div>`)
  root.dispatchEvent(new window.CustomEvent("panel:opened", { detail: { from: "menu" } }))

  expect(state().queue).toHaveLength(1)
  expect(state().queue[0].event.detail).toEqual({ from: "menu" })
})

test("preventDefaults a submit trigger and a link click, like dispatch() would", async () => {
  const root = await mount(`
    <div id="f" data-controller="reactive">
      <form data-action="submit->reactive#dispatch"><input name="q"></form>
      <a href="/elsewhere" data-action="click->reactive#dispatch">Link</a>
    </div>`)
  const submit = new window.Event("submit", { bubbles: true, cancelable: true })
  root.querySelector("form").dispatchEvent(submit)
  const linkClick = click(root.querySelector("a"))

  expect(submit.defaultPrevented).toBe(true)
  expect(linkClick.defaultPrevented).toBe(true)
  expect(state().queue).toHaveLength(2)
})

test("keeps the native toggle of a checked: :keep checkbox, like dispatch() does", async () => {
  const root = await mount(`
    <div id="c" data-controller="reactive">
      <input type="checkbox" data-action="click->reactive#dispatch" data-reactive-optimistic-param='{"checked":"keep"}'>
    </div>`)
  const event = click(root.querySelector("input"))

  expect(event.defaultPrevented).toBe(false)
  expect(state().queue).toHaveLength(1)
})

// Issue #433: prevent: false — the trigger is queued and replayed, but its
// native default is left alone before connect too, exactly where dispatch()
// and runOps() leave it.
function fire(el, type) {
  const event = new window.Event(type, { bubbles: true, cancelable: true })
  el.dispatchEvent(event)
  return event
}

test("leaves the default of an on() trigger with prevent: false, and still replays it", async () => {
  const root = await mount(`
    <div id="z" data-controller="reactive">
      <div data-action="drop->reactive#dispatch" data-reactive-action-param="track" data-reactive-prevent-param="false"><input type="file"></div>
    </div>`)
  const event = fire(root.querySelector("input"), "drop")

  expect(event.defaultPrevented).toBe(false)
  expect(state().queue).toHaveLength(1)
  const { calls } = connect(root)
  expect(calls.map((call) => call.method)).toEqual(["dispatch"])
})

test("leaves the default of an on_client record with prevent:false; its sibling on another event is prevented", async () => {
  const root = await mount(`
    <div id="z" data-controller="reactive">
      <div data-action="dragenter->reactive#runOps drop->reactive#runOps" data-reactive-ops-param='{"on":"dragenter","ops":[]} {"on":"drop","prevent":false,"ops":[]}'><input type="file"></div>
    </div>`)
  const input = root.querySelector("input")
  const enter = fire(input, "dragenter")
  const drop = fire(input, "drop")

  expect(enter.defaultPrevented).toBe(true)
  expect(drop.defaultPrevented).toBe(false)
  expect(state().queue).toHaveLength(2)
})

test("prevents when another record on the same event lacks the flag", async () => {
  const root = await mount(`
    <div id="z" data-controller="reactive">
      <div data-action="drop->reactive#runOps" data-reactive-ops-param='{"on":"drop","prevent":false,"ops":[]} {"on":"drop","ops":[]}'></div>
    </div>`)
  const event = fire(root.firstElementChild, "drop")

  expect(event.defaultPrevented).toBe(true)
})

test("prevents when an on() on the same element and event keeps preventing", async () => {
  const root = await mount(`
    <div id="z" data-controller="reactive">
      <div data-action="drop->reactive#runOps drop->reactive#dispatch" data-reactive-action-param="track" data-reactive-ops-param='{"on":"drop","prevent":false,"ops":[]}'></div>
    </div>`)
  const event = fire(root.firstElementChild, "drop")

  expect(event.defaultPrevented).toBe(true)
})

test("matches a key-filtered record by its whole on, filter included", async () => {
  const root = await mount(`
    <div id="z" data-controller="reactive">
      <input data-action="keydown.enter->reactive#runOps keydown.esc->reactive#runOps" data-reactive-ops-param='{"on":"keydown.enter","prevent":false,"ops":[]} {"on":"keydown.esc","ops":[]}'>
    </div>`)
  const input = root.querySelector("input")
  const enter = press(input, "Enter")
  const esc = press(input, "Escape")

  expect(enter.defaultPrevented).toBe(false)
  expect(esc.defaultPrevented).toBe(true)
})

test("reads only a record's own on, never an op argument that looks like one", async () => {
  const root = await mount(`
    <div id="z" data-controller="reactive">
      <div data-action="drop->reactive#runOps" data-reactive-ops-param='{"on":"drop","prevent":false,"ops":[["dispatch",{"name":"x","detail":{"on":"drop"}}]]}'></div>
    </div>`)
  const event = fire(root.firstElementChild, "drop")

  expect(event.defaultPrevented).toBe(false)
})

test("still prevents a legacy ops attr (it has no on to carry the flag)", async () => {
  const root = await mount(`
    <div id="z" data-controller="reactive">
      <div data-action="drop->reactive#runOps" data-reactive-ops-param='[["hide",{"to":"@root"}]]' data-reactive-prevent-param="false"></div>
    </div>`)
  const event = fire(root.firstElementChild, "drop")

  expect(event.defaultPrevented).toBe(true)
})

test("ignores roots whose controller already connected (no double fire)", async () => {
  const root = await mount(`<div id="p" data-controller="reactive"><button data-action="click->reactive#dispatch">Go</button></div>`)
  state().connected.add(root)
  const event = click(root.querySelector("button"))

  expect(state().queue).toHaveLength(0)
  expect(event.defaultPrevented).toBe(false)
})

test("prevents every firing of a :once trigger (the replay, not the recorder, dedupes)", async () => {
  const root = await mount(`<div id="p" data-controller="reactive"><button data-action="click->reactive#dispatch:once">Go</button></div>`)
  const button = root.querySelector("button")
  const events = [click(button), click(button), click(button)]

  expect(events.every((event) => event.defaultPrevented)).toBe(true)
})

test("does not record foreign controllers' bindings, window-bound or not", async () => {
  const root = await mount(`
    <div id="p" data-controller="reactive">
      <button id="o" data-action="click->other#go click@window->other#go">O</button>
    </div>`)
  const event = click(root.querySelector("#o"))

  expect(state().queue).toHaveLength(0)
  expect(event.defaultPrevented).toBe(false)
})

// --- early.js: window-bound triggers (issue #303) ------------------------------

function press(target, key, init = {}) {
  const event = new window.KeyboardEvent("keydown", { key, bubbles: true, cancelable: true, ...init })
  target.dispatchEvent(event)
  return event
}

const HOTKEY = `<div id="p" data-controller="reactive"><button id="h" data-action="keydown.k@window->reactive#dispatch" data-reactive-action-param="toggle" data-reactive-window-param="true">Panel</button></div>`

test("records a window-bound hotkey pressed anywhere on the page, without preventing it", async () => {
  const root = await mount(HOTKEY)
  const event = press(document.body, "k")

  expect(state().queue).toHaveLength(1)
  const [entry] = state().queue
  expect(entry.win).toBe(true)
  expect(entry.el).toBe(root.querySelector("#h"))
  expect(entry.root).toBe(root)
  // A window binding is never prevented (dispatch() does not either): a
  // browser shortcut on the same key keeps working.
  expect(event.defaultPrevented).toBe(false)
})

test("records a window-bound on_client trigger", async () => {
  await mount(`<div id="p" data-controller="reactive" data-action="click@window->reactive#runOps" data-reactive-ops-param='{"on":"click","window":true,"ops":[]}'></div>`)
  click(document.body)

  expect(state().queue.map((entry) => [entry.win, entry.descs[0].method])).toEqual([[true, "runOps"]])
})

test("a window-bound key filter must match, modifiers included", async () => {
  await mount(`<div id="p" data-controller="reactive"><span data-action="keydown.ctrl+k@window->reactive#dispatch"></span></div>`)
  press(document.body, "j", { ctrlKey: true })
  press(document.body, "k")
  expect(state().queue).toHaveLength(0)

  press(document.body, "k", { ctrlKey: true })
  expect(state().queue).toHaveLength(1)
})

// --- early.js: shortcut: (issue #357) -------------------------------------------

const realNavigator = globalThis.navigator
function onPlatform(platform) {
  Object.defineProperty(globalThis, "navigator", { value: { platform }, configurable: true, writable: true })
}
const restorePlatform = () =>
  Object.defineProperty(globalThis, "navigator", { value: realNavigator, configurable: true, writable: true })

const SAVE = `<div id="p" data-controller="reactive"><span id="s" data-action="keydown.meta+s@window->reactive#dispatch keydown.ctrl+s@window->reactive#dispatch" data-reactive-action-param="save" data-reactive-window-param="true" data-reactive-shortcut-param="mod+s"></span><textarea></textarea></div>`

test("a shortcut pressed before connect is prevented and replayed once", async () => {
  onPlatform("MacIntel")
  try {
    const root = await mount(SAVE)
    const event = press(document.body, "s", { metaKey: true })
    expect(event.defaultPrevented).toBe(true)
    expect(state().queue).toHaveLength(1)

    const { calls } = connect(root)
    expect(calls.map((call) => call.method)).toEqual(["dispatch"])
    expect(calls[0].event.params).toEqual({ action: "save", window: true, shortcut: "mod+s" })
  } finally {
    restorePlatform()
  }
})

test("a replayed shortcut goes through dispatch()'s guard and dispatches once", async () => {
  onPlatform("MacIntel")
  try {
    const root = await mount(SAVE)
    const seen = countDispatches(root)
    press(document.body, "s", { metaKey: true })
    realConnect(root)
    expect(seen).toEqual(["save"])
  } finally {
    restorePlatform()
  }
})

test("a shortcut on a checked: :keep checkbox is still prevented before connect (the toggle exemption is element-bound only)", async () => {
  onPlatform("MacIntel")
  try {
    await mount(`<div id="p" data-controller="reactive"><input type="checkbox" data-action="keydown.meta+s@window->reactive#dispatch keydown.ctrl+s@window->reactive#dispatch" data-reactive-action-param="save" data-reactive-window-param="true" data-reactive-shortcut-param="mod+s" data-reactive-optimistic-param='{"checked":"keep"}'></div>`)
    const event = press(document.body, "s", { metaKey: true })
    expect(event.defaultPrevented).toBe(true)
    expect(state().queue).toHaveLength(1)
  } finally {
    restorePlatform()
  }
})

test("the other platform's twin of a shortcut is neither queued nor prevented before connect", async () => {
  onPlatform("MacIntel")
  try {
    await mount(SAVE)
    const event = press(document.body, "s", { ctrlKey: true })
    expect(event.defaultPrevented).toBe(false)
    expect(state().queue).toHaveLength(0)
  } finally {
    restorePlatform()
  }
})

test("a shortcut pressed inside a textarea before connect is neither queued nor prevented", async () => {
  onPlatform("Win32")
  try {
    const root = await mount(SAVE)
    const event = press(root.querySelector("textarea"), "s", { ctrlKey: true })
    expect(event.defaultPrevented).toBe(false)
    expect(state().queue).toHaveLength(0)
  } finally {
    restorePlatform()
  }
})

test("an on_client shortcut with inEditable is queued from a contenteditable and prevented", async () => {
  onPlatform("Win32")
  try {
    const root = await mount(`<div id="p" data-controller="reactive" data-action="keydown.esc@window->reactive#runOps" data-reactive-ops-param='{"on":"keydown","window":true,"ops":[],"shortcut":{"keys":"esc","inEditable":true}}'><p contenteditable="true"><b>x</b></p></div>`)
    const event = press(root.querySelector("b"), "Escape")
    expect(event.defaultPrevented).toBe(true)
    expect(state().queue).toHaveLength(1)
  } finally {
    restorePlatform()
  }
})

// One element carrying a shortcut record AND other window records: only the
// key-filtered descriptor that fired is the shortcut's to prevent or skip.
const MIXED = `<div id="p" data-controller="reactive" data-action="keydown.meta+k@window->reactive#runOps keydown.ctrl+k@window->reactive#runOps click@window->reactive#runOps keydown@window->reactive#runOps" data-reactive-ops-param='{"on":"keydown","window":true,"ops":[],"shortcut":"mod+k"} {"on":"click","window":true,"outside":true,"ops":[]} {"on":"keydown","window":true,"ops":[]}'><a href="#x">link</a><textarea></textarea></div><a id="away" href="#y">away</a>`

test("an unrelated click beside a shortcut record is not prevented before connect", async () => {
  onPlatform("Win32")
  try {
    await mount(MIXED)
    const event = click(document.querySelector("#away"))
    expect(event.defaultPrevented).toBe(false)
  } finally {
    restorePlatform()
  }
})

test("a plain keydown@window binding beside a shortcut record does not prevent Tab before connect", async () => {
  onPlatform("Win32")
  try {
    await mount(MIXED)
    const tab = press(document.body, "Tab")
    expect(tab.defaultPrevented).toBe(false)
    // …and is still recorded inside a field, as on main.
    const queued = state().queue.length
    press(document.querySelector("textarea"), "a")
    expect(state().queue.length).toBe(queued + 1)
    // The chord itself is still prevented.
    const chord = press(document.body, "k", { ctrlKey: true })
    expect(chord.defaultPrevented).toBe(true)
  } finally {
    restorePlatform()
  }
})

// --- early.js: delete/backspace shortcuts (issue #366) --------------------------
// Stimulus lacks these keys, so the helper renders a BARE keydown@window and
// the chord (on the element or in the record) decides what is queued.

const REMOVE = `<div id="p" data-controller="reactive"><span id="r" data-action="keydown@window->reactive#dispatch" data-reactive-action-param="remove" data-reactive-window-param="true" data-reactive-shortcut-param="delete"></span><input id="q"></div>`

test("a bare delete shortcut pressed before connect is prevented and replayed once", async () => {
  onPlatform("Linux x86_64")
  try {
    const root = await mount(REMOVE)
    const seen = countDispatches(root)
    const event = press(document.body, "Delete")
    expect(event.defaultPrevented).toBe(true)
    expect(state().queue).toHaveLength(1)
    realConnect(root)
    expect(seen).toEqual(["remove"])
  } finally {
    restorePlatform()
  }
})

test("any other key before connect is neither queued nor prevented beside a bare delete shortcut", async () => {
  onPlatform("Linux x86_64")
  try {
    await mount(REMOVE)
    const events = ["a", "Backspace", "Tab", "Enter"].map((key) => press(document.body, key))
    events.push(press(document.body, "Delete", { shiftKey: true }))
    expect(events.some((event) => event.defaultPrevented)).toBe(false)
    expect(state().queue).toHaveLength(0)
  } finally {
    restorePlatform()
  }
})

test("Delete typed in a field before connect is left to the field", async () => {
  onPlatform("Linux x86_64")
  try {
    await mount(REMOVE)
    const event = press(document.querySelector("#q"), "Delete")
    expect(event.defaultPrevented).toBe(false)
    expect(state().queue).toHaveLength(0)
  } finally {
    restorePlatform()
  }
})

test("a bare on_client mod+backspace runs only this platform's chord before connect", async () => {
  onPlatform("MacIntel")
  try {
    await mount(`<div id="p" data-controller="reactive" data-action="keydown@window->reactive#runOps" data-reactive-ops-param='{"on":"keydown","window":true,"ops":[["text",{"to":"#x","text":"delete"}]],"shortcut":"mod+backspace"}'></div>`)
    const ctrl = press(document.body, "Backspace", { ctrlKey: true })
    const plain = press(document.body, "Backspace")
    expect(ctrl.defaultPrevented || plain.defaultPrevented).toBe(false)
    expect(state().queue).toHaveLength(0)

    const meta = press(document.body, "Backspace", { metaKey: true })
    expect(meta.defaultPrevented).toBe(true)
    expect(state().queue).toHaveLength(1)
  } finally {
    restorePlatform()
  }
})

test("the Hash form with inEditable queues Delete from inside a field", async () => {
  onPlatform("Linux x86_64")
  try {
    await mount(REMOVE.replace(`data-reactive-shortcut-param="delete"`, `data-reactive-shortcut-param='{"keys":"delete","inEditable":true}'`))
    const event = press(document.querySelector("#q"), "Delete")
    expect(event.defaultPrevented).toBe(true)
    expect(state().queue).toHaveLength(1)
  } finally {
    restorePlatform()
  }
})

test("a plain window hotkey is still recorded inside a textarea and never prevented (no shortcut:)", async () => {
  await mount(`<div id="p" data-controller="reactive"><span data-action="keydown.ctrl+s@window->reactive#dispatch" data-reactive-action-param="save" data-reactive-window-param="true"></span><textarea></textarea></div>`)
  const event = press(document.querySelector("textarea"), "s", { ctrlKey: true })
  expect(event.defaultPrevented).toBe(false)
  expect(state().queue).toHaveLength(1)
})

test("outside: triggers are not recorded; a window binding beside one still is", async () => {
  await mount(`
    <div>
      <div id="a" data-controller="reactive"><span data-action="click@window->reactive#dispatch" data-reactive-window-param="true" data-reactive-outside-param="true"></span></div>
      <div id="b" data-controller="reactive" data-action="click@window->reactive#runOps" data-reactive-ops-param='{"on":"click","window":true,"outside":true,"ops":[]}'></div>
      <div id="c" data-controller="reactive" data-action="click@window->reactive#runOps" data-reactive-ops-param='{"on":"click","window":true,"outside":true,"ops":[]} {"on":"click","window":true,"ops":[]}'></div>
    </div>`)
  click(document.body)

  expect(state().queue.map((entry) => entry.root.id)).toEqual(["c"])
})

test("an element bound to click AND click@window records one entry per listener", async () => {
  const root = await mount(`<div id="p" data-controller="reactive"><button data-action="click->reactive#dispatch click@window->reactive#dispatch">Go</button></div>`)
  click(root.querySelector("button"))

  expect(state().queue.map((entry) => Boolean(entry.win)).sort()).toEqual([false, true])
})

test("a window-bound hotkey wakes a dormant root once, however often it is pressed", async () => {
  const root = await mount(`<div id="p" data-controller="menu" data-reactive-dormant="reactive"><span data-action="keydown.k@window->reactive#dispatch"></span></div>`)
  press(document.body, "k")
  press(document.body, "k")
  press(document.body, "k")

  expect(root.dataset.controller).toBe("menu reactive")
  expect(root.hasAttribute("data-reactive-dormant")).toBe(false)
  expect(state().queue).toHaveLength(3)
})

test("a window-bound trigger that left the page is not recorded", async () => {
  const root = await mount(HOTKEY)
  root.querySelector("#h").remove()
  press(document.body, "k")

  expect(state().queue).toHaveLength(0)
})

test("a window-bound trigger from a previous page is dropped from the registry when new markup arrives", async () => {
  const { __windowBoundForTest: registry } = await import("../../app/javascript/phlex/reactive/early.js")
  const root = await mount(HOTKEY)
  const old = root.querySelector("#h")
  expect(registry.has(old)).toBe(true)

  // A Turbo Drive visit: the old body is replaced wholesale, no window event in between.
  await mount(`<div id="next" data-controller="reactive"><span data-action="click->reactive#dispatch"></span></div>`)
  expect(registry.has(old)).toBe(false)
})

test("picks up window-bound triggers added after start", async () => {
  await mount(`<div id="p" data-controller="reactive"></div>`)
  document.querySelector("#p").innerHTML = `<span data-action="keydown.esc@window->reactive#dispatch"></span>`
  await window.happyDOM.waitUntilComplete()
  await flush()
  press(document.body, "Escape")

  expect(state().queue).toHaveLength(1)
})

test("connect() replays a window-bound entry as the window listener would see it", async () => {
  const root = await mount(HOTKEY)
  press(document.body, "k")
  const { calls } = connect(root)

  expect(calls).toHaveLength(1)
  const replay = calls[0].event
  expect(calls[0].method).toBe("dispatch")
  expect(replay.currentTarget).toBe(window)
  expect(replay.key).toBe("k")
  expect(replay.params).toEqual({ action: "toggle", window: true })
})

test("connect() replays both entries of an element bound to click AND click@window", async () => {
  const root = await mount(`<div id="p" data-controller="reactive"><button data-action="click->reactive#dispatch click@window->reactive#dispatch">Go</button></div>`)
  const button = root.querySelector("button")
  click(button)
  const { calls } = connect(root)

  const targets = calls.map((call) => call.event.currentTarget)
  expect(targets).toHaveLength(2)
  expect(targets).toContain(button)
  expect(targets).toContain(window)
})

test("a hotkey replayed while its original still propagates is not run again by the window listener", async () => {
  const root = await mount(HOTKEY)
  const seen = countDispatches(root)
  let controller
  // The waking keypress connects the controller mid-propagation (an eagerly
  // registered controller), then reaches Stimulus's freshly bound window
  // listener — bubble phase on window, after everything else.
  const connectNow = () => (controller ??= realConnect(root))
  const stimulusWindowListener = (event) => {
    event.params = { action: "toggle", window: true }
    controller.dispatch(event)
  }
  document.addEventListener("keydown", connectNow)
  window.addEventListener("keydown", stimulusWindowListener)
  try {
    press(document.body, "k")
  } finally {
    document.removeEventListener("keydown", connectNow)
    window.removeEventListener("keydown", stimulusWindowListener)
  }

  expect(seen).toEqual(["toggle"])
})

test("a replay's mark belongs to its root: another root's live window binding on the same keypress still runs", async () => {
  const page = await mount(`
    <div>
      <div id="a" data-controller="reactive"><span data-action="keydown.k@window->reactive#dispatch" data-reactive-action-param="a" data-reactive-window-param="true"></span></div>
      <div id="b" data-controller="reactive"><span data-action="keydown.k@window->reactive#dispatch" data-reactive-action-param="b" data-reactive-window-param="true"></span></div>
    </div>`)
  const [a, b] = [page.querySelector("#a"), page.querySelector("#b")]
  const seenA = countDispatches(a)
  const seenB = countDispatches(b)
  const controllerB = realConnect(b)
  let controllerA
  const connectA = () => (controllerA ??= realConnect(a))
  // Stimulus's window listeners, B's bound first: B hears the keypress before A.
  const listenB = (event) => controllerB.dispatch(Object.assign(event, { params: { action: "b", window: true } }))
  const listenA = (event) => controllerA.dispatch(Object.assign(event, { params: { action: "a", window: true } }))
  document.addEventListener("keydown", connectA)
  window.addEventListener("keydown", listenB)
  window.addEventListener("keydown", listenA)
  try {
    press(document.body, "k")
  } finally {
    document.removeEventListener("keydown", connectA)
    window.removeEventListener("keydown", listenB)
    window.removeEventListener("keydown", listenA)
  }

  expect(seenA).toEqual(["a"])
  expect(seenB).toEqual(["b"])
})

// Issue #429: a shortcut skips a key another handler already prevented — but
// early.js's preventDefault, made for a not-yet-connected root's shortcut, is
// a shortcut's own: a connected root's shortcut on the same chord still runs
// live, and the other replays on connect.
test("a shortcut early.js prevented for an unconnected root does not stop a connected root's shortcut on that chord", async () => {
  const page = await mount(`
    <div>
      <div id="a" data-controller="reactive"><span data-action="keydown.esc@window->reactive#dispatch" data-reactive-action-param="a" data-reactive-window-param="true" data-reactive-shortcut-param="esc"></span></div>
      <div id="b" data-controller="reactive"><span data-action="keydown.esc@window->reactive#dispatch" data-reactive-action-param="b" data-reactive-window-param="true" data-reactive-shortcut-param="esc"></span></div>
    </div>`)
  const [a, b] = [page.querySelector("#a"), page.querySelector("#b")]
  const seenA = countDispatches(a)
  const seenB = countDispatches(b)
  const controllerB = realConnect(b)
  // B's Stimulus window listener (A has none yet: it has not connected).
  const listenB = (event) =>
    controllerB.dispatch(Object.assign(event, { params: { action: "b", window: true, shortcut: "esc" } }))
  window.addEventListener("keydown", listenB)
  let event
  try {
    event = press(document.body, "Escape")
  } finally {
    window.removeEventListener("keydown", listenB)
  }

  expect(event.defaultPrevented).toBe(true)
  expect(seenB).toEqual(["b"])
  realConnect(a)
  expect(seenA).toEqual(["a"])
})

test("a shortcut whose key a handler prevented before early.js saw it is not replayed", async () => {
  const root = await mount(`<div id="a" data-controller="reactive"><span data-action="keydown.esc@window->reactive#dispatch" data-reactive-action-param="a" data-reactive-window-param="true" data-reactive-shortcut-param="esc"></span></div>`)
  const seen = countDispatches(root)
  const event = new window.KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true })
  event.preventDefault()
  document.body.dispatchEvent(event)
  expect(state().queue).toHaveLength(1)

  realConnect(root)
  expect(seen).toEqual([])
})

test("two :once window bindings on separate elements of one root each replay, and each swallows its own live firing", async () => {
  const root = await mount(`
    <div id="p" data-controller="reactive">
      <span data-action="keydown.k@window->reactive#dispatch:once" data-reactive-action-param="first" data-reactive-window-param="true"></span>
      <span data-action="keydown.k@window->reactive#dispatch:once" data-reactive-action-param="second" data-reactive-window-param="true"></span>
    </div>`)
  const seen = countDispatches(root)
  press(document.body, "k")
  const controller = realConnect(root)
  expect(seen.sort()).toEqual(["first", "second"])

  // Stimulus's still-armed once listeners: one live call per binding.
  controller.dispatch({ ...liveWindowEvent("k"), params: { action: "first", window: true } })
  controller.dispatch({ ...liveWindowEvent("k"), params: { action: "second", window: true } })
  expect(seen).toHaveLength(2)
})

test("a non-bubbling event from inside the page is not recorded (Stimulus's window listener never hears it)", async () => {
  await mount(`<div id="p" data-controller="reactive"><input id="i" data-action="focus@window->reactive#dispatch"></div>`)
  document.querySelector("#i").dispatchEvent(new window.Event("focus"))
  expect(state().queue).toHaveLength(0)

  window.dispatchEvent(new window.Event("focus"))
  expect(state().queue).toHaveLength(1)
})

test("a spent :once hotkey swallows the still-armed window listener's firing; an element-bound call is not that binding", async () => {
  const root = await mount(HOTKEY.replace("#dispatch", "#dispatch:once"))
  const seen = countDispatches(root)
  press(document.body, "k")
  press(document.body, "k")
  const controller = realConnect(root)
  expect(seen).toEqual(["toggle"])

  controller.dispatch(liveWindowEvent("k"))
  expect(seen).toEqual(["toggle"])
  controller.dispatch({ ...liveEvent(root, "keydown"), key: "k", params: { action: "toggle" } })
  expect(seen).toEqual(["toggle", "toggle"])
})

test("a window-bound entry older than 1.5 s is dropped (warned under verbose); an element-bound one of that age is kept", async () => {
  const root = await mount(`<div id="p" data-controller="reactive" data-reactive-verbose="true"><button data-action="click->reactive#dispatch keydown.k@window->reactive#dispatch">Go</button></div>`)
  click(root.querySelector("button"))
  press(document.body, "k")
  advanceClock(1_600)
  const { calls } = connect(root)

  expect(calls.map((call) => call.event.type)).toEqual(["click"])
  expect(warns.join("\n")).toContain("1500 ms window-trigger TTL")
})

test("a window-bound entry younger than 1.5 s is replayed", async () => {
  const root = await mount(HOTKEY)
  press(document.body, "k")
  advanceClock(1_400)
  const { calls } = connect(root)

  expect(calls).toHaveLength(1)
})

test("a shorter configured TTL also shortens the window-bound one", async () => {
  document.head.innerHTML = `<meta name="phlex-reactive-early-ttl" content="500">`
  const root = await mount(HOTKEY)
  press(document.body, "k")
  advanceClock(600)
  const { calls } = connect(root)

  expect(calls).toHaveLength(0)
})

test("a replayed window-bound on_client entry never runs an outside: record", async () => {
  const root = await mount(`<div id="p" data-controller="reactive" data-action="click@window->reactive#runOps" data-reactive-ops-param='{"on":"click","window":true,"outside":true,"ops":[["add_class",{"to":"@root","classes":["outside"]}]]} {"on":"click","window":true,"ops":[["add_class",{"to":"@root","classes":["hotkey"]}]]}'></div>`)
  click(document.body)
  expect(state().queue).toHaveLength(1)
  realConnect(root)
  await flush()

  expect(root.classList.contains("hotkey")).toBe(true)
  expect(root.classList.contains("outside")).toBe(false)
})

test("a dotted custom event name is an event name, not a key filter", async () => {
  const root = await mount(`<div id="p" data-controller="reactive" data-action="panel.opened->reactive#dispatch"></div>`)
  root.dispatchEvent(new window.CustomEvent("panel.opened"))

  expect(state().queue).toHaveLength(1)
})

test("checked: :keep on anything but a checkbox/radio is still prevented, like dispatch()", async () => {
  const root = await mount(`
    <form id="c" data-controller="reactive">
      <button data-action="click->reactive#dispatch" data-reactive-optimistic-param='{"checked":"keep"}'>Save</button>
    </form>`)
  const event = click(root.querySelector("button"))

  expect(event.defaultPrevented).toBe(true)
})

test("a key filter's modifiers must match: plain Enter is neither queued nor prevented for ctrl+enter", async () => {
  const root = await mount(`<div id="k" data-controller="reactive"><input data-action="keydown.ctrl+enter->reactive#dispatch"></div>`)
  const input = root.querySelector("input")
  const plain = new window.KeyboardEvent("keydown", { key: "Enter", bubbles: true, cancelable: true })
  input.dispatchEvent(plain)
  const withCtrl = new window.KeyboardEvent("keydown", { key: "Enter", ctrlKey: true, bubbles: true, cancelable: true })
  input.dispatchEvent(withCtrl)

  expect(plain.defaultPrevented).toBe(false)
  expect(withCtrl.defaultPrevented).toBe(true)
  expect(state().queue).toHaveLength(1)
})

test("honours a key filter: only the matching key is recorded and prevented", async () => {
  const root = await mount(`<div id="k" data-controller="reactive"><input data-action="keydown.enter->reactive#dispatch"></div>`)
  const input = root.querySelector("input")
  const typed = new window.KeyboardEvent("keydown", { key: "a", bubbles: true, cancelable: true })
  input.dispatchEvent(typed)
  const enter = new window.KeyboardEvent("keydown", { key: "Enter", bubbles: true, cancelable: true })
  input.dispatchEvent(enter)

  expect(typed.defaultPrevented).toBe(false)
  expect(enter.defaultPrevented).toBe(true)
  expect(state().queue).toHaveLength(1)
  expect(state().queue[0].event).toBe(enter)
})

test("a non-bubbling event only counts on its own target", async () => {
  const root = await mount(`<div id="f" data-controller="reactive" data-action="focus->reactive#dispatch"><input></div>`)
  root.querySelector("input").dispatchEvent(new window.FocusEvent("focus"))

  expect(state().queue).toHaveLength(0)
})

test("listens for trigger types of roots added after start (MutationObserver)", async () => {
  await mount(`<div id="first"></div>`)
  const root = document.createElement("div")
  root.id = "late"
  root.setAttribute("data-controller", "reactive")
  root.setAttribute("data-action", "late:event->reactive#dispatch")
  document.body.appendChild(root)
  await window.happyDOM.waitUntilComplete()
  await flush()
  root.dispatchEvent(new window.CustomEvent("late:event"))

  expect(state().queue).toHaveLength(1)
})

// The one module every page loads eagerly. 1,024 B before dormant roots (issue
// #274) added the second root selector and the wake; 1,621 B since the bare
// delete/backspace chords (issue #366); 1,643 B since it records the chord it
// prevents for a shortcut as a shortcut's (issue #429); 1,746 B since a
// prevent: false trigger keeps its native default before connect (issue #433);
// 1,875 B since a within: miss is neither queued nor prevented (issue #442);
// 2,001 B since a delete/backspace filter on a bare descriptor is matched and a
// key sequence is not queued (issue #491); 2,087 B since a submit by an
// except_submitter: button is neither queued nor prevented (issue #504).
test("early.min.js gzips to at most 2,087 bytes", () => {
  const built = readFileSync(join(import.meta.dir, "../../app/javascript/phlex/reactive/early.min.js"))
  expect(gzipSync(built, { level: 9 }).length).toBeLessThanOrEqual(2087)
})

// --- reactive_controller.js: connect() marks, announces and drains ------------

test("connect() marks the root, joins the connected set and emits a bubbling reactive:connect", async () => {
  const root = await mount(`<div id="p" data-controller="reactive"></div>`)
  const heard = []
  document.addEventListener("reactive:connect", (event) => heard.push(event))
  connect(root)

  expect(root.hasAttribute("data-reactive-connected")).toBe(true)
  expect(state().connected.has(root)).toBe(true)
  expect(heard).toHaveLength(1)
  expect(heard[0].target).toBe(root)
  expect(heard[0].bubbles).toBe(true)
})

test("connect() replays its own root's entries through dispatch with the trigger's params", async () => {
  const root = await mount(`
    <div>
      <div id="mine" data-controller="reactive">
        <button data-action="click->reactive#dispatch" data-reactive-action-param="load" data-reactive-params-param='{"page":2}'>Go</button>
      </div>
      <div id="other" data-controller="reactive"><button data-action="click->reactive#dispatch">Other</button></div>
    </div>`)
  const mine = root.querySelector("#mine")
  const button = mine.querySelector("button")
  click(button)
  click(root.querySelector("#other button"))

  const { calls } = connect(mine)

  expect(calls).toHaveLength(1)
  const replay = calls[0].event
  expect(calls[0].method).toBe("dispatch")
  expect(replay.type).toBe("click")
  expect(replay.currentTarget).toBe(button)
  expect(replay.params).toEqual({ action: "load", params: { page: 2 } })
  expect(replay[KEY]).toBe(true)
  // The other root's entry waits for ITS controller.
  expect(state().queue).toHaveLength(1)
  expect(state().queue[0].root).toBe(root.querySelector("#other"))
})

test("connect() replays an on_client trigger through runOps, carrying the custom event detail", async () => {
  const root = await mount(`<div id="p" data-controller="reactive" data-action="menu:open->reactive#runOps"></div>`)
  root.dispatchEvent(new window.CustomEvent("menu:open", { detail: { n: 1 } }))
  const { calls } = connect(root)

  expect(calls.map((call) => call.method)).toEqual(["runOps"])
  expect(calls[0].event.detail).toEqual({ n: 1 })
})

// Issue #442: a delegated binding (within:) on a list is captured like any
// container descriptor — record() walks up from the clicked span to the list —
// and the replay keeps the original target, so it resolves the same row as
// the ops' @trigger.
test("a click on a row before connect replays onto that row through the list's delegated binding", async () => {
  const record = JSON.stringify({
    on: "click",
    within: "[role=option]",
    ops: [
      ["set_value", { to: "#item-value", from: "@trigger", attr: "data-value" }],
      ["set_attr", { to: "@trigger", name: "aria-selected", value: "true" }],
    ],
  })
  const root = await mount(`
    <div id="picker" data-controller="reactive">
      <input id="item-value" type="hidden">
      <ul data-action="click->reactive#runOps" data-reactive-ops-param='${record}'>
        <li><button role="option" id="row-1" data-value="v1"><span>North</span></button></li>
        <li><button role="option" id="row-2" data-value="v2"><span id="south">South</span></button></li>
      </ul>
    </div>`)
  globalThis.Event = window.Event
  click(root.querySelector("#south"))
  expect(state().queue).toHaveLength(1)

  realConnect(root)

  expect(root.querySelector("#item-value").value).toBe("v2")
  expect(root.querySelector("#row-2").getAttribute("aria-selected")).toBe("true")
  expect(root.querySelector("#row-1").hasAttribute("aria-selected")).toBe(false)
})

// Issue #442: a click outside every row of a within: list is a miss — runOps
// would neither prevent it nor run anything — so before connect it is neither
// prevented nor queued: a link in the list's footer still navigates. A record
// without within: on the same event keeps today's behaviour.
test("a click outside every row of a within: list before connect is neither prevented nor queued", async () => {
  const record = JSON.stringify({ on: "click", within: "[role=option]", ops: [["set_value", { to: "#v", from: "@trigger", attr: "data-value" }]] })
  const root = await mount(`
    <div id="picker" data-controller="reactive">
      <input id="v" type="hidden">
      <ul data-action="click->reactive#runOps" data-reactive-ops-param='${record}'>
        <li><button role="option" data-value="v1"><span id="north">North</span></button></li>
        <li><a id="more" href="#more">More</a></li>
      </ul>
    </div>`)

  const miss = click(root.querySelector("#more"))
  expect(miss.defaultPrevented).toBe(false)
  expect(state().queue).toHaveLength(0)

  const hit = click(root.querySelector("#north"))
  expect(hit.defaultPrevented).toBe(true)
  expect(state().queue).toHaveLength(1)
})

test("a within: selector that does not parse is a miss before connect too (neither prevented nor queued)", async () => {
  const record = JSON.stringify({ on: "click", within: "[[nope", ops: [] })
  const root = await mount(`
    <div id="picker" data-controller="reactive">
      <ul data-action="click->reactive#runOps" data-reactive-ops-param='${record}'>
        <li><a id="more" href="#more">More</a></li>
      </ul>
    </div>`)

  const event = click(root.querySelector("#more"))

  expect(event.defaultPrevented).toBe(false)
  expect(state().queue).toHaveLength(0)
})

test("a within: record beside a plain record on the same event still prevents and queues a miss", async () => {
  const records = `${JSON.stringify({ on: "click", within: "[role=option]", ops: [] })} ${JSON.stringify({ on: "click", ops: [] })}`
  const root = await mount(`
    <div id="picker" data-controller="reactive">
      <ul data-action="click->reactive#runOps" data-reactive-ops-param='${records}'>
        <li><a id="more" href="#more">More</a></li>
      </ul>
    </div>`)

  const event = click(root.querySelector("#more"))

  expect(event.defaultPrevented).toBe(true)
  expect(state().queue).toHaveLength(1)
})

// Issue #504: a submit by an except_submitter: button is a skip — runOps would
// neither prevent it nor run anything — so before connect it is neither
// prevented nor queued: the form still posts to that button's formaction. Any
// other submitter is prevented and queued as before.
function submitBy(form, button) {
  const event = new window.SubmitEvent("submit", { bubbles: true, cancelable: true, submitter: button })
  form.dispatchEvent(event)
  return event
}

test("a submit by an except_submitter button before connect is neither prevented nor queued", async () => {
  const record = JSON.stringify({ on: "submit", except_submitter: "[formaction]", ops: [] })
  const root = await mount(`
    <div id="f" data-controller="reactive">
      <form data-action="submit->reactive#runOps" data-reactive-ops-param='${record}'>
        <button id="apply">Apply</button>
        <button id="preview" formaction="/items/preview">Preview</button>
      </form>
    </div>`)
  const form = root.querySelector("form")

  const skipped = submitBy(form, root.querySelector("#preview"))
  expect(skipped.defaultPrevented).toBe(false)
  expect(state().queue).toHaveLength(0)

  const hit = submitBy(form, root.querySelector("#apply"))
  expect(hit.defaultPrevented).toBe(true)
  expect(state().queue).toHaveLength(1)

  const unnamed = submitBy(form, null)
  expect(unnamed.defaultPrevented).toBe(true)
  expect(state().queue).toHaveLength(2)
})

test("an except_submitter selector that does not parse is a skip before connect too", async () => {
  const record = JSON.stringify({ on: "submit", except_submitter: "[[nope", ops: [] })
  const root = await mount(`
    <div id="f" data-controller="reactive">
      <form data-action="submit->reactive#runOps" data-reactive-ops-param='${record}'><button id="go">Go</button></form>
    </div>`)

  const form = root.querySelector("form")
  const event = submitBy(form, root.querySelector("#go"))
  const unnamed = submitBy(form, null) // no submitter: the selector still decides

  expect(event.defaultPrevented).toBe(false)
  expect(unnamed.defaultPrevented).toBe(false)
  expect(state().queue).toHaveLength(0)
})

test("a hand-written except_submitter of \"\" is a key like any other before connect (as runOps reads it)", async () => {
  const record = JSON.stringify({ on: "submit", except_submitter: "", ops: [] })
  const root = await mount(`
    <div id="f" data-controller="reactive">
      <form data-action="submit->reactive#runOps" data-reactive-ops-param='${record}'><button id="go">Go</button></form>
    </div>`)

  const event = submitBy(root.querySelector("form"), root.querySelector("#go"))

  // "" does not parse: a miss, as runOps skips it.
  expect(event.defaultPrevented).toBe(false)
  expect(state().queue).toHaveLength(0)
})

test("a document-targeted event without a submitter still parses its except_submitter before connect", async () => {
  const record = JSON.stringify({ on: "app:sent", window: true, except_submitter: "[[nope", ops: [] })
  await mount(`<div id="w" data-controller="reactive"><span data-action="app:sent@window->reactive#runOps" data-reactive-ops-param='${record}'></span></div>`)
  document.dispatchEvent(new window.CustomEvent("app:sent", { bubbles: true, cancelable: true }))

  expect(state().queue).toHaveLength(0)
})

test("a custom event whose submitter is no element is queued before connect, as runOps runs it", async () => {
  const record = JSON.stringify({ on: "app:sent", except_submitter: "[formaction]", ops: [] })
  const root = await mount(`<div id="w" data-controller="reactive"><span id="s" data-action="app:sent->reactive#runOps" data-reactive-ops-param='${record}'></span></div>`)
  root.querySelector("#s").dispatchEvent(
    new window.CustomEvent("app:sent", { bubbles: true, cancelable: true, detail: { formSubmission: { submitter: "apply" } } }),
  )

  expect(state().queue).toHaveLength(1)
})

test("a submitter whose matches() answers a truthy non-true value is queued before connect, as runOps runs it", async () => {
  const record = JSON.stringify({ on: "app:sent", except_submitter: "[formaction]", ops: [] })
  const root = await mount(`<div id="w" data-controller="reactive"><span id="s" data-action="app:sent->reactive#runOps" data-reactive-ops-param='${record}'></span></div>`)
  const submitter = { matches: () => 1 }
  root.querySelector("#s").dispatchEvent(
    new window.CustomEvent("app:sent", { bubbles: true, cancelable: true, detail: { formSubmission: { submitter } } }),
  )

  expect(state().queue).toHaveLength(1)
})

// The replay carries the submit's submitter and detail, so a record skipped
// for its submitter stays skipped when a sibling record queued the submit.
test("a submit queued for a sibling record replays without running the except_submitter record", async () => {
  const records = [
    JSON.stringify({ on: "submit", prevent: false, except_submitter: "[formaction]", ops: [["hide", { to: "#cleared" }]] }),
    JSON.stringify({ on: "submit", prevent: false, ops: [["hide", { to: "#always" }]] }),
  ].join(" ")
  const root = await mount(`
    <div id="f" data-controller="reactive">
      <p id="cleared">c</p><p id="always">a</p>
      <form data-action="submit->reactive#runOps" data-reactive-ops-param='${records}'>
        <button id="preview" formaction="/items/preview">Preview</button>
      </form>
    </div>`)
  globalThis.Event = window.Event
  submitBy(root.querySelector("form"), root.querySelector("#preview"))
  expect(state().queue).toHaveLength(1)

  realConnect(root)

  expect(root.querySelector("#always").hidden).toBe(true)
  expect(root.querySelector("#cleared").hidden).toBe(false)
})

test("a :once trigger fired three times replays once, leaving the markup alone", async () => {
  const root = await mount(`<div id="p" data-controller="reactive"><button data-action="click->reactive#dispatch:once mouseover->reactive#dispatch">Go</button></div>`)
  const button = root.querySelector("button")
  click(button)
  click(button)
  click(button)
  const { calls } = connect(root)

  expect(calls).toHaveLength(1)
  // Untouched: a morph writing the same data-action back re-arms nothing.
  expect(button.getAttribute("data-action")).toBe("click->reactive#dispatch:once mouseover->reactive#dispatch")
})

// Count real dispatches through the reactive:before-dispatch veto point (the
// veto also keeps the test from enqueueing a fetch).
function countDispatches(root) {
  const seen = []
  root.addEventListener("reactive:before-dispatch", (event) => {
    seen.push(event.detail.action)
    event.preventDefault()
  })
  return seen
}

function realConnect(root) {
  const controller = new ReactiveController()
  controller.element = root
  // A server component's root (its triggers dispatch here): it has a token. A
  // tokenless root would hand them to a root above it (issue #410).
  controller.tokenValue = "tok"
  controller.connect()
  return controller
}

const liveEvent = (el, type) => ({ type, target: el, currentTarget: el, params: { action: "load" }, preventDefault() {} })

// Stimulus's window listener: currentTarget is the window, params come from
// the element carrying the descriptor.
const liveWindowEvent = (key) => ({
  type: "keydown",
  key,
  target: document.body,
  currentTarget: window,
  params: { action: "toggle", window: true },
  preventDefault() {},
})

test("after a :once replay, the still-armed Stimulus listener's one firing is swallowed", async () => {
  const root = await mount(`<div id="p" data-controller="reactive"><button data-action="click->reactive#dispatch:once" data-reactive-action-param="load">Go</button></div>`)
  const button = root.querySelector("button")
  const seen = countDispatches(root)
  click(button)
  click(button)
  const controller = realConnect(root)
  expect(seen).toEqual(["load"])

  controller.dispatch(liveEvent(button, "click"))
  expect(seen).toEqual(["load"])
})

test("a sibling descriptor with another key filter is not swallowed by a spent :once", async () => {
  const root = await mount(`<div id="p" data-controller="reactive"><input data-action="keydown.enter->reactive#dispatch:once keydown.esc->reactive#dispatch" data-reactive-action-param="load"></div>`)
  const input = root.querySelector("input")
  const seen = countDispatches(root)
  input.dispatchEvent(new window.KeyboardEvent("keydown", { key: "Enter", bubbles: true, cancelable: true }))
  const controller = realConnect(root)
  expect(seen).toEqual(["load"])

  // Escape comes from the OTHER descriptor: it must run.
  controller.dispatch({ ...liveEvent(input, "keydown"), key: "Escape" })
  expect(seen).toEqual(["load", "load"])
  // Enter comes from the spent one: swallowed.
  controller.dispatch({ ...liveEvent(input, "keydown"), key: "Enter" })
  expect(seen).toEqual(["load", "load"])
})

test("a regular sibling descriptor of the same type still fires after a :once replay", async () => {
  const root = await mount(`<div id="p" data-controller="reactive"><button data-action="click->reactive#dispatch:once click->reactive#dispatch" data-reactive-action-param="load">Go</button></div>`)
  const button = root.querySelector("button")
  const seen = countDispatches(root)
  click(button)
  const controller = realConnect(root)
  expect(seen).toEqual(["load", "load"])

  // The next live click reaches dispatch twice (once binding + regular one):
  // the spent once call is swallowed, the regular one runs.
  const event = liveEvent(button, "click")
  controller.dispatch(event)
  controller.dispatch(event)
  expect(seen).toEqual(["load", "load", "load"])
})

test("entries of a root that left the page are purged by the next connect, warned under verbose", async () => {
  const wrapper = await mount(`
    <div>
      <div id="gone" data-controller="reactive"><button data-action="click->reactive#dispatch">Go</button></div>
      <div id="here" data-controller="reactive" data-reactive-verbose="true"></div>
    </div>`)
  const gone = wrapper.querySelector("#gone")
  click(gone.querySelector("button"))
  gone.remove()
  connect(wrapper.querySelector("#here"))

  expect(state().queue).toHaveLength(0)
  expect(warns.join("\n")).toContain("left the page")
})

test("an entry whose element left the root warns under verbose", async () => {
  const root = await mount(`<div id="p" data-controller="reactive" data-reactive-verbose="true"><button data-action="click->reactive#dispatch">Go</button></div>`)
  const button = root.querySelector("button")
  click(button)
  button.remove()
  const { calls } = connect(root)

  expect(calls).toHaveLength(0)
  expect(warns.join("\n")).toContain("left the root")
})

test("the replay re-checks a key filter against the app's own key mappings", async () => {
  const root = await mount(`<div id="k" data-controller="reactive"><input data-action="keydown.enter->reactive#dispatch"></div>`)
  root.querySelector("input").dispatchEvent(new window.KeyboardEvent("keydown", { key: "Enter", bubbles: true, cancelable: true }))
  const controller = new ReactiveController()
  controller.element = root
  controller.tokenValue = "tok" // a server component's root (issue #410)
  // An app schema that remapped `enter` to another key: Stimulus would not fire.
  controller.application = { schema: { keyMappings: { enter: "F13" } } }
  const calls = []
  controller.dispatch = (event) => calls.push(event)
  controller.connect()

  expect(calls).toHaveLength(0)
})

test("the root stops being recorded from the START of connect() (connect-time seeds dispatch real events)", async () => {
  const root = await mount(`<div data-controller="reactive"></div>`)
  let joinedBeforeSetup = null
  // connect() reads the root's id first thing (the root-id guard).
  Object.defineProperty(root, "id", {
    get() {
      joinedBeforeSetup ??= state().connected.has(root)
      return "p"
    },
  })
  connect(root)

  expect(joinedBeforeSetup).toBe(true)
})

test("connect() drops entries older than the TTL, warning under verbose", async () => {
  document.head.innerHTML = `<meta name="phlex-reactive-early-ttl" content="50">`
  const root = await mount(`<div id="p" data-controller="reactive" data-reactive-verbose="true"><button data-action="click->reactive#dispatch">Go</button></div>`)
  click(root.querySelector("button"))
  advanceClock(51)
  const { calls } = connect(root)

  expect(calls).toHaveLength(0)
  expect(state().queue).toHaveLength(0)
  expect(warns.join("\n")).toContain("TTL")
})

test("connect() drops entries whose element left the root, silently without verbose", async () => {
  const root = await mount(`<div id="p" data-controller="reactive"><button data-action="click->reactive#dispatch">Go</button></div>`)
  const button = root.querySelector("button")
  click(button)
  button.remove()
  const { calls } = connect(root)

  expect(calls).toHaveLength(0)
  expect(state().queue).toHaveLength(0)
  expect(warns).toHaveLength(0)
})

test("an entry's age counts from CAPTURE, not from when its event object was created", async () => {
  document.head.innerHTML = `<meta name="phlex-reactive-early-ttl" content="50">`
  const root = await mount(`<div id="p" data-controller="reactive" data-action="panel:opened->reactive#dispatch"></div>`)
  // An app may build an event once and dispatch it much later.
  const reused = new window.CustomEvent("panel:opened")
  Object.defineProperty(reused, "timeStamp", { value: performance.now() - 60_000 })
  root.dispatchEvent(reused)
  const { calls } = connect(root)

  expect(calls).toHaveLength(1)
})

// --- early.js: delete/backspace filters outside shortcut:, key sequences (issue #491)
// "keydown.backspace" renders a BARE keydown descriptor (Stimulus lacks the
// key): before connect, the record's `on` (on_client) or the key param (on())
// decides what is queued and prevented, so typing in the field is left alone.

const CHIPS = (record) =>
  `<div id="p" data-controller="reactive"><input id="q" data-action="keydown->reactive#runOps" data-reactive-ops-param='${JSON.stringify(record)}'></div>`

test("a bare keydown.backspace record leaves every other key in its field alone before connect", async () => {
  await mount(CHIPS({ on: "keydown.backspace", ops: [] }))
  const input = document.querySelector("#q")
  const events = ["a", "Delete", "Enter"].map((key) => press(input, key))
  events.push(press(input, "Backspace", { shiftKey: true }))

  expect(events.some((event) => event.defaultPrevented)).toBe(false)
  expect(state().queue).toHaveLength(0)
})

test("a bare keydown.backspace record queues and prevents Backspace before connect, and replays it once", async () => {
  const root = await mount(CHIPS({ on: "keydown.backspace", ops: [] }))
  const event = press(document.querySelector("#q"), "Backspace")

  expect(event.defaultPrevented).toBe(true)
  expect(state().queue).toHaveLength(1)
  const { calls } = connect(root)
  expect(calls.map((call) => call.method)).toEqual(["runOps"])
})

test("a bare keydown.backspace record with prevent:false keeps Backspace's default before connect", async () => {
  await mount(CHIPS({ on: "keydown.backspace", prevent: false, ops: [] }))
  const event = press(document.querySelector("#q"), "Backspace")

  expect(event.defaultPrevented).toBe(false)
  expect(state().queue).toHaveLength(1)
})

test("a bare keydown record beside a delete record still hears every key", async () => {
  const records = `${JSON.stringify({ on: "keydown.delete", ops: [] })} ${JSON.stringify({ on: "keydown", prevent: false, ops: [] })}`
  await mount(`<div id="p" data-controller="reactive"><input id="q" data-action="keydown->reactive#runOps keydown->reactive#runOps" data-reactive-ops-param='${records}'></div>`)
  const input = document.querySelector("#q")
  const typed = press(input, "a")
  const removed = press(input, "Delete")

  expect(typed.defaultPrevented).toBe(false)
  expect(removed.defaultPrevented).toBe(true)
  expect(state().queue).toHaveLength(2)
})

test("on(event: keydown.backspace): only Backspace is queued and prevented before connect", async () => {
  const root = await mount(
    `<div id="p" data-controller="reactive"><input id="q" data-action="keydown->reactive#dispatch" data-reactive-action-param="pop" data-reactive-key-param="backspace"></div>`,
  )
  const input = document.querySelector("#q")
  const typed = press(input, "a")
  expect(typed.defaultPrevented).toBe(false)
  expect(state().queue).toHaveLength(0)

  const event = press(input, "Backspace")
  expect(event.defaultPrevented).toBe(true)
  expect(state().queue).toHaveLength(1)
  const { calls } = connect(root)
  expect(calls.map((call) => call.method)).toEqual(["dispatch"])
})

test("an on_client record on a dotted custom event is still queued and prevented before connect", async () => {
  const root = await mount(
    `<div id="p" data-controller="reactive"><div id="t" data-action="panel.opened->reactive#runOps" data-reactive-ops-param='${JSON.stringify({ on: "panel.opened", ops: [] })}'></div></div>`,
  )
  const event = fire(root.querySelector("#t"), "panel.opened")

  expect(event.defaultPrevented).toBe(true)
  expect(state().queue).toHaveLength(1)
})

test("a custom event named like a key event (keyword.backspace) is recorded by its whole name", async () => {
  const root = await mount(
    `<div id="p" data-controller="reactive"><div id="t" data-action="keyword.backspace->reactive#runOps" data-reactive-ops-param='${JSON.stringify({ on: "keyword.backspace", ops: [] })}'></div></div>`,
  )
  fire(root.querySelector("#t"), "keyword.backspace")

  expect(state().queue).toHaveLength(1)
})

test("a Stimulus-filtered record beside a bare backspace record leaves other keys alone before connect", async () => {
  const records = `${JSON.stringify({ on: "keydown.enter", ops: [] })} ${JSON.stringify({ on: "keydown.backspace", prevent: false, ops: [] })}`
  await mount(`<div id="p" data-controller="reactive"><input id="q" data-action="keydown.enter->reactive#runOps keydown->reactive#runOps" data-reactive-ops-param='${records}'></div>`)
  const input = document.querySelector("#q")
  const typed = press(input, "a")
  expect(typed.defaultPrevented).toBe(false)
  expect(state().queue).toHaveLength(0)

  const enter = press(input, "Enter")
  expect(enter.defaultPrevented).toBe(true)
  expect(state().queue).toHaveLength(1)
})

test("a window-bound keydown.backspace record queues only Backspace before connect (never prevented)", async () => {
  const record = JSON.stringify({ on: "keydown.backspace", window: true, ops: [] })
  await mount(`<div id="p" data-controller="reactive"><span data-action="keydown@window->reactive#runOps" data-reactive-ops-param='${record}'></span></div>`)
  const typed = press(document.body, "a")
  expect(state().queue).toHaveLength(0)

  const backspace = press(document.body, "Backspace")
  expect(typed.defaultPrevented || backspace.defaultPrevented).toBe(false)
  expect(state().queue).toHaveLength(1)
})

test("a key sequence is never prevented before connect, and its strokes are not replayed into it", async () => {
  onPlatform("Linux x86_64")
  try {
    const root = await mount(
      `<div id="p" data-controller="reactive"><span data-action="keydown@window->reactive#dispatch" data-reactive-action-param="go" data-reactive-window-param="true" data-reactive-shortcut-param="g i"></span></div>`,
    )
    const seen = countDispatches(root)
    const events = ["g", "i"].map((key) => press(document.body, key))
    expect(events.some((event) => event.defaultPrevented)).toBe(false)
    // Not even queued: the replay could never run it, and the queue is bounded.
    expect(state().queue).toHaveLength(0)

    realConnect(root)
    expect(seen).toEqual([])
  } finally {
    restorePlatform()
  }
})

test("an on_client key sequence beside a plain window keydown: only the plain one is queued", async () => {
  onPlatform("Linux x86_64")
  try {
    const seq = JSON.stringify({ on: "keydown", window: true, ops: [], shortcut: "g i" }).replaceAll(" ", "\\u0020")
    await mount(`<div id="p" data-controller="reactive"><span data-action="keydown@window->reactive#runOps" data-reactive-ops-param='${seq}'></span></div>`)
    press(document.body, "g")
    expect(state().queue).toHaveLength(0)

    const plain = JSON.stringify({ on: "keydown", window: true, ops: [] })
    await mount(`<div id="p" data-controller="reactive"><span data-action="keydown@window->reactive#runOps" data-reactive-ops-param='${seq} ${plain}'></span></div>`)
    press(document.body, "g")
    expect(state().queue).toHaveLength(1)
  } finally {
    restorePlatform()
  }
})

test("two instances of early.js (a bundled copy beside the pinned one) still replay an event once", async () => {
  const { startEarly: startSecond } = await import("../../app/javascript/phlex/reactive/early.js?second-instance")
  expect(startSecond).not.toBe(startEarly)
  startSecond(document)
  const root = await mount(`<div id="p" data-controller="reactive"><button data-action="click->reactive#dispatch">Go</button></div>`)
  click(root.querySelector("button"))
  expect(state().queue).toHaveLength(2)
  const { calls } = connect(root)

  expect(calls).toHaveLength(1)
  expect(state().queue).toHaveLength(0)
})

test("the default TTL is 10 seconds", async () => {
  const root = await mount(`<div id="p" data-controller="reactive"><button data-action="click->reactive#dispatch">Go</button></div>`)
  click(root.querySelector("button"))
  advanceClock(9_000)
  const { calls } = connect(root)

  expect(calls).toHaveLength(1)
})

test("disconnect() clears the marker and the connected membership", async () => {
  const root = await mount(`<div id="p" data-controller="reactive"></div>`)
  const { controller } = connect(root)
  controller.disconnect()

  expect(root.hasAttribute("data-reactive-connected")).toBe(false)
  expect(state().connected.has(root)).toBe(false)
})

