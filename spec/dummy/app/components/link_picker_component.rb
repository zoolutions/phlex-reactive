# frozen_string_literal: true

# Issue #492: a searchable list of LINKS with reactive_listnav(highlight: :first).
# The first visible option is highlighted from connect and after every filter
# pass, so "type, Enter" follows the top match; the arrows move the highlight
# and Enter follows the chosen one. Client-only: no action, no token — each
# option is a plain link Turbo follows.
class LinkPickerComponent < ApplicationComponent
  include Phlex::Reactive::ClientBindings

  ITEMS = %w[Apple Apricot Banana Cherry].freeze

  def view_template
    div(**mix(reactive_root(id: "link-picker", data: { testid: "link-picker" }), reactive_filter(:q))) do
      input(name: "q", type: "search", role: "combobox", autocomplete: "off", aria_controls: "link-picker-list",
        aria_expanded: "true",
        **mix(reactive_listnav(highlight: :first), data: { testid: "link-query" }))
      ul(id: "link-picker-list", role: "listbox") do
        ITEMS.each do |item|
          li(role: "presentation") do
            a(href: "/link_picker/visit/#{item.downcase}", role: "option", data: { testid: "link-#{item.downcase}" }) { item }
          end
        end
      end
    end
  end
end
