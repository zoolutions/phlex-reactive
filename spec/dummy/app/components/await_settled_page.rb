# frozen_string_literal: true

# Issue #475: the page around the row — a plain view, outside any reactive
# root, as an app's step page is. The held form and link carry
# reactive_await_settled; the "unheld" form is the race the hold closes.
class AwaitSettledPage < ApplicationComponent
  include Phlex::Reactive::AwaitSettled

  # inside: renders the row inside the held form, where Enter in the
  # debounced field submits it (no blur).
  def initialize(todo:, inside: false)
    @todo = todo
    @inside = inside
  end

  def view_template
    render AwaitRowComponent.new(todo: @todo) unless @inside
    render AwaitStepComponent.new(todo: @todo)

    form(action: "/await_settled/advance", method: "post", **reactive_await_settled(data: { testid: "held-form" })) do
      render AwaitRowComponent.new(todo: @todo) if @inside
      input(type: "hidden", name: "todo_id", value: @todo.id)
      button(type: "submit", name: "step", value: "two", data: { testid: "continue" }) { "Continue" }
      # The spec makes this one not take focus on click (Safari): no blur flush.
      button(type: "submit", name: "step", value: "unfocused", data: { testid: "continue-unfocused" }) do
        "Continue (no focus)"
      end
    end

    form(action: "/await_settled/advance", method: "post", data: { testid: "unheld-form" }) do
      input(type: "hidden", name: "todo_id", value: @todo.id)
      button(type: "submit", name: "step", value: "unheld", data: { testid: "continue-unheld" }) { "Continue (unheld)" }
    end

    a(href: "/await_settled/done?todo_id=#{@todo.id}&via=link", **reactive_await_settled(data: { testid: "next" })) { "Next" }
  end
end
