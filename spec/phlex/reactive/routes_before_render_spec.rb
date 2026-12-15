# frozen_string_literal: true

require "rails_helper"

# Issue #507: route helpers before render, opt-in. phlex-rails hands a
# component the Rails view context only while it renders; with the module, a
# reactive component answers route helpers from the acting request before it
# renders, and every other view helper still raises.
RSpec.describe Phlex::Reactive::RoutesBeforeRender do
  context "when a reactive request is running and the component has not rendered" do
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

    it "answers url_for with a hash" do
      component = RouteInActionComponent.new

      expect(component.url_for(controller: "/demos", action: "counter", only_path: true)).to eq("/counter")
      expect(component.url_for(controller: "/demos", action: "counter", only_path: false)).to eq("http://yoga.test/counter")
    end

    it "still refuses every other view helper" do
      expect { RouteInActionComponent.new.view_context.session }
        .to raise_error(Phlex::Rails::HelpersCalledBeforeRenderError, /`session` is a view helper/)
    end

    it "leaves a component without the module as phlex-rails has it" do
      plain = Class.new(ApplicationComponent) do
        include Phlex::Rails::Helpers::Routes
        include Phlex::Reactive::Component
      end

      expect { plain.new.counter_path }.to raise_error(Phlex::Rails::HelpersCalledBeforeRenderError)
    end
  end

  it "still refuses route helpers outside both a render and a reactive request" do
    expect { RouteInActionComponent.new.counter_path }
      .to raise_error(Phlex::Rails::HelpersCalledBeforeRenderError)
  end
end
