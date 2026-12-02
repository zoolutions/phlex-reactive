// Issue #492: reactive_listnav(highlight: :first) and what every highlight-mode
// listnav gains with it.
//
//   data-reactive-listnav-option-param="[role=option]"
//   data-reactive-listnav-highlight-param="first"
//
// With the highlight param the first navigable option is highlighted whenever
// none is: at connect, after a filter pass, after a morph of the root or a
// stream into it. A highlight the user moved survives while its option is
// visible; a changed query puts it back on the first. Home/End move it only
// while the query is empty (ctrl always), and meta/ctrl+Enter clicks the
// option with that modifier held.
//
// The highlight: :first highlight is announced: aria-selected on the option
// (unless it carries one the client did not write) and aria-activedescendant
// on the input. Without the param no ARIA is written or removed (an app may
// own it). In both modes an option under a hidden ancestor (up to the root)
// is not navigable.
//
// happy-dom, so selectors, events and attributes are real.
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
  for (const key of ["document", "window", "Event", "CustomEvent", "MouseEvent", "MutationObserver"]) {
    SAVED[key] = globalThis[key]
  }
  globalThis.document = window.document
  globalThis.window = window
  globalThis.Event = window.Event
  globalThis.CustomEvent = window.CustomEvent
  globalThis.MouseEvent = window.MouseEvent
  globalThis.MutationObserver = window.MutationObserver
  document.body.innerHTML = ""
})

afterEach(() => {
  for (const [key, value] of Object.entries(SAVED)) globalThis[key] = value
})

const flush = () => new Promise((resolve) => setTimeout(resolve, 0))

const FILTER = `data-reactive-filter-input='[name="q"]' data-reactive-filter-option="[role=option]"`
const OPTIONS = `<li role="option">Apple</li><li role="option">Apricot</li><li role="option">Banana</li>`

// A root with a listnav input (highlight: :first unless `first: false`) and its
// options; `filter` adds reactive_filter on the root, `token` makes it a
// token root (client-only, the issue's own shape, by default).
async function mount({ first = true, filter = false, token = false, value = "", options = OPTIONS, rootAttrs = "", extra = "" } = {}) {
  const highlight = first ? `data-reactive-listnav-highlight-param="first"` : ""
  document.body.innerHTML = `<div id="r" data-controller="reactive" ${token ? `data-reactive-token-value="tok"` : ""} ${filter ? FILTER : ""} ${rootAttrs}>
    <input name="q" value="${value}" data-reactive-listnav-option-param="[role=option]" ${highlight}>
    <ul id="list" role="listbox">${options}</ul>${extra}</div>`
  return connectRoot()
}

async function connectRoot() {
  const controller = new ReactiveController()
  controller.element = document.getElementById("r")
  controller.connect()
  await flush()
  return controller
}

const selected = () => [...document.querySelectorAll("[role=option][aria-selected=true]")].map((el) => el.textContent)

const input = () => document.querySelector("input[name=q]")
const option = (text) => [...document.querySelectorAll("[role=option]")].find((el) => el.textContent === text)
const highlighted = () => [...document.querySelectorAll("[data-reactive-highlighted]")].map((el) => el.textContent)

// What Stimulus hands a keydown action: the input as currentTarget.
function key({ meta = false, ctrl = false } = {}) {
  return {
    currentTarget: input(),
    target: input(),
    metaKey: meta,
    ctrlKey: ctrl,
    defaultPrevented: false,
    preventDefault() {
      this.defaultPrevented = true
    },
  }
}

async function type(value) {
  input().value = value
  input().dispatchEvent(new window.Event("input", { bubbles: true }))
  await flush()
}

test("highlights the first option at connect, and announces it", async () => {
  await mount()

  expect(highlighted()).toEqual(["Apple"])
  const apple = option("Apple")
  expect(apple.getAttribute("aria-selected")).toBe("true")
  expect(apple.id).not.toBe("")
  expect(input().getAttribute("aria-activedescendant")).toBe(apple.id)
})

test("keeps an option's own id for aria-activedescendant", async () => {
  await mount({ options: `<li role="option" id="opt-apple">Apple</li><li role="option">Banana</li>` })

  expect(option("Apple").id).toBe("opt-apple")
  expect(input().getAttribute("aria-activedescendant")).toBe("opt-apple")
})

test("without the highlight param nothing is highlighted or announced at connect", async () => {
  await mount({ first: false })

  expect(highlighted()).toEqual([])
  expect(option("Apple").hasAttribute("aria-selected")).toBe(false)
  expect(option("Apple").hasAttribute("id")).toBe(false)
  expect(input().hasAttribute("aria-activedescendant")).toBe(false)
})

test("typing moves the highlight to the first visible option after the filter pass", async () => {
  await mount({ filter: true })

  await type("ban")
  expect(highlighted()).toEqual(["Banana"])
  expect(input().getAttribute("aria-activedescendant")).toBe(option("Banana").id)
  expect(option("Apple").hasAttribute("aria-selected")).toBe(false)
})

test("backspacing that reveals an earlier option puts the highlight on it", async () => {
  await mount({ filter: true, value: "apr" })
  expect(highlighted()).toEqual(["Apricot"])

  await type("ap")
  expect(highlighted()).toEqual(["Apple"])
})

test("a highlight the user moved survives a reseed and a filter pass with the same query", async () => {
  const controller = await mount({ filter: true, token: true, value: "ap" })
  controller.listnavNext(key())
  expect(highlighted()).toEqual(["Apricot"])

  const root = document.getElementById("r")
  root.dispatchEvent(new window.Event("reactive:streamed"))
  root.dispatchEvent(new window.Event("turbo:morph-element", { bubbles: true }))
  await flush()
  expect(highlighted()).toEqual(["Apricot"])

  // The same query filtered again (an input event that changed nothing).
  await type("ap")
  expect(highlighted()).toEqual(["Apricot"])
})

test("a changed query puts the highlight back on the first option", async () => {
  const controller = await mount({ filter: true, value: "a" })
  controller.listnavNext(key())
  controller.listnavNext(key())
  expect(highlighted()).toEqual(["Banana"])

  // Cleared: Banana is still visible, but the query changed.
  await type("")
  expect(highlighted()).toEqual(["Apple"])
})

test("a morph that re-renders the options without the highlight puts it on the first", async () => {
  const controller = await mount()
  controller.listnavNext(key())
  expect(highlighted()).toEqual(["Apricot"])

  // Idiomorph drops what the server did not render: the highlight and its ARIA.
  for (const attr of ["data-reactive-highlighted", "aria-selected", "data-reactive-aria-selected"]) {
    option("Apricot").removeAttribute(attr)
  }
  option("Apricot").dispatchEvent(new window.Event("turbo:morph-element", { bubbles: true }))
  await flush()

  expect(highlighted()).toEqual(["Apple"])
  expect(selected()).toEqual(["Apple"])
})

test("a changed query with no filter resets at the next morph (a server search)", async () => {
  const controller = await mount()
  controller.listnavNext(key())
  expect(highlighted()).toEqual(["Apricot"])

  input().value = "ap"
  // The reply morph replaced the options: Idiomorph drops the attributes the server did not render.
  document.getElementById("list").innerHTML = `<li role="option">Apple</li><li role="option">Apricot</li>`
  document.getElementById("list").dispatchEvent(new window.Event("turbo:morph-element", { bubbles: true }))
  await flush()

  expect(highlighted()).toEqual(["Apple"])
})

test("a stream that replaces the options highlights the first new one (token root)", async () => {
  await mount({ token: true })

  document.getElementById("list").innerHTML = `<li role="option">Cherry</li><li role="option">Date</li>`
  document.getElementById("r").dispatchEvent(new window.Event("reactive:streamed"))
  await flush()

  expect(highlighted()).toEqual(["Cherry"])
  expect(input().getAttribute("aria-activedescendant")).toBe(option("Cherry").id)
})

test("a stream into a client-only root re-filters and re-highlights", async () => {
  const controller = await mount({ filter: true, value: "ap" })
  expect(highlighted()).toEqual(["Apple"])
  controller.listnavNext(key())

  document.getElementById("list").innerHTML =
    `<li role="option">Blueberry</li><li role="option">Apex</li><li role="option">Apple</li>`
  document.getElementById("r").dispatchEvent(new window.Event("reactive:streamed"))
  await flush()

  expect(option("Blueberry").hidden).toBe(true)
  expect(highlighted()).toEqual(["Apex"])
  expect(input().getAttribute("aria-activedescendant")).toBe(option("Apex").id)
})

test("a stream into a client-only root without a filter re-highlights", async () => {
  await mount()

  document.getElementById("list").innerHTML = `<li role="option">Cherry</li><li role="option">Date</li>`
  document.getElementById("r").dispatchEvent(new window.Event("reactive:streamed"))
  await flush()

  expect(highlighted()).toEqual(["Cherry"])
  expect(input().getAttribute("aria-activedescendant")).toBe(option("Cherry").id)
})

for (const token of [false, true]) {
  test(`a morph that brings the input into a root whose filter is wired highlights it (token: ${token})`, async () => {
    const tokenAttr = token ? `data-reactive-token-value="tok"` : ""
    document.body.innerHTML = `<div id="r" data-controller="reactive" ${tokenAttr} ${FILTER}><div id="panel"></div></div>`
    await connectRoot()

    // What a morph that opened the panel leaves: new nodes, then turbo:morph-element.
    document.getElementById("panel").innerHTML = `<input name="q" value=""
      data-reactive-listnav-option-param="[role=option]" data-reactive-listnav-highlight-param="first">
      <ul id="list" role="listbox">${OPTIONS}</ul>`
    document.getElementById("panel").dispatchEvent(new window.Event("turbo:morph-element", { bubbles: true }))
    await flush()
    expect(highlighted()).toEqual(["Apple"])

    await type("ban")
    expect(highlighted()).toEqual(["Banana"])
    expect(selected()).toEqual(["Banana"])
    expect(input().getAttribute("aria-activedescendant")).toBe(option("Banana").id)
  })
}

test("a filter whose input is missing does not keep the highlight from a stream", async () => {
  await mount({ rootAttrs: `data-reactive-filter-input='[name="other"]' data-reactive-filter-option="[role=option]"` })
  expect(highlighted()).toEqual(["Apple"])

  document.getElementById("list").innerHTML = `<li role="option">Cherry</li><li role="option">Date</li>`
  document.getElementById("r").dispatchEvent(new window.Event("reactive:streamed"))
  await flush()

  expect(highlighted()).toEqual(["Cherry"])
})

test("an automatic highlight never scrolls; a key move does", async () => {
  const scrolled = []
  const original = window.HTMLElement.prototype.scrollIntoView
  window.HTMLElement.prototype.scrollIntoView = function () {
    scrolled.push(this.textContent)
  }
  try {
    const controller = await mount({ filter: true })
    await type("b")
    expect(highlighted()).toEqual(["Banana"])
    expect(scrolled).toEqual([])

    await type("")
    controller.listnavNext(key())
    expect(scrolled).toEqual(["Apricot"])
  } finally {
    window.HTMLElement.prototype.scrollIntoView = original
  }
})

test("a key an IME is composing with is never a listnav key", async () => {
  const controller = await mount()
  let clicks = 0
  option("Apple").addEventListener("click", () => clicks++)

  const enter = { ...key(), isComposing: true }
  controller.listnavPick(enter)
  controller.listnavNext({ ...key(), keyCode: 229 })

  expect(clicks).toBe(0)
  expect(enter.defaultPrevented).toBe(false)
  expect(highlighted()).toEqual(["Apple"])
})

test("a restored Turbo snapshot keeps one aria-selected", async () => {
  await mount({ filter: true })
  await type("ban")
  expect(selected()).toEqual(["Banana"])

  // Turbo restores a CLONE of the page it cached (a clone keeps the typed
  // value), then connects it afresh.
  input().setAttribute("value", input().value)
  const snapshot = document.getElementById("r").outerHTML
  document.body.innerHTML = snapshot
  await connectRoot()
  await type("")

  expect(highlighted()).toEqual(["Apple"])
  expect(selected()).toEqual(["Apple"])
})

test("Home and End move the highlight while the query is empty", async () => {
  const controller = await mount()

  const end = key()
  controller.listnavLast(end)
  expect(end.defaultPrevented).toBe(true)
  expect(highlighted()).toEqual(["Banana"])

  const home = key()
  controller.listnavFirst(home)
  expect(home.defaultPrevented).toBe(true)
  expect(highlighted()).toEqual(["Apple"])
})

test("Home and End leave a filled query's caret alone; ctrl+Home/End still move", async () => {
  const controller = await mount({ value: "a" })

  const end = key()
  controller.listnavLast(end)
  expect(end.defaultPrevented).toBe(false)
  expect(highlighted()).toEqual(["Apple"])

  const ctrlEnd = key({ ctrl: true })
  controller.listnavLast(ctrlEnd)
  expect(ctrlEnd.defaultPrevented).toBe(true)
  expect(highlighted()).toEqual(["Banana"])

  const ctrlHome = key({ ctrl: true })
  controller.listnavFirst(ctrlHome)
  expect(highlighted()).toEqual(["Apple"])
})

test("Enter clicks the highlighted option once, with no modifier", async () => {
  const controller = await mount({
    options: `<a role="option" href="/items/1">Apple</a><a role="option" href="/items/2">Apricot</a>`,
  })
  const clicks = []
  option("Apple").addEventListener("click", (event) => {
    event.preventDefault()
    clicks.push([event.metaKey, event.ctrlKey])
  })

  const enter = key()
  controller.listnavPick(enter)
  expect(enter.defaultPrevented).toBe(true)
  expect(clicks).toEqual([[false, false]])
})

test("meta+Enter and ctrl+Enter click the option with that modifier held", async () => {
  const controller = await mount({
    options: `<a role="option" href="/items/1">Apple</a><a role="option" href="/items/2">Apricot</a>`,
  })
  const clicks = []
  option("Apple").addEventListener("click", (event) => {
    event.preventDefault()
    clicks.push({ meta: event.metaKey, ctrl: event.ctrlKey, bubbles: event.bubbles, cancelable: event.cancelable })
  })

  controller.listnavPick(key({ meta: true }))
  controller.listnavPick(key({ ctrl: true }))

  expect(clicks).toEqual([
    { meta: true, ctrl: false, bubbles: true, cancelable: true },
    { meta: false, ctrl: true, bubbles: true, cancelable: true },
  ])
})

test("options under a hidden ancestor are skipped (highlight: :first)", async () => {
  await mount({
    options: `<div id="fruit" hidden><li role="option">Apple</li></div><div><li role="option">Banana</li></div>`,
  })

  expect(highlighted()).toEqual(["Banana"])
})

test("options under a hidden ancestor are skipped by the arrows without highlight:", async () => {
  const controller = await mount({
    first: false,
    options: `<div hidden><li role="option">Apple</li></div><li role="option">Banana</li><li role="option">Cherry</li>`,
  })

  controller.listnavNext(key())
  expect(highlighted()).toEqual(["Banana"])
  controller.listnavPrev(key())
  expect(highlighted()).toEqual(["Cherry"])
})

test("Enter after the highlighted group was hidden picks the first visible option", async () => {
  const controller = await mount({
    options: `<div id="g1"><li role="option">Apple</li></div><div><li role="option">Banana</li></div>`,
  })
  expect(highlighted()).toEqual(["Apple"])
  let banana = 0
  option("Banana").addEventListener("click", () => banana++)

  document.getElementById("g1").hidden = true
  controller.listnavPick(key())

  expect(banana).toBe(1)
  expect(highlighted()).toEqual(["Banana"])
})

test("a nested root's options are never highlighted", async () => {
  await mount({
    options: `<div data-controller="reactive" id="inner"><li role="option">Inner</li></div><li role="option">Outer</li>`,
  })

  expect(highlighted()).toEqual(["Outer"])
})

test("the arrows move aria-selected and aria-activedescendant (highlight: :first)", async () => {
  const controller = await mount()

  controller.listnavNext(key())
  expect(option("Apple").hasAttribute("aria-selected")).toBe(false)
  expect(option("Apricot").getAttribute("aria-selected")).toBe("true")
  expect(input().getAttribute("aria-activedescendant")).toBe(option("Apricot").id)
})

test("without highlight: the arrows and Escape write and remove no ARIA (an app's pick mark stays)", async () => {
  const controller = await mount({
    first: false,
    options: `<li role="option">Apple</li><li role="option" id="picked" aria-selected="true">Apricot</li><li role="option">Banana</li>`,
  })
  input().setAttribute("aria-activedescendant", "picked")

  controller.listnavNext(key())
  controller.listnavNext(key())
  controller.listnavNext(key())
  expect(highlighted()).toEqual(["Banana"])
  controller.listnavClose(key())

  expect(highlighted()).toEqual([])
  expect(selected()).toEqual(["Apricot"])
  expect(option("Apple").hasAttribute("id")).toBe(false)
  expect(option("Banana").hasAttribute("id")).toBe(false)
  expect(input().getAttribute("aria-activedescendant")).toBe("picked")
})

test("a server-rendered aria-selected is left as the server wrote it", async () => {
  const controller = await mount({
    options: `<li role="option" aria-selected="false">Apple</li><li role="option">Banana</li>`,
  })
  expect(highlighted()).toEqual(["Apple"])
  expect(option("Apple").getAttribute("aria-selected")).toBe("false")

  controller.listnavNext(key())
  expect(option("Apple").getAttribute("aria-selected")).toBe("false")
  expect(option("Banana").getAttribute("aria-selected")).toBe("true")
})

test("an option highlighted, hidden and shown again does not leave two highlights", async () => {
  const controller = await mount({ first: false })
  controller.listnavNext(key())
  expect(highlighted()).toEqual(["Apple"])

  option("Apple").hidden = true
  controller.listnavNext(key())
  option("Apple").hidden = false

  expect(highlighted()).toEqual(["Apricot"])
})

test("a filter pass leaves an app's aria-activedescendant alone (without highlight:)", async () => {
  const controller = await mount({ first: false, filter: true })
  input().setAttribute("aria-activedescendant", "app-owned")
  controller.listnavNext(key())

  await type("ban")
  expect(highlighted()).toEqual([])
  expect(input().getAttribute("aria-activedescendant")).toBe("app-owned")
})

test("a filter pass that hides the highlighted option moves its ARIA (highlight: :first)", async () => {
  await mount({ filter: true })
  expect(selected()).toEqual(["Apple"])

  await type("ban")
  expect(selected()).toEqual(["Banana"])
  expect(input().getAttribute("aria-activedescendant")).toBe(option("Banana").id)
})

test("disconnect stops the morph re-sync", async () => {
  const controller = await mount()
  controller.disconnect()

  document.getElementById("list").innerHTML = `<li role="option">Cherry</li>`
  document.getElementById("r").dispatchEvent(new window.Event("reactive:streamed"))
  await flush()

  expect(highlighted()).toEqual([])
})

test("a tag picked without a filter moves the highlight: :first highlight on", async () => {
  const options = `<li role="option" data-reactive-tag-param="Apple">Apple</li><li role="option" data-reactive-tag-param="Banana">Banana</li>`
  const tags = `data-reactive-tags-field='[name="tags"]'`
  const extra = `<input type="hidden" name="tags" value="">`

  const controller = await mount({ options, rootAttrs: tags, extra })
  expect(highlighted()).toEqual(["Apple"])
  controller.tagsPick({ currentTarget: option("Apple"), preventDefault() {} })
  await flush()
  expect(highlighted()).toEqual(["Banana"])
  expect(selected()).toEqual(["Banana"])
  expect(input().getAttribute("aria-activedescendant")).toBe(option("Banana").id)
})

test("Escape an IME is composing with clears nothing", async () => {
  const controller = await mount({ first: false })
  controller.listnavNext(key())

  controller.listnavClose({ ...key(), isComposing: true })

  expect(highlighted()).toEqual(["Apple"])
})

test("a hidden root's options are not navigable", async () => {
  const controller = await mount({ first: false })
  document.getElementById("r").hidden = true

  const down = key()
  controller.listnavNext(down)

  expect(highlighted()).toEqual([])
  expect(down.defaultPrevented).toBe(false)
})
