// Micro-bench: the listnav keypress and the filter keystroke (issue #492) —
// what a searchable list pays per Arrow key and per typed character. 200
// options in four groups, a reactive_filter on the root and a listnav input:
//
//   arrow key       listnavNext, the highlight moving one option
//   filter pass     one keystroke's reactive_filter pass (an input event),
//                   which now also re-syncs the listnav
//
// happy-dom numbers are ENGINE-RELATIVE (see the docs performance page): a valid
// same-machine before/after delta, NOT an absolute browser cost.

import { bench, group } from "mitata"
import { makeDom, buildController } from "./support/harness.js"

const { document } = await makeDom()
globalThis.document = document
globalThis.window = document.defaultView

const OPTIONS = 200
const groups = []
for (let g = 0; g < 4; g++) {
  const options = []
  for (let i = 0; i < OPTIONS / 4; i++) options.push(`<li role="option">Option ${g}-${i}</li>`)
  groups.push(`<ul data-group="">${options.join("")}</ul>`)
}
document.body.innerHTML = `<div id="listnav-bench" data-controller="reactive"
  data-reactive-filter-input='[name="q"]' data-reactive-filter-option="[role=option]">
  <input name="q" value="" data-reactive-listnav-option-param="[role=option]">
  ${groups.join("")}</div>`
const root = document.getElementById("listnav-bench")
const input = root.querySelector("input")
const controller = buildController(root)
controller.connect()
await new Promise((resolve) => setTimeout(resolve, 0))

const key = { currentTarget: input, target: input, preventDefault() {} }
const queries = ["o", "op", "opt", "option 1", "option 1-", ""]
let q = 0

group(`listnav (${OPTIONS} options, reactive_filter on the root)`, () => {
  bench("arrow key (listnavNext)", () => controller.listnavNext(key))
  bench("filter pass (one keystroke)", () => {
    input.value = queries[q++ % queries.length]
    input.dispatchEvent(new window.Event("input", { bubbles: true }))
  })
})
