// Unit tests for key sequences on shortcut: (issue #491), and for a
// delete/backspace key filter on a binding that is not a shortcut.
//
// A sequence ("g i", "mod+k m") binds a BARE `keydown@window` descriptor, so
// every keydown reaches the controller. The client keeps ONE page-wide log of
// the last strokes (fed once per keydown, whichever binding hears it first),
// and a binding fires when its strokes end that log, each within `within` ms
// (default 1000) of the one before:
//
//   * an unmatched key breaks the run; a lone modifier and a repeat neither
//     advance nor break it;
//   * a stroke in an editable target breaks it unless inEditable; a stroke
//     another handler prevented breaks it unless handled;
//   * only the completing stroke is prevented; the log is cleared once every
//     binding has seen it, on a Turbo render, on window blur and when focus
//     moves into a field;
//   * an early replay (before connect) never drives a sequence.
//
// "keydown.backspace" / "keydown.delete" outside shortcut: render a bare
// descriptor too (Stimulus's default key map lacks both keys); the record's
// `on` (on_client) or the key param (on()) keeps the filter, matched here.
//
// Run with: bun test spec/javascript
import { test, expect, mock, beforeAll, beforeEach, afterEach } from "bun:test"
import { Window } from "happy-dom"

let ReactiveController
let runtime

const dom = new Window()
const doc = dom.document
const EARLY = Symbol.for("phlex-reactive.early")

beforeAll(async () => {
  mock.module("@hotwired/stimulus", () => ({
    Controller: class {
      constructor() {}
    },
  }))
  runtime = await import("../../app/javascript/phlex/reactive/reactive_controller.js")
  ReactiveController = runtime.default
})

const realNavigator = globalThis.navigator

beforeEach(() => {
  runtime.__resetShortcutSequencesForTest()
  onPlatform("Linux x86_64")
})

afterEach(() => {
  Object.defineProperty(globalThis, "navigator", { value: realNavigator, configurable: true, writable: true })
})

function onPlatform(platform) {
  Object.defineProperty(globalThis, "navigator", { value: { platform }, configurable: true, writable: true })
}

// A root whose ops targets are counters: #p0, #p1, … each count their toggles.
function counters(n = 15) {
  const hits = Array.from({ length: n }, () => 0)
  const els = hits.map((_, i) => ({
    get hidden() {
      return false
    },
    set hidden(_value) {
      hits[i]++
    },
    closest: () => root,
  }))
  const root = {
    events: [],
    isConnected: true,
    id: "nav",
    contains: () => true,
    dispatchEvent(event) {
      this.events.push(event)
    },
    querySelectorAll: (sel) => {
      const match = /^#p(\d+)$/.exec(sel)
      return match ? [els[Number(match[1])]] : []
    },
    setAttribute: () => {},
    removeAttribute: () => {},
    getAttribute: (name) => (name === "data-reactive-verbose" ? "true" : null),
  }
  return { root, hits }
}

function buildController(root = counters().root) {
  const controller = new ReactiveController()
  controller.element = root
  controller.tokenValue = "tok"
  let calls = 0
  globalThis.fetch = () => {
    calls++
    return Promise.resolve({
      redirected: false,
      ok: true,
      headers: { get: () => "text/vnd.turbo-stream.html" },
      text: () => Promise.resolve(""),
    })
  }
  // The page's document hears the log's reset events; nothing else of it is used.
  globalThis.document = {
    querySelector: () => null,
    querySelectorAll: () => [],
    dispatchEvent: () => {},
    addEventListener: (...args) => doc.addEventListener(...args),
  }
  globalThis.window = { Turbo: { renderStreamMessage: () => {} } }
  return { controller, root, calls: () => calls }
}

let clock = 1000
// A keydown as Stimulus's window listener hands it over. Each one is 100 ms
// after the last unless `at` says otherwise.
function keydown(key, { mods = {}, target = doc.body, params = {}, at, repeat = false, currentTarget = globalThis.window } = {}) {
  clock = at ?? clock + 100
  return {
    type: "keydown",
    key,
    repeat,
    metaKey: false,
    ctrlKey: false,
    altKey: false,
    shiftKey: false,
    ...mods,
    target,
    currentTarget,
    params,
    timeStamp: clock,
    defaultPrevented: false,
    preventDefault() {
      this.defaultPrevented = true
    },
  }
}

const toggle = (i) => [["toggle", { to: `#p${i}` }]]
const seq = (shortcut, i = 0, extra = {}) => ({ on: "keydown", window: true, shortcut, ops: toggle(i), ...extra })
const wire = (...records) => records.map((r) => JSON.stringify(r).replaceAll(" ", "\\u0020")).join(" ")
const flush = () => new Promise((resolve) => setTimeout(resolve, 0))

// Press keys through one controller's runOps, one bare descriptor, these records.
function press(controller, ops, keys, options = {}) {
  return keys.map((key) => {
    const event = keydown(key, { ...options, params: { ops } })
    controller.runOps(event)
    return event
  })
}

// --- sequences: timing and order ------------------------------------------------

test("g then i in time runs the ops once; only the i is prevented", () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)

  const [g, i] = press(controller, seq("g i"), ["g", "i"])
  expect(hits[0]).toBe(1)
  expect(g.defaultPrevented).toBe(false)
  expect(i.defaultPrevented).toBe(true)
})

test("i too long after g runs nothing; within: widens the window", () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)

  controller.runOps(keydown("g", { params: { ops: seq("g i") } }))
  const late = keydown("i", { at: clock + 1001, params: { ops: seq("g i") } })
  controller.runOps(late)
  expect(hits[0]).toBe(0)
  expect(late.defaultPrevented).toBe(false)

  const wide = seq({ keys: "g i", within: 2000 })
  controller.runOps(keydown("g", { params: { ops: wide } }))
  controller.runOps(keydown("i", { at: clock + 1900, params: { ops: wide } }))
  expect(hits[0]).toBe(1)
})

test("exactly `within` ms between strokes still fires", () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)

  controller.runOps(keydown("g", { params: { ops: seq("g i") } }))
  controller.runOps(keydown("i", { at: clock + 1000, params: { ops: seq("g i") } }))
  expect(hits[0]).toBe(1)
})

test("g, x, i runs nothing; g, g, i runs", () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)

  press(controller, seq("g i"), ["g", "x", "i"])
  expect(hits[0]).toBe(0)
  press(controller, seq("g i"), ["g", "g", "i"])
  expect(hits[0]).toBe(1)
})

test("a three-stroke sequence fires on its last stroke only", () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)

  const events = press(controller, seq("g o t"), ["g", "o", "t"])
  expect(hits[0]).toBe(1)
  expect(events.map((e) => e.defaultPrevented)).toEqual([false, false, true])
})

test("a lone modifier keydown does not break the run", () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)

  press(controller, seq("g i"), ["g", "Shift", "Control", "i"])
  expect(hits[0]).toBe(1)
})

test("a repeat neither advances nor breaks the run", () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)

  controller.runOps(keydown("g", { params: { ops: seq("g i") } }))
  controller.runOps(keydown("g", { repeat: true, params: { ops: seq("g i") } }))
  controller.runOps(keydown("i", { params: { ops: seq("g i") } }))
  expect(hits[0]).toBe(1)

  // A held i: its repeats do not fire the sequence again.
  controller.runOps(keydown("g", { params: { ops: seq("g i") } }))
  const held = keydown("i", { repeat: true, params: { ops: seq("g i") } })
  controller.runOps(held)
  expect(hits[0]).toBe(1)
  expect(held.defaultPrevented).toBe(false)
})

test("a completed sequence starts over: g, i, i fires once; g, g, g on \"g g\" fires once", () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)

  press(controller, seq("g i"), ["g", "i", "i"])
  expect(hits[0]).toBe(1)

  press(controller, seq("g g", 1), ["g", "g", "g"])
  expect(hits[1]).toBe(1)
})

test("mod+k m: the platform's mod on the first stroke", () => {
  onPlatform("MacIntel")
  const { root, hits } = counters()
  const { controller } = buildController(root)

  controller.runOps(keydown("k", { mods: { ctrlKey: true }, params: { ops: seq("mod+k m") } }))
  controller.runOps(keydown("m", { params: { ops: seq("mod+k m") } }))
  expect(hits[0]).toBe(0)

  controller.runOps(keydown("k", { mods: { metaKey: true }, params: { ops: seq("mod+k m") } }))
  controller.runOps(keydown("m", { params: { ops: seq("mod+k m") } }))
  expect(hits[0]).toBe(1)
})

// --- sequences: editable targets, handled keys -----------------------------------

for (const html of ["<input data-focus>", "<textarea data-focus></textarea>", "<select data-focus></select>", '<div contenteditable="true" data-focus></div>']) {
  test(`typing in ${html} never starts, continues or fires a sequence`, () => {
    doc.body.innerHTML = html
    const field = doc.querySelector("[data-focus]")
    Object.defineProperty(field, "isContentEditable", { value: field.localName === "div", configurable: true })
    const { root, hits } = counters()
    const { controller } = buildController(root)

    for (const [first, second] of [
      [field, field],
      [doc.body, field],
      [field, doc.body],
    ]) {
      runtime.__resetShortcutSequencesForTest()
      controller.runOps(keydown("g", { target: first, params: { ops: seq("g i") } }))
      const last = keydown("i", { target: second, params: { ops: seq("g i") } })
      controller.runOps(last)
      expect(last.defaultPrevented).toBe(false)
    }
    expect(hits[0]).toBe(0)
  })
}

test("inEditable: the sequence runs while typing in a field", () => {
  doc.body.innerHTML = "<input data-focus>"
  const field = doc.querySelector("[data-focus]")
  const { root, hits } = counters()
  const { controller } = buildController(root)

  press(controller, seq({ keys: "g i", inEditable: true }), ["g", "i"], { target: field })
  expect(hits[0]).toBe(1)
})

test("a stroke another handler prevented breaks the run, unless handled: true", () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)

  for (const [spec, expected] of [
    ["g i", 0],
    [{ keys: "g i", handled: true }, 1],
  ]) {
    runtime.__resetShortcutSequencesForTest()
    const g = keydown("g", { params: { ops: seq(spec) } })
    g.preventDefault()
    controller.runOps(g)
    controller.runOps(keydown("i", { params: { ops: seq(spec) } }))
    expect(hits[0]).toBe(expected)
  }
})

test("a single-key shortcut on the prefix fires at once and does not cancel the sequence", () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)
  const ops = wire(seq("g", 1), seq("g i", 0))

  const [g, i] = press(controller, ops, ["g", "i"])
  expect(hits[1]).toBe(1)
  expect(g.defaultPrevented).toBe(true)
  expect(hits[0]).toBe(1)
  expect(i.defaultPrevented).toBe(true)
})

// --- sequences: many bindings, many roots, page changes ----------------------------

test("fifteen sequences mixed onto one element each fire exactly once, and only their own ops", () => {
  const letters = "abcdefhjklmnopq".split("")
  const { root, hits } = counters(15)
  const { controller } = buildController(root)
  const ops = wire(...letters.map((letter, i) => seq(`g ${letter}`, i)))

  // Fifteen identical bare descriptors: Stimulus calls runOps fifteen times per key.
  letters.forEach((letter, i) => {
    for (const key of ["g", letter]) {
      const event = keydown(key, { params: { ops } })
      for (let n = 0; n < 15; n++) controller.runOps(event)
    }
    expect(hits.slice(0, i + 1).every((n) => n === 1)).toBe(true)
    expect(hits.slice(i + 1).every((n) => n === 0)).toBe(true)
  })
})

test("two bindings on one sequence both run (two records, and two on() triggers)", async () => {
  const { root, hits } = counters()
  const { controller, calls } = buildController(root)

  press(controller, wire(seq("g i", 0), seq("g i", 1)), ["g", "i"])
  expect(hits.slice(0, 2)).toEqual([1, 1])

  const params = { action: "go", params: "{}", window: true, shortcut: "g i" }
  for (const key of ["g", "i"]) {
    const event = keydown(key, { params })
    await controller.dispatch(event)
    await controller.dispatch(event)
  }
  await flush()
  expect(calls()).toBe(2)
})

test("two roots share one log: a stroke one root heard counts for the other", () => {
  const a = counters()
  const b = counters()
  const { controller: first } = buildController(a.root)
  const { controller: second } = buildController(b.root)

  const g = keydown("g", { params: { ops: seq("g i") } })
  first.runOps(g)
  second.runOps(g)
  const i = keydown("i", { params: { ops: seq("g i") } })
  first.runOps(i)
  second.runOps(i)
  expect(a.hits[0]).toBe(1)
  expect(b.hits[0]).toBe(1)
})

test("on(): the sequence dispatches on its last stroke; the prefix is a complete no-op", async () => {
  const { controller, root, calls } = buildController()
  const params = { action: "go", params: "{}", window: true, shortcut: "g i" }

  const g = keydown("g", { params })
  await controller.dispatch(g)
  expect(g.defaultPrevented).toBe(false)
  expect(root.events).toHaveLength(0)
  const i = keydown("i", { params })
  await controller.dispatch(i)
  await flush()
  expect(i.defaultPrevented).toBe(true)
  expect(calls()).toBe(1)
})

for (const [name, reset] of [
  ["a Turbo render", () => doc.dispatchEvent(new dom.Event("turbo:before-render", { bubbles: true }))],
  ["window blur", () => globalThis.window.dispatchEvent(new dom.Event("blur"))],
  [
    "focus moving into a field",
    () => {
      doc.body.innerHTML = "<input data-focus>"
      doc.querySelector("[data-focus]").dispatchEvent(new dom.FocusEvent("focusin", { bubbles: true }))
    },
  ],
]) {
  test(`${name} clears the log`, () => {
    const { root, hits } = counters()
    const { controller } = buildController(root)
    listeningWindow()

    controller.runOps(keydown("g", { params: { ops: seq("g i") } }))
    reset()
    controller.runOps(keydown("i", { params: { ops: seq("g i") } }))
    expect(hits[0]).toBe(0)

    press(controller, seq("g i"), ["g", "i"])
    expect(hits[0]).toBe(1)
  })
}

// A window that hears the log's listeners (the controller stub has none).
function listeningWindow() {
  const listeners = new Map()
  globalThis.window = {
    Turbo: { renderStreamMessage: () => {} },
    addEventListener: (type, fn) => listeners.set(type, fn),
    dispatchEvent: (event) => listeners.get(event.type)?.(event),
  }
  runtime.__resetShortcutSequencesForTest()
  return listeners
}

test("a key whose propagation another handler stopped still breaks the run (the capture listener logs it)", () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)
  const listeners = listeningWindow()

  controller.runOps(keydown("g", { params: { ops: seq("g i") } }))
  // x never reaches the bare window listener: only the capture-phase log hears it.
  listeners.get("keydown")(keydown("x"))
  controller.runOps(keydown("i", { params: { ops: seq("g i") } }))
  expect(hits[0]).toBe(0)

  press(controller, seq("g i"), ["g", "i"])
  expect(hits[0]).toBe(1)
})

test("a reset during the completing keydown (its ops focus a field) still lets the second binding run", () => {
  const a = counters()
  const b = counters()
  const { controller: first } = buildController(a.root)
  const { controller: second } = buildController(b.root)
  listeningWindow()

  const g = keydown("g", { params: { ops: seq("g i") } })
  first.runOps(g)
  second.runOps(g)
  const i = keydown("i", { params: { ops: seq("g i") } })
  first.runOps(i)
  doc.body.innerHTML = "<input data-focus>"
  doc.querySelector("[data-focus]").dispatchEvent(new dom.FocusEvent("focusin", { bubbles: true }))
  second.runOps(i)
  expect(a.hits[0]).toBe(1)
  expect(b.hits[0]).toBe(1)

  // …and the next keydown starts from an empty log.
  first.runOps(keydown("i", { params: { ops: seq("g i") } }))
  expect(a.hits[0]).toBe(1)
})

test("focus moving to something that is not a field keeps the run", () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)

  controller.runOps(keydown("g", { params: { ops: seq("g i") } }))
  doc.body.innerHTML = "<a href='#' data-focus>x</a>"
  doc.querySelector("[data-focus]").dispatchEvent(new dom.FocusEvent("focusin", { bubbles: true }))
  controller.runOps(keydown("i", { params: { ops: seq("g i") } }))
  expect(hits[0]).toBe(1)
})

test("an early replay (before connect) never drives a sequence", () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)

  const g = keydown("g", { params: { ops: seq("g i") } })
  g[EARLY] = true
  controller.runOps(g)
  controller.runOps(keydown("i", { params: { ops: seq("g i") } }))
  expect(hits[0]).toBe(0)

  controller.runOps(keydown("g", { params: { ops: seq("g i") } }))
  const i = keydown("i", { params: { ops: seq("g i") } })
  i[EARLY] = true
  controller.runOps(i)
  expect(hits[0]).toBe(0)
})

// --- delete/backspace key filters outside shortcut: -------------------------------
// The descriptor is a bare `keydown` (element-bound unless window:), so every
// key reaches runOps/dispatch; the record's `on` or the key param decides.

const onInput = (key, params, options = {}) => {
  doc.body.innerHTML = "<input data-focus>"
  const field = doc.querySelector("[data-focus]")
  return keydown(key, { target: field, currentTarget: field, params, ...options })
}

test("on_client keydown.backspace with prevent: false: Backspace runs the ops and keeps its default", () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)
  const record = { on: "keydown.backspace", prevent: false, ops: toggle(0) }

  const backspace = onInput("Backspace", { ops: record })
  controller.runOps(backspace)
  expect(hits[0]).toBe(1)
  expect(backspace.defaultPrevented).toBe(false)
})

test("on_client keydown.backspace: any other key is a complete no-op, with no warning", async () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)
  const warn = mock(() => {})
  const realWarn = console.warn
  console.warn = warn
  try {
    for (const key of ["a", "Delete", "Enter"]) {
      const event = onInput(key, { ops: { on: "keydown.backspace", ops: toggle(0) } })
      controller.runOps(event)
      expect(event.defaultPrevented).toBe(false)
    }
    const shifted = onInput("Backspace", { ops: { on: "keydown.backspace", ops: toggle(0) } }, { mods: { shiftKey: true } })
    controller.runOps(shifted)
    expect(shifted.defaultPrevented).toBe(false)
    const several = wire({ on: "keydown.backspace", ops: toggle(0) }, { on: "keydown.delete", ops: toggle(1) })
    controller.runOps(onInput("x", { ops: several }))
    await flush()
    await flush()
  } finally {
    console.warn = realWarn
  }
  expect(hits.slice(0, 2)).toEqual([0, 0])
  expect(warn.mock.calls).toEqual([])
})

test("on_client keydown.backspace without prevent: false prevents Backspace only", () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)
  const record = { on: "keydown.backspace", ops: toggle(0) }

  const other = onInput("a", { ops: record })
  controller.runOps(other)
  expect(other.defaultPrevented).toBe(false)
  const backspace = onInput("Backspace", { ops: record })
  controller.runOps(backspace)
  expect(backspace.defaultPrevented).toBe(true)
  expect(hits[0]).toBe(1)
})

test("on_client: keydown.backspace and keydown.delete on one element each run for their own key", () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)
  const ops = wire({ on: "keydown.backspace", ops: toggle(0) }, { on: "keydown.shift+delete", ops: toggle(1) })

  controller.runOps(onInput("Backspace", { ops }))
  expect(hits.slice(0, 2)).toEqual([1, 0])
  controller.runOps(onInput("Delete", { ops }))
  expect(hits.slice(0, 2)).toEqual([1, 0])
  controller.runOps(onInput("Delete", { ops }, { mods: { shiftKey: true } }))
  expect(hits.slice(0, 2)).toEqual([1, 1])
})

test("on_client keydown.backspace with window: matches the key on the window binding", () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)
  const record = { on: "keydown.backspace", window: true, ops: toggle(0) }

  controller.runOps(keydown("a", { params: { ops: record } }))
  expect(hits[0]).toBe(0)
  controller.runOps(keydown("Backspace", { params: { ops: record } }))
  expect(hits[0]).toBe(1)
})

test("on(event: keydown.backspace): Backspace dispatches and is prevented; another key does nothing", async () => {
  const { controller, root, calls } = buildController()
  const params = { action: "pop", params: "{}", key: "backspace" }

  const other = onInput("a", params)
  await controller.dispatch(other)
  expect(other.defaultPrevented).toBe(false)
  expect(root.events).toHaveLength(0)

  const backspace = onInput("Backspace", params)
  await controller.dispatch(backspace)
  await flush()
  expect(backspace.defaultPrevented).toBe(true)
  expect(calls()).toBe(1)
})

test("on(event: keydown.alt+delete, prevent: false): the chord dispatches and keeps its default", async () => {
  const { controller, calls } = buildController()
  const params = { action: "pop", params: "{}", key: "alt+delete", prevent: false }

  await controller.dispatch(onInput("Delete", params))
  const chord = onInput("Delete", params, { mods: { altKey: true } })
  await controller.dispatch(chord)
  await flush()
  expect(chord.defaultPrevented).toBe(false)
  expect(calls()).toBe(1)
})

test("a Stimulus-filtered record beside a delete/backspace record runs for its own key only", () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)
  // keydown.enter has its own filtered descriptor; keydown.backspace a bare one
  // that hears every key, so Enter's record must be key-checked here too.
  const ops = wire({ on: "keydown.enter", ops: toggle(0) }, { on: "keydown.backspace", prevent: false, ops: toggle(1) })

  const typed = onInput("a", { ops })
  controller.runOps(typed)
  expect(hits.slice(0, 2)).toEqual([0, 0])
  expect(typed.defaultPrevented).toBe(false)

  controller.runOps(onInput("Enter", { ops }))
  controller.runOps(onInput("Backspace", { ops }))
  expect(hits.slice(0, 2)).toEqual([1, 1])
})

test("window-bound: keydown.esc beside keydown.backspace does not run Escape's ops on any key", () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)
  const ops = wire({ on: "keydown.esc", window: true, ops: toggle(0) }, { on: "keydown.backspace", window: true, ops: toggle(1) })

  const typed = keydown("a", { params: { ops } })
  controller.runOps(typed)
  expect(hits.slice(0, 2)).toEqual([0, 0])
  expect(typed.defaultPrevented).toBe(false)
  controller.runOps(keydown("Escape", { params: { ops } }))
  expect(hits.slice(0, 2)).toEqual([1, 0])
})

test("a custom event with a dot in its name (not a key event) runs its record", () => {
  const { root, hits } = counters()
  const { controller } = buildController(root)
  const event = { type: "panel.opened", target: root, currentTarget: root, params: { ops: { on: "panel.opened", ops: toggle(0) } }, preventDefault() {} }

  controller.runOps(event)
  expect(hits[0]).toBe(1)
})
