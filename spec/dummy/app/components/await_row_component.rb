# frozen_string_literal: true

# Issue #475: a debounced autosave field whose save is slow, beside a plain
# "Continue" form, link and reactive trigger that must wait for it. Typing
# "boom" makes the save fail (a 403), so a held click is not replayed.
class AwaitRowComponent < ApplicationComponent
  include Phlex::Reactive::Streamable
  include Phlex::Reactive::Component

  # Long enough that an unheld submit reaches the server first.
  SAVE_DELAY = 0.5

  reactive_record :todo
  # transaction: false (#482): the sleep holds no transaction, so on the test
  # suite's one shared connection the step POST is not queued behind it.
  action :save, params: { title: :string }, transaction: false

  def initialize(todo:) = @todo = todo

  def id = "await-row"

  def save(title:)
    sleep SAVE_DELAY
    raise FailureSurfaceComponent::Denied, "refused" if title == "boom"

    @todo.update!(title:)
  end

  def view_template
    div(id:, **reactive_attrs) do
      input(**mix(on(:save, event: "input", debounce: 800),
        name: "title", value: @todo.title, autocomplete: "off", data: { testid: "title" }))
    end
  end
end
