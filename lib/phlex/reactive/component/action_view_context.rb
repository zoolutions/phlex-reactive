# frozen_string_literal: true

module Phlex
  module Reactive
    module Component
      # The Rails view context while an action runs. phlex-rails hands out the
      # view context only during a render, so a component's route helpers
      # (Helpers::Routes reads url_options through it) raised
      # HelpersCalledBeforeRenderError inside an action: a path built for
      # reply.redirect, or for a component the reply renders, had to come from
      # Rails.application.routes.url_helpers instead.
      #
      # While the action endpoint handles a request it threads the actor's
      # url_options (Phlex::Reactive.with_url_options). In that window, and
      # only before a render, the component answers with the off-request view
      # context, the one the reply itself renders through, which merges those
      # options. So `bulk_path` and `invoice_url(@invoice)` work in an action
      # and carry the requesting host. Outside a render and outside an action
      # (a job, the console, a plain broadcast) phlex-rails still raises.
      #
      # Defined here, not as a url_options override, so it wins over
      # phlex-rails' SGML in every component, whatever order the component
      # includes Helpers::Routes in.
      module ActionViewContext
        def view_context
          return super if rendering? || Phlex::Reactive.current_url_options.nil?

          Phlex::Reactive.off_request_view_context
        end
      end
    end
  end
end
