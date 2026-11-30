# frozen_string_literal: true

module Phlex
  module Reactive
    # A click that waits for the page's pending debounced saves (issue #475).
    #
    #   form(action: advance_list_path(list), method: "post", **reactive_await_settled) do
    #     button(type: "submit") { "Continue" }
    #   end
    #   a(href: next_step_path, **reactive_await_settled) { "Next" }
    #
    # A submit of the marked form (or one made by a marked submit button), or
    # a plain click on a marked link, made while a debounced dispatch is
    # waiting or a reactive request is in flight, is held: the client sends
    # every pending debounce on the page at once, waits until the page has
    # settled, and then replays the submit (requestSubmit with the original
    # submitter, through Turbo) or the click, following a re-rendered element
    # only to its one exact stand-in. Nothing is replayed after a failed
    # request, a page change, a newer held click, or a stuck wait. With
    # nothing pending the click goes out as usual.
    #
    # Every reactive component has it; include this module in any other Phlex
    # view (a page, a layout) that renders such a form or link. A reactive
    # trigger waits the same way with on(:advance, await_settled: true).
    module AwaitSettled
      def reactive_await_settled(**attrs)
        marker = { data: { reactive_await_settled: "true" } }
        attrs.empty? ? marker : mix(marker, attrs)
      end
    end
  end
end
