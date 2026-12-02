# frozen_string_literal: true

# Issue #491: a page that follows its "next" link on the key sequence g n,
# through Turbo Drive, so the next page (the same component one page on) must
# hear the sequence again without a doubled stroke. Beside it, a chips input
# with element-bound delete/backspace bindings: Backspace hides a chip and
# keeps its native default (prevent: false), Delete hides another and is
# prevented, Enter (a key Stimulus filters itself) hides a third, and
# on(event: "keydown.backspace") on a second input counts pops.
class ShortcutSequenceComponent < ApplicationComponent
  include Phlex::Reactive::Streamable
  include Phlex::Reactive::Component

  reactive_state :page, :pops

  action :pop

  def initialize(page: 1, pops: 0)
    @page = page
    @pops = pops
  end

  def id = "shortcut-sequence"

  def pop = @pops += 1

  def view_template
    div(**mix(reactive_root, on_client(:keydown, js.click("#next"), shortcut: "g n"))) do
      h1(data: { testid: "page" }) { "Page #{@page}" }
      a(id: "next", href: "/shortcut_sequences/#{@page + 1}", data: { testid: "next" }) { "Next" }
      input(**mix(on_client("keydown.backspace", js.hide("#chip-a"), prevent: false),
        on_client("keydown.delete", js.hide("#chip-b")),
        on_client("keydown.enter", js.hide("#chip-c")),
        name: "chips", value: "abc", data: { testid: "chips" }))
      span(id: "chip-a", data: { testid: "chip-a" }) { "a" }
      span(id: "chip-b", data: { testid: "chip-b" }) { "b" }
      span(id: "chip-c", data: { testid: "chip-c" }) { "c" }
      input(**mix(on(:pop, event: "keydown.backspace"), name: "stack", data: { testid: "stack" }))
      span(data: { testid: "pops" }) { @pops.to_s }
    end
  end
end
