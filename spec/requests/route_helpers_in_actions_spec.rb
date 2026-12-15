# frozen_string_literal: true

require "rails_helper"

# A component's route helpers (phlex-rails' Helpers::Routes) read url_options
# from the Rails view context, which phlex-rails hands out only while the
# component renders. An action runs before any render, so a path built there
# raised Phlex::Rails::HelpersCalledBeforeRenderError. During a reactive
# request the component answers route helpers from the acting request; every
# other view helper still raises until render.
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

  it "uses each request's own host when one thread handles two requests in a row" do
    host! "yoga.test"
    post_action(RouteInActionComponent, payload: { "s" => { "target" => nil } }, act: "remember")
    expect(response.body).to include("http://yoga.test/counter")

    host! "other.test"
    post_action(RouteInActionComponent, payload: { "s" => { "target" => nil } }, act: "remember")
    expect(response.body).to include("http://other.test/counter")
    expect(response.body).not_to include("yoga.test")
  end

  describe "during a reactive request, before a render" do
    around { |example| Phlex::Reactive.with_url_options({ host: "yoga.test" }) { example.run } }

    it "answers route helpers whatever order the component includes Routes in" do
      routes_first = Class.new(ApplicationComponent) do
        include Phlex::Rails::Helpers::Routes
        include Phlex::Reactive::Component
        include Phlex::Reactive::RoutesBeforeRender
      end

      expect(routes_first.new.counter_path).to eq("/counter")
      expect(RouteInActionComponent.new.counter_url).to eq("http://yoga.test/counter")
    end

    it "answers url_for, the route helper that takes a record or a hash" do
      component = RouteInActionComponent.new

      expect(component.url_for(controller: "/demos", action: "counter", only_path: true)).to eq("/counter")
      expect(component.url_for(controller: "/demos", action: "counter", only_path: false)).to eq("http://yoga.test/counter")
    end

    it "still refuses every other view helper" do
      expect { RouteInActionComponent.new.view_context.session }
        .to raise_error(Phlex::Rails::HelpersCalledBeforeRenderError, /`session` is a view helper/)
    end
  end

  it "reports whether an actor's reactive request is being handled" do
    expect(Phlex::Reactive.actor_request?).to be(false)
    Phlex::Reactive.with_url_options({ host: "yoga.test" }) do
      expect(Phlex::Reactive.actor_request?).to be(true)
    end
    expect(Phlex::Reactive.actor_request?).to be(false)
  end

  it "leaves a component without the module as phlex-rails has it" do
    plain = Class.new(ApplicationComponent) do
      include Phlex::Rails::Helpers::Routes
      include Phlex::Reactive::Component
    end

    Phlex::Reactive.with_url_options({ host: "yoga.test" }) do
      expect { plain.new.counter_path }.to raise_error(Phlex::Rails::HelpersCalledBeforeRenderError)
    end
  end

  it "answers route helpers in an action run through run_reactive" do
    expect(run_reactive(RouteInActionComponent.new, :go).redirect_url).to eq("/counter")
  end

  it "still refuses view helpers outside both a render and a reactive request" do
    expect { RouteInActionComponent.new.counter_path }
      .to raise_error(Phlex::Rails::HelpersCalledBeforeRenderError)
  end
end
