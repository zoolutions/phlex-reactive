# frozen_string_literal: true

module Phlex
  module Reactive
    module Component
      # Route helpers inside an action. phlex-rails' Helpers::Routes reads
      # url_options and default_url_options through the Rails view context,
      # which phlex-rails hands out only during a render. An action runs before
      # any render, so `reply.redirect(article_url(@article))`, or a path passed
      # to a component the reply renders, raised HelpersCalledBeforeRenderError.
      #
      # During a reactive request (Phlex::Reactive.actor_request?), and only
      # before a render, the component's view context is a RouteContext: it
      # answers those two options and url_for from the off-request view context
      # the reply renders through, which merges the acting request's protocol, host and
      # port. Every other view helper still raises, because the off-request
      # context has no session, cookies or current user and would answer them
      # wrongly. Outside a render and outside a reactive request (a job, the
      # console, a plain broadcast) phlex-rails raises as before.
      #
      # Defined as a view_context override, not a url_options one, so it wins
      # over phlex-rails' SGML in every component, whatever order the component
      # includes Helpers::Routes in.
      module ActionViewContext
        def view_context
          return super if rendering? || !Phlex::Reactive.actor_request?

          RouteContext.new(Phlex::Reactive.off_request_view_context)
        end

        # The part of a view context a route helper reads, and nothing else:
        # the two options the *_path / *_url helpers read, and url_for (phlex-rails'
        # Helpers::URLFor sends it here whole).
        class RouteContext
          def initialize(view_context)
            @view_context = view_context
          end

          def url_options = @view_context.url_options
          def default_url_options = @view_context.default_url_options
          def url_for(...) = @view_context.url_for(...)

          def method_missing(name, *)
            raise ::Phlex::Rails::HelpersCalledBeforeRenderError,
              "`#{name}` is a view helper, and an action runs before any render. " \
              "Inside an action only route helpers (*_path, *_url, url_for) work; call " \
              "other view helpers from view_template."
          end

          def respond_to_missing?(*) = false
        end
      end
    end
  end
end
