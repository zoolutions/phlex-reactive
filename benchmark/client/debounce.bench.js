// Micro-bench: a debounced keystroke — on(:save, event: "input", debounce:)
// re-arms its timer on every input event. Issue #475 counts each armed timer
// page-wide (a Set add/delete, and <html data-reactive-debouncing> on the
// 0 <-> 1 edges only), so this pins the per-keystroke cost: 1,000 keystrokes
// on one field (each one replaces the timer), then the disconnect that clears
// it. No request goes out: the timer never fires inside an iteration.
//
// happy-dom numbers are ENGINE-RELATIVE (see the docs performance page): a valid
// same-machine before/after delta, NOT an absolute browser cost.

import { bench, group } from "mitata"
import { makeDom, buildController } from "./support/harness.js"

const KEYSTROKES = 1000
const { document } = await makeDom()
globalThis.document = document
globalThis.window = document.defaultView
globalThis.navigator = { onLine: true }

const root = document.createElement("div")
root.id = "debounce-bench"
root.setAttribute("data-controller", "reactive")
root.setAttribute("data-reactive-token-value", "TOKEN")
const field = document.createElement("input")
field.setAttribute("name", "title")
root.appendChild(field)
document.body.appendChild(root)
const controller = buildController(root, "TOKEN")
controller.connect()

const keystroke = { target: field, currentTarget: field, params: { action: "save", params: "{}", debounce: 60000 }, preventDefault() {} }

group(`debounced input, ${KEYSTROKES} keystrokes`, () => {
  bench("1,000 keystrokes + disconnect", () => {
    for (let i = 0; i < KEYSTROKES; i++) controller.dispatch(keystroke)
    controller.disconnect()
  })
})
