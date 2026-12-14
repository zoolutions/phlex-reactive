# frozen_string_literal: true

require "rails_helper"

# A component's route helpers (phlex-rails' Helpers::Routes) read url_options
# from the Rails view context, which phlex-rails only hands out while the
# component renders. An action runs before any render, so a path built there
# raised Phlex::Rails::HelpersCalledBeforeRenderError and the app reached for
# Rails.application.routes.url_helpers instead. During an action the component
# now uses the off-request view context, bound to the acting request.
RSpec.describe "Route helpers inside an action", type: :request do
  it "builds a path in the action" do
    post_action(RouteInActionComponent, act: "go")

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('action="reactive:visit"')
    expect(response.body).to include('data-url="/counter"')
  end

  it "builds an absolute URL with the acting request's host" do
    host! "yoga.test"
    post_action(RouteInActionComponent, payload: { "s" => { "target" => nil } }, act: "remember")

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("http://yoga.test/counter")
  end

  it "reports whether an action is being handled" do
    expect(Phlex::Reactive.in_action?).to be(false)
    Phlex::Reactive.with_url_options({ host: "yoga.test" }) do
      expect(Phlex::Reactive.in_action?).to be(true)
    end
    expect(Phlex::Reactive.in_action?).to be(false)
  end

  it "still refuses view helpers outside both a render and an action" do
    expect { RouteInActionComponent.new.counter_path }
      .to raise_error(Phlex::Rails::HelpersCalledBeforeRenderError)
  end
end
