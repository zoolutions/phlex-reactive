# frozen_string_literal: true

# Issue #494: one button carries a signed action AND a client op, combined with
# reactive_mix, inside a native GET form. Both bindings keep the click's default
# (prevent: false), so only the button's type keeps the form from submitting:
# Phlex's mix rendered type="button button", which the browser treats as a
# submit button. `merge: "mix"` renders the same button through plain mix.
class MixedClickComponent < ApplicationComponent
  include Phlex::Reactive::Component

  reactive_state :count, :merge
  action :bump

  def initialize(count: 0, merge: "reactive_mix")
    @count = count
    @merge = merge
  end

  def id = "mixed-click"

  def bump = @count += 1

  def view_template
    div(id:, **reactive_attrs) do
      form(action: "/mixed_click", method: "get") do
        input(type: "hidden", name: "submitted", value: "yes")
        button(**bindings) { "Bump" }
      end
      span(data: { testid: "count" }) { @count.to_s }
    end
  end

  private

  def bindings
    hashes = [on(:bump, prevent: false), on_client(:click, js.dispatch("mixed:clicked"), prevent: false),
              { data: { testid: "bump" } }]
    @merge == "mix" ? mix(*hashes) : reactive_mix(*hashes)
  end
end
