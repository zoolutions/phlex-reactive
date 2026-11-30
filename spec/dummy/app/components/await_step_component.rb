# frozen_string_literal: true

# Issue #475: a reactive "Continue" on another root. on(:advance,
# await_settled: true) enqueues only once the row's pending save has landed,
# so the action reads the saved title.
class AwaitStepComponent < ApplicationComponent
  include Phlex::Reactive::Streamable
  include Phlex::Reactive::Component

  reactive_record :todo
  action :advance

  def initialize(todo:) = @todo = todo

  def id = "await-step"

  def advance = @seen = @todo.reload.title

  def view_template
    div(id:, **reactive_attrs) do
      button(**mix(on(:advance, await_settled: true), data: { testid: "advance" })) { "Continue (reactive)" }
      span(data: { testid: "step-seen" }) { @seen.to_s }
    end
  end
end
