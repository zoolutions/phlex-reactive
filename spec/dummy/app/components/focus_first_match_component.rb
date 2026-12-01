# frozen_string_literal: true

# Issue #488: js.focus and js.focus_first act on the FIRST match of a selector
# that matches several elements. ArrowDown on #ffm-trigger focuses the first of
# three menu items; ArrowDown on #ffm-open focuses the first focusable item of
# the first of two menus. Escape blurs a focused element inside either menu
# (blur keeps acting on every match). ArrowDown on #ffm-to-form focuses the
# form's submit button, past the hidden input before it. Declares no actions
# (client-op only).
class FocusFirstMatchComponent < ApplicationComponent
  include Phlex::Reactive::Component

  def id = "focus-first-match"

  def view_template
    div(**mix(reactive_root, on_client("keydown.esc", js.blur("[role=menu]")))) do
      button(**mix(on_client("keydown.down", js.focus("#ffm-items [role=menuitem]")),
        type: "button", id: "ffm-trigger", data: { testid: "trigger" })) { "Items" }
      button(**mix(on_client("keydown.down", js.focus_first("[role=menu]")),
        type: "button", id: "ffm-open", data: { testid: "open" })) { "Menus" }
      button(**mix(on_client("keydown.down", js.focus_first("#ffm-form")),
        type: "button", id: "ffm-to-form", data: { testid: "to-form" })) { "Form" }
      menu("ffm-items", %w[First Second Third])
      menu("ffm-more", %w[Fourth Fifth])
      form(id: "ffm-form", action: "#", method: "get") do
        input(type: "hidden", name: "token", value: "t")
        button(type: "submit", id: "ffm-submit") { "Send" }
      end
    end
  end

  private

  def menu(id, labels)
    ul(id:, role: "menu") do
      labels.each do |label|
        li(role: "none") do
          a(href: "#", role: "menuitem", id: "ffm-#{label.downcase}", data: { testid: label.downcase }) { label }
        end
      end
    end
  end
end
