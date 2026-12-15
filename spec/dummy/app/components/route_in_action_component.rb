# frozen_string_literal: true

# Fixture: an action that builds paths with the component's own route
# helpers (phlex-rails' Helpers::Routes), before any render, through
# Phlex::Reactive::RoutesBeforeRender. `Routes` is included AFTER
# Phlex::Reactive::Component on purpose: the helpers must work whatever the
# include order.
class RouteInActionComponent < ApplicationComponent
  include Phlex::Reactive::Component
  include Phlex::Rails::Helpers::Routes
  include Phlex::Rails::Helpers::URLFor
  include Phlex::Reactive::RoutesBeforeRender

  reactive_state :target

  action :go
  action :remember

  def initialize(target: nil)
    @target = target
  end

  def id = "route-in-action"

  # A path built in the action and handed to the reply.
  def go
    reply.redirect(counter_path)
  end

  # An absolute URL built in the action, kept in state and rendered back.
  def remember
    @target = counter_url
  end

  def view_template
    div(id:, **reactive_attrs) do
      span(data: { testid: "target" }) { @target.to_s }
    end
  end
end
