// Issue #501: a reactive_listnav(highlight: :first) catches up after a show
// pass (in its root, or a cross-root show target into it), the listnav_reset
// op starts a list over with an unchanged query, and a sync that moves the
// highlight scrolls the option's list (never the page).
//
// happy-dom, so selectors, events and attributes are real (no layout: the
// scroll tests give the list a size by hand).
//
// Run with: bun test spec/javascript
import { test, expect, mock, beforeAll, beforeEach, afterEach } from "bun:test"
import { Window } from "happy-dom"

const window = new Window()
let ReactiveController
const SAVED = {}

beforeAll(async () => {
  mock.module("@hotwired/stimulus", () => ({ Controller: class {} }))
  ReactiveController = (await import("../../app/javascript/phlex/reactive/reactive_controller.js")).default
})

beforeEach(() => {
  for (const key of ["document", "window", "Event", "CustomEvent", "MouseEvent", "MutationObserver", "getComputedStyle"]) {
    SAVED[key] = globalThis[key]
  }
  globalThis.document = window.document
  globalThis.window = window
  globalThis.Event = window.Event
  globalThis.CustomEvent = window.CustomEvent
  globalThis.MouseEvent = window.MouseEvent
  globalThis.MutationObserver = window.MutationObserver
  globalThis.getComputedStyle = window.getComputedStyle.bind(window)
  document.body.innerHTML = ""
})

afterEach(() => {
  for (const [key, value] of Object.entries(SAVED)) globalThis[key] = value
})

const flush = () => new Promise((resolve) => setTimeout(resolve, 0))
const SHOW_EMPTY_KIND = `data-reactive-show='{"any":[[{"field":"kind","equals":""}]]}'`
const LISTNAV = `data-reactive-listnav-option-param="[role=option]"`
const FIRST = `data-reactive-listnav-highlight-param="first"`

async function connect(id = "r") {
  const controller = new ReactiveController()
  controller.element = document.getElementById(id)
  controller.connect()
  await flush()
  return controller
}

// The issue's Picker: "Only B" outside the show binding, Alpha and Beta under
// one that shows while kind is empty.
async function mountPicker({ first = true } = {}) {
  document.body.innerHTML = `<div id="r" data-controller="reactive">
    <input name="kind" type="hidden" value="">
    <input name="q" role="combobox" value="" ${LISTNAV} ${first ? FIRST : ""}>
    <div role="option" data-testid="only-b">Only B</div>
    <div id="group" ${SHOW_EMPTY_KIND}>
      <div role="option">Alpha</div>
      <div role="option">Beta</div>
    </div></div>`
  return connect()
}

const input = () => document.querySelector("input[name=q]")
const option = (text) => [...document.querySelectorAll("[role=option]")].find((el) => el.textContent === text)
const highlighted = () => [...document.querySelectorAll("[data-reactive-highlighted]")].map((el) => el.textContent)
const selected = () => [...document.querySelectorAll("[role=option][aria-selected=true]")].map((el) => el.textContent)
const activedescendant = () => input().getAttribute("aria-activedescendant")

function key(trigger = input()) {
  return { currentTarget: trigger, target: trigger, metaKey: false, ctrlKey: false, preventDefault() {} }
}

async function setKind(value) {
  const kind = document.querySelector("input[name=kind]")
  kind.value = value
  kind.dispatchEvent(new window.Event("input", { bubbles: true }))
  await flush()
}

function run(controller, ops) {
  controller.runOps({ params: { ops }, target: controller.element, preventDefault() {} })
}

// --- the show pass -----------------------------------------------------------

test("a show pass that hides the highlighted option's group moves the highlight to the first navigable option", async () => {
  const controller = await mountPicker()
  controller.listnavNext(key()) // Only B -> Alpha
  controller.listnavNext(key()) // Alpha -> Beta
  expect(highlighted()).toEqual(["Beta"])

  await setKind("b")

  expect(document.getElementById("group").hidden).toBe(true)
  expect(highlighted()).toEqual(["Only B"])
  expect(selected()).toEqual(["Only B"])
  expect(activedescendant()).toBe(option("Only B").id)
})

test("a show pass that leaves nothing navigable clears the highlight and aria-activedescendant", async () => {
  document.body.innerHTML = `<div id="r" data-controller="reactive">
    <input name="kind" type="hidden" value="">
    <input name="q" value="" ${LISTNAV} ${FIRST}>
    <div ${SHOW_EMPTY_KIND}><div role="option">Alpha</div><div role="option">Beta</div></div></div>`
  await connect()
  expect(highlighted()).toEqual(["Alpha"])

  await setKind("b")

  expect(highlighted()).toEqual([])
  expect(selected()).toEqual([])
  expect(input().hasAttribute("aria-activedescendant")).toBe(false)
})

test("a show pass that reveals options when none was navigable highlights the first", async () => {
  document.body.innerHTML = `<div id="r" data-controller="reactive">
    <input name="kind" type="hidden" value="b">
    <input name="q" value="" ${LISTNAV} ${FIRST}>
    <div ${SHOW_EMPTY_KIND} hidden><div role="option">Alpha</div><div role="option">Beta</div></div></div>`
  await connect()
  expect(highlighted()).toEqual([])

  await setKind("")

  expect(highlighted()).toEqual(["Alpha"])
  expect(activedescendant()).toBe(option("Alpha").id)
})

test("a show pass keeps a highlight the arrows moved while its option stays navigable", async () => {
  const controller = await mountPicker()
  controller.listnavNext(key()) // Only B -> Alpha
  await setKind("x") // hides the group
  await setKind("") // shows it again
  expect(highlighted()).toEqual(["Only B"])

  controller.listnavNext(key())
  await setKind("") // a pass that changes nothing
  expect(highlighted()).toEqual(["Alpha"])
})

test("a plain listnav is left alone by a show pass (no highlight, no ARIA)", async () => {
  const controller = await mountPicker({ first: false })
  controller.listnavNext(key()) // Only B
  await setKind("b")
  await setKind("")

  expect(highlighted()).toEqual(["Only B"])
  expect(selected()).toEqual([])
  expect(input().hasAttribute("aria-activedescendant")).toBe(false)
})

test("a cross-root show target that hides another root's group re-syncs that root's listnav", async () => {
  const targets = JSON.stringify({ kind: { "#other-group": [{ field: "kind", equals: "" }] } }).replaceAll('"', "&quot;")
  document.body.innerHTML = `
    <div id="driver" data-controller="reactive" data-reactive-show-targets="${targets}">
      <input name="kind" value="">
    </div>
    <div id="r" data-controller="reactive">
      <input name="q" value="" ${LISTNAV} ${FIRST}>
      <div role="option">Only B</div>
      <div id="other-group"><div role="option">Alpha</div><div role="option">Beta</div></div>
    </div>`
  const listnav = await connect("r")
  await connect("driver")
  listnav.listnavNext(key())
  listnav.listnavNext(key())
  expect(highlighted()).toEqual(["Beta"])

  await setKind("b")

  expect(document.getElementById("other-group").hidden).toBe(true)
  expect(highlighted()).toEqual(["Only B"])
  expect(activedescendant()).toBe(option("Only B").id)
})

// --- listnav_reset -----------------------------------------------------------

// The issue's Path 2 stale state: the arrows moved to Beta, then the open
// chain removed the highlight attribute by hand while the query stayed empty.
test("listnav_reset on the input highlights the first option and drops the stale ARIA", async () => {
  const controller = await mountPicker()
  controller.listnavNext(key())
  controller.listnavNext(key())
  const beta = option("Beta")
  beta.removeAttribute("data-reactive-highlighted")
  expect(beta.getAttribute("aria-selected")).toBe("true")
  expect(activedescendant()).toBe(beta.id)

  run(controller, [["listnav_reset", { to: "[name=q]" }]])

  expect(highlighted()).toEqual(["Only B"])
  expect(selected()).toEqual(["Only B"])
  expect(beta.hasAttribute("aria-selected")).toBe(false)
  expect(beta.hasAttribute("data-reactive-aria-selected")).toBe(false)
  expect(activedescendant()).toBe(option("Only B").id)
})

test("listnav_reset moves a highlight the arrows left, with an unchanged query", async () => {
  const controller = await mountPicker()
  controller.listnavNext(key())
  controller.listnavNext(key())

  run(controller, [["listnav_reset", { to: "[name=q]" }]])
  await flush()

  expect(highlighted()).toEqual(["Only B"])
  expect(selected()).toEqual(["Only B"])
})

test("listnav_reset on the root (or a container) resets every listnav trigger inside it", async () => {
  document.body.innerHTML = `<div id="r" data-controller="reactive">
    <input name="q" value="" data-reactive-listnav-option-param="[data-a]" ${FIRST}>
    <div role="option" data-a>A1</div><div role="option" data-a>A2</div>
    <input name="p" value="" data-reactive-listnav-option-param="[data-b]" ${FIRST}>
    <div role="option" data-b>B1</div><div role="option" data-b>B2</div></div>`
  const controller = await connect()
  controller.listnavNext(key(document.querySelector("[name=q]")))
  controller.listnavNext(key(document.querySelector("[name=p]")))
  expect(highlighted()).toEqual(["A2", "B2"])

  run(controller, [["listnav_reset", { to: "@root" }]])

  expect(highlighted()).toEqual(["A1", "B1"])
  expect(selected()).toEqual(["A1", "B1"])
})

test("listnav_reset after a set_value in the same chain leaves one highlight on the first option", async () => {
  document.body.innerHTML = `<div id="r" data-controller="reactive"
      data-reactive-filter-input='[name="q"]' data-reactive-filter-option="[role=option]">
    <input name="q" value="" ${LISTNAV} ${FIRST}>
    <div role="option">Apple</div><div role="option">Banana</div></div>`
  const controller = await connect()
  input().value = "b"
  input().dispatchEvent(new window.Event("input", { bubbles: true }))
  await flush()
  expect(highlighted()).toEqual(["Banana"])

  run(controller, [
    ["set_value", { to: "[name=q]", value: "" }],
    ["listnav_reset", { to: "[name=q]" }],
  ])
  await flush()

  expect(highlighted()).toEqual(["Apple"])
  expect(selected()).toEqual(["Apple"])
})

test("listnav_reset on a plain listnav clears the highlight and writes no ARIA", async () => {
  const controller = await mountPicker({ first: false })
  controller.listnavNext(key())
  expect(highlighted()).toEqual(["Only B"])

  run(controller, [["listnav_reset", { to: "[name=q]" }]])

  expect(highlighted()).toEqual([])
  expect(selected()).toEqual([])
  expect(input().hasAttribute("aria-activedescendant")).toBe(false)
})

test("listnav_reset leaves a focus-mode listnav alone", async () => {
  document.body.innerHTML = `<div id="r" data-controller="reactive">
    <ul id="menu" role="menu" ${LISTNAV} data-reactive-listnav-focus-param="true">
      <li role="option" tabindex="-1">One</li><li role="option" tabindex="-1" data-reactive-highlighted="true">Two</li>
    </ul></div>`
  const controller = await connect()

  run(controller, [["listnav_reset", { to: "#menu" }]])

  expect(highlighted()).toEqual(["Two"])
})

test("listnav_reset skips a nested root's listnav (it is that root's own)", async () => {
  document.body.innerHTML = `<div id="r" data-controller="reactive">
    <div id="inner" data-controller="reactive">
      <input name="q" value="" ${LISTNAV} ${FIRST}>
      <div role="option">One</div><div role="option">Two</div>
    </div></div>`
  await connect("inner")
  const outer = await connect("r")
  const inner = document.getElementById("inner")
  const two = option("Two")
  inner.querySelector("[data-reactive-highlighted]").removeAttribute("data-reactive-highlighted")
  two.setAttribute("data-reactive-highlighted", "true")

  run(outer, [["listnav_reset", { to: "@root" }]])

  expect(highlighted()).toEqual(["Two"])
})

// --- scrolling ---------------------------------------------------------------

// Give the list a scroll box: happy-dom has no layout, so it keeps whatever
// scrollTop a test writes, which is all the client reads.
function scrollBox(list) {
  list.style.overflowY = "auto"
}

async function mountScrolling({ filter = false, scrolled = 0 } = {}) {
  const options = ["Apple", "Apricot", "Banana", "Blueberry", "Cherry", "Date"]
    .map((name) => `<li role="option">${name}</li>`)
    .join("")
  const filtering = filter ? `data-reactive-filter-input='[name="q"]' data-reactive-filter-option="[role=option]"` : ""
  document.body.innerHTML = `<div id="r" data-controller="reactive" ${filtering}>
    <input name="q" value="" ${LISTNAV} ${FIRST}>
    <ul id="list" role="listbox">${options}</ul></div>`
  scrollBox(document.getElementById("list"))
  document.getElementById("list").scrollTop = scrolled
  return connect()
}

function spyScrollIntoView() {
  const calls = []
  const original = window.HTMLElement.prototype.scrollIntoView
  window.HTMLElement.prototype.scrollIntoView = function () {
    calls.push(this.textContent)
  }
  return { calls, restore: () => (window.HTMLElement.prototype.scrollIntoView = original) }
}

test("listnav_reset scrolls the first option's list back to the top", async () => {
  const controller = await mountScrolling()
  const list = document.getElementById("list")
  for (let i = 0; i < 5; i++) controller.listnavNext(key())
  list.scrollTop = 60
  expect(highlighted()).toEqual(["Date"])

  run(controller, [["listnav_reset", { to: "[name=q]" }]])

  expect(highlighted()).toEqual(["Apple"])
  expect(list.scrollTop).toBe(0)
})

test("a sync that moves the highlight scrolls its list, never the page", async () => {
  const spy = spyScrollIntoView()
  try {
    const controller = await mountScrolling({ filter: true })
    const list = document.getElementById("list")
    for (let i = 0; i < 5; i++) controller.listnavNext(key())
    spy.calls.length = 0
    list.scrollTop = 60

    input().value = "a" // Apple, Apricot, Banana, Date: a new query puts the highlight on Apple
    input().dispatchEvent(new window.Event("input", { bubbles: true }))
    await flush()

    expect(highlighted()).toEqual(["Apple"])
    expect(list.scrollTop).toBe(0)
    expect(spy.calls).toEqual([])
  } finally {
    spy.restore()
  }
})

test("a sync that keeps the highlight, and the connect seed, do not scroll", async () => {
  const controller = await mountScrolling({ filter: true, scrolled: 40 })
  const list = document.getElementById("list")
  expect(highlighted()).toEqual(["Apple"])
  expect(list.scrollTop).toBe(40) // the seed highlighted the first option without scrolling
  controller.listnavNext(key())
  list.scrollTop = 20

  input().dispatchEvent(new window.Event("input", { bubbles: true })) // same query
  await flush()

  expect(highlighted()).toEqual(["Apricot"])
  expect(list.scrollTop).toBe(20)
})

test("the scroll reset leaves a scrolled ancestor that holds the input alone (only the list goes back)", async () => {
  const options = ["Apple", "Apricot", "Banana", "Cherry"].map((name) => `<li role="option">${name}</li>`).join("")
  document.body.innerHTML = `<div id="r" data-controller="reactive"
      data-reactive-filter-input='[name="q"]' data-reactive-filter-option="[role=option]">
    <div id="panel"><input name="q" value="" ${LISTNAV} ${FIRST}><ul id="list" role="listbox">${options}</ul></div></div>`
  const controller = await connect()
  for (let i = 0; i < 3; i++) controller.listnavNext(key())
  const root = document.getElementById("r")
  const panel = document.getElementById("panel")
  const list = document.getElementById("list")
  root.scrollTop = 400
  panel.scrollTop = 900
  list.scrollTop = 60

  input().value = "a"
  input().dispatchEvent(new window.Event("input", { bubbles: true }))
  await flush()
  expect(highlighted()).toEqual(["Apple"])
  expect(list.scrollTop).toBe(0)
  expect(panel.scrollTop).toBe(900)
  expect(root.scrollTop).toBe(400)

  controller.listnavNext(key())
  list.scrollTop = 60
  run(controller, [["listnav_reset", { to: "[name=q]" }]])
  expect(list.scrollTop).toBe(0)
  expect(panel.scrollTop).toBe(900)
  expect(root.scrollTop).toBe(400)
})

test("a re-render that replaces the options does not scroll the list (the highlight did not move)", async () => {
  await mountScrolling()
  const list = document.getElementById("list")
  expect(highlighted()).toEqual(["Apple"])
  list.scrollTop = 60 // the user wheel-scrolled; the highlight stays on Apple

  // A morph or stream rendered the options again: new nodes, no client highlight.
  list.innerHTML = ["Apple", "Apricot", "Banana", "Blueberry"].map((name) => `<li role="option">${name}</li>`).join("")
  list.dispatchEvent(new window.Event("turbo:morph-element", { bubbles: true }))
  await flush()

  expect(highlighted()).toEqual(["Apple"])
  expect(list.scrollTop).toBe(60)
})
