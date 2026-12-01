// js.focus / js.focus_first act on the FIRST match of their selector (issue
// #488), and focus_first never picks a hidden input. happy-dom, so selectors
// (the focusable set, :not()) and focus are real.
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
  for (const key of ["document", "window", "Event", "CustomEvent", "MutationObserver"]) SAVED[key] = globalThis[key]
  globalThis.document = window.document
  globalThis.window = window
  globalThis.Event = window.Event
  globalThis.CustomEvent = window.CustomEvent
  globalThis.MutationObserver = window.MutationObserver
  document.body.innerHTML = ""
})

afterEach(() => {
  for (const [key, value] of Object.entries(SAVED)) globalThis[key] = value
})

function mount(html) {
  document.body.innerHTML = `<div id="root" data-controller="reactive">${html}</div>`
  const controller = new ReactiveController()
  controller.element = document.getElementById("root")
  controller.connect()
  return controller
}

const runOps = (controller, ops) => controller.runOps({ preventDefault() {}, params: { ops: JSON.stringify(ops) } })
const activeId = () => document.activeElement?.id

test("focus_first skips a hidden input and focuses the form's first real control", () => {
  const controller = mount(`
    <form id="form">
      <input type="hidden" name="token" value="t">
      <input type="hidden" name="step" value="2" tabindex="0">
      <button type="submit" id="send">Send</button>
    </form>`)

  runOps(controller, [["focus_first", { to: "#form" }]])

  expect(activeId()).toBe("send")
})

test("focus_first skips a disabled control that carries a tabindex", () => {
  const controller = mount(`
    <div id="toolbar">
      <button type="button" id="off" disabled tabindex="0">Off</button>
      <button type="button" id="on">On</button>
    </div>`)

  runOps(controller, [["focus_first", { to: "#toolbar" }]])

  expect(activeId()).toBe("on")
})

test("focus_first with an empty first match focuses nothing, not a later match's descendant", () => {
  const controller = mount(`
    <button type="button" id="trigger">Open</button>
    <div class="panel" id="empty">Nothing to focus</div>
    <div class="panel"><button type="button" id="later">Later</button></div>`)
  document.getElementById("trigger").focus()

  runOps(controller, [["focus_first", { to: ".panel" }]])

  expect(activeId()).toBe("trigger")
})

test("focus with several matches focuses the first", () => {
  const controller = mount(`
    <a href="/a" id="first" role="menuitem">First</a>
    <a href="/b" id="second" role="menuitem">Second</a>
    <a href="/c" id="third" role="menuitem">Third</a>`)

  runOps(controller, [["focus", { to: "[role=menuitem]" }]])

  expect(activeId()).toBe("first")
})
