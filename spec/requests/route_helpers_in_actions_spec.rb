# frozen_string_literal: true

require "rails_helper"

# Through the endpoint: an action of a component that includes
# Phlex::Reactive::RoutesBeforeRender builds paths and URLs before any render,
# with the acting request's host. The module's own behaviour is in
# spec/phlex/reactive/routes_before_render_spec.rb.
RSpec.describe "Route helpers inside an action (issue #507)", type: :request do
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

  it "uses each request's own host when one thread handles two requests in a row" do
    host! "yoga.test"
    post_action(RouteInActionComponent, payload: { "s" => { "target" => nil } }, act: "remember")
    expect(response.body).to include("http://yoga.test/counter")

    host! "other.test"
    post_action(RouteInActionComponent, payload: { "s" => { "target" => nil } }, act: "remember")
    expect(response.body).to include("http://other.test/counter")
    expect(response.body).not_to include("yoga.test")
  end
end
