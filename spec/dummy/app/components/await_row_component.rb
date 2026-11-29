# frozen_string_literal: true

# Issue #475: a debounced autosave field whose save is slow, beside a plain
# "Continue" form, link and reactive trigger that must wait for it. Typing
# "boom" makes the save fail (a 403), so a held click is not replayed.
# same_root: renders a held form and an await_settled trigger INSIDE this
# root, which the save's default reply (a plain replace) re-renders.
class AwaitRowComponent < ApplicationComponent
  include Phlex::Reactive::Streamable
  include Phlex::Reactive::Component

  # Long enough that an unheld submit reaches the server first.
  SAVE_DELAY = 0.5

  reactive_record :todo
  reactive_state :same_root
  # transaction: false (#482): the sleep holds no transaction, so on the test
  # suite's one shared connection the step POST is not queued behind it.
  action :save, params: { title: :string }, transaction: false
  action :advance

  def initialize(todo:, same_root: false)
    @todo = todo
    @same_root = same_root
  end

  def id = "await-row"

  def save(title:)
    sleep SAVE_DELAY
    raise FailureSurfaceComponent::Denied, "refused" if title == "boom"

    @todo.update!(title:)
  end

  def advance = @seen = @todo.reload.title

  def view_template
    div(id:, **reactive_attrs) do
      input(**mix(on(:save, event: "input", debounce: 800),
        name: "title", value: @todo.title, autocomplete: "off", data: { testid: "title" }))
      same_root_continue if @same_root
    end
  end

  private

  def same_root_continue
    button(**mix(on(:advance, await_settled: true), data: { testid: "row-advance" })) { "Continue (same root)" }
    span(data: { testid: "row-seen" }) { @seen.to_s }
    form(action: "/await_settled/advance", method: "post", **reactive_await_settled) do
      input(type: "hidden", name: "todo_id", value: @todo.id)
      button(type: "submit", name: "step", value: "in-root", data: { testid: "row-continue" }) { "Continue (in root)" }
    end
  end
end
