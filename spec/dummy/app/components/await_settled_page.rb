# frozen_string_literal: true

# Issue #475: the page around the row — a plain view, outside any reactive
# root, as an app's step page is. The held form and link carry
# reactive_await_settled; the "unheld" form is the race the hold closes.
class AwaitSettledPage < ApplicationComponent
  include Phlex::Reactive::AwaitSettled

  # inside: renders the row inside the held form, where Enter in the
  # debounced field submits it (no blur).
  def initialize(todo:, inside: false, same_root: false, morph: false)
    @todo = todo
    @inside = inside
    @same_root = same_root
    @morph = morph
  end

  # Wrapped in an id'd box, as an app's <main id> is: a held form is found
  # again under it, so a visit to the same page must not replay into it.
  def view_template
    div(id: "await-page") { page_content }
  end

  private

  def page_content
    render AwaitRowComponent.new(todo: @todo, same_root: @same_root || @morph, morph: @morph) unless @inside
    render AwaitStepComponent.new(todo: @todo)

    form(action: "/await_settled/advance", method: "post", **reactive_await_settled(data: { testid: "held-form" })) do
      render AwaitRowComponent.new(todo: @todo) if @inside
      input(type: "hidden", name: "todo_id", value: @todo.id)
      button(type: "submit", name: "step", value: "two", data: { testid: "continue" }) { "Continue" }
      # The submitter's formaction/formmethod must survive the replay.
      # A GET to a GET-only route: dropping either override would 404.
      button(type: "submit", formaction: "/await_settled/advance_get", formmethod: "get",
        data: { testid: "continue-formaction" }) { "Continue (formaction)" }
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
