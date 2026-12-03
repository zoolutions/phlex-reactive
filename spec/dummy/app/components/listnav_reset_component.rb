# frozen_string_literal: true

# Issue #501: a reactive_listnav(highlight: :first) that catches up after a
# show pass, and a list in a <dialog> that re-opens on its first option with
# js.listnav_reset. Client-only: no action, no token.
#
# The kind picker is the issue's own: "Only B" outside a reactive_show, the
# fruit group under one that shows while `kind` is empty. The dialog's list
# scrolls (a fixed height, overflow: auto) under a group heading.
class ListnavResetComponent < ApplicationComponent
  include Phlex::Reactive::ClientBindings

  FRUIT = %w[Apple Apricot Banana Blueberry Cherry Date Elderberry Fig Grape Kiwi Lemon Mango].freeze

  def view_template
    div(**mix(reactive_root(id: "listnav-reset", data: { testid: "listnav-reset" }), reactive_filter(:q, option: "[data-fruit]"))) do
      kind_picker
      button(**mix(on_client(:click, reopen), data: { testid: "open" })) { "Choose fruit…" }
      fruit_dialog
    end
  end

  private

  def kind_picker
    input(name: "kind", type: "hidden", value: "")
    input(name: "kind_q", type: "search", role: "combobox", autocomplete: "off",
      **mix(reactive_listnav("[data-kind-option]", highlight: :first), data: { testid: "kind-query" }))
    div(role: "option", **mix(on_client(:click, js.set_value("[name=kind]", "b")), data: { kind_option: "", testid: "only-b" })) { "Only B" }
    div(**reactive_show(if: { kind: "" })) do
      div(role: "option", data: { kind_option: "", testid: "alpha" }) { "Alpha" }
      div(role: "option", data: { kind_option: "", testid: "beta" }) { "Beta" }
    end
    button(**mix(on_client(:click, js.set_value("[name=kind]", "")), data: { testid: "back" })) { "Back" }
  end

  def reopen
    js.show_modal("#fruit-dialog").set_value("[name=q]", "").listnav_reset("[name=q]")
  end

  def fruit_dialog
    dialog(id: "fruit-dialog", data: { testid: "fruit-dialog" }) do
      input(name: "q", type: "search", role: "combobox", autocomplete: "off",
        **mix(reactive_listnav("[data-fruit]", highlight: :first), data: { testid: "fruit-query" }))
      div(id: "fruit-list", style: "height: 120px; overflow-y: auto", data: { testid: "fruit-list" }) do
        p(data: { testid: "fruit-heading" }) { "Fruit" }
        FRUIT.each { |name| div(role: "option", data: { fruit: "", testid: "fruit-#{name.downcase}" }, style: "height: 30px") { name } }
      end
      button(**mix(on_client(:click, js.listnav_reset("[name=q]")), data: { testid: "start-over" })) { "Start over" }
      button(**mix(on_client(:click, js.close_dialog("#fruit-dialog")), data: { testid: "close" })) { "Close" }
    end
  end
end
