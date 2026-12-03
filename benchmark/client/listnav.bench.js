// Micro-bench: the listnav keypress and the filter keystroke (issue #492) —
// what a searchable list pays per Arrow key and per typed character. 200
// options in four groups, a reactive_filter on the root and a listnav input,
// once plain and once with highlight: :first:
//
//   arrow key       listnavNext, the highlight moving one option
//   filter pass     one keystroke's reactive_filter pass (an input event); under
//                   highlight: :first the listnav then re-syncs (a microtask)
//
// happy-dom numbers are ENGINE-RELATIVE (see the docs performance page): a valid
// same-machine before/after delta, NOT an absolute browser cost.

import { bench, group } from "mitata"
import { makeDom, buildController } from "./support/harness.js"

const { document } = await makeDom()
globalThis.document = document
globalThis.window = document.defaultView

const OPTIONS = 200
const tick = () => new Promise((resolve) => setTimeout(resolve, 0))

async function mount(id, highlight) {
  const groups = []
  for (let g = 0; g < 4; g++) {
    const options = []
    for (let i = 0; i < OPTIONS / 4; i++) options.push(`<li role="option">Option ${g}-${i}</li>`)
    groups.push(`<ul data-group="">${options.join("")}</ul>`)
  }
  const wrapper = document.createElement("div")
  wrapper.innerHTML = `<div id="${id}" data-controller="reactive"
    data-reactive-filter-input='[name="q"]' data-reactive-filter-option="[role=option]">
    <input name="q" value="" data-reactive-listnav-option-param="[role=option]"
      ${highlight ? 'data-reactive-listnav-highlight-param="first"' : ""}>
    ${groups.join("")}</div>`
  const root = wrapper.firstElementChild
  document.body.appendChild(root)
  const controller = buildController(root)
  controller.connect()
  await tick()
  const input = root.querySelector("input")
  return { controller, input, key: { currentTarget: input, target: input, preventDefault() {} } }
}

const queries = ["o", "op", "opt", "option 1", "option 1-", ""]

for (const [label, highlight] of [["plain", false], ["highlight: :first", true]]) {
  const { controller, input, key } = await mount(`listnav-${highlight}`, highlight)
  let q = 0
  group(`listnav ${label} (${OPTIONS} options, reactive_filter on the root)`, () => {
    bench("arrow key (listnavNext)", () => controller.listnavNext(key))
    bench("filter pass (one keystroke)", async () => {
      input.value = queries[q++ % queries.length]
      input.dispatchEvent(new window.Event("input", { bubbles: true }))
      await Promise.resolve()
    })
  })
}

// The show pass (issue #501): one change to the field a reactive_show reads,
// hiding or showing a group of options. Under highlight: :first the listnav
// then re-syncs (a microtask); a show root with no listnav pays the probe.
async function mountShow(id, highlight) {
  const options = []
  for (let i = 0; i < OPTIONS / 2; i++) options.push(`<li role="option">Option ${i}</li>`)
  const wrapper = document.createElement("div")
  wrapper.innerHTML = `<div id="${id}" data-controller="reactive">
    <input name="kind" value="">
    <input name="q" value="" data-reactive-listnav-option-param="[role=option]"
      ${highlight ? 'data-reactive-listnav-highlight-param="first"' : ""}>
    <ul>${options.join("")}</ul>
    <ul data-reactive-show='{"any":[[{"field":"kind","equals":""}]]}'>${options.join("")}</ul></div>`
  const root = wrapper.firstElementChild
  document.body.appendChild(root)
  const controller = buildController(root)
  controller.connect()
  await tick()
  return root.querySelector("input[name=kind]")
}

for (const [label, highlight] of [["plain", false], ["highlight: :first", true]]) {
  const kind = await mountShow(`show-${highlight}`, highlight)
  let k = 0
  group(`show pass, listnav ${label} (${OPTIONS} options, half under a reactive_show)`, () => {
    bench("show pass (one change)", async () => {
      kind.value = k++ % 2 ? "" : "b"
      kind.dispatchEvent(new window.Event("input", { bubbles: true }))
      await Promise.resolve()
    })
  })
}
