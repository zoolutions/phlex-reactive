# frozen_string_literal: true

require "spec_helper"
require "phlex"

# Issue #475: a click that waits for the page's pending debounced saves.
# reactive_await_settled marks a form, a submit button or a link (in any Phlex
# view, a plain one included); on(..., await_settled: true) marks a reactive
# trigger. The client does the waiting.
RSpec.describe Phlex::Reactive::AwaitSettled do
  let(:plain_view) do
    Class.new(Phlex::HTML) do
      include Phlex::Reactive::AwaitSettled

      def view_template
        form(action: "/advance", method: "post", **reactive_await_settled) do
          button(type: "submit") { "Continue" }
        end
        a(href: "/next", **reactive_await_settled(class: "btn", data: { testid: "next" })) { "Next" }
      end
    end
  end

  let(:component_klass) do
    Class.new do
      include Phlex::Reactive::Component

      def self.name = "StepThing"

      reactive_state :step
      action :advance
      action :save

      def initialize(step: 0) = @step = step
    end
  end

  describe "#reactive_await_settled" do
    it "marks the element with the STRING \"true\" (Phlex renders a bare true valueless)" do
      html = plain_view.new.call

      expect(html).to include('<form action="/advance" method="post" data-reactive-await-settled="true">')
    end

    it "mixes extra attributes in, data: included" do
      html = plain_view.new.call

      expect(html).to include('<a href="/next" data-reactive-await-settled="true" data-testid="next" class="btn">')
    end

    it "is part of every reactive component's helpers" do
      expect(component_klass.new.reactive_await_settled).to eq(data: { reactive_await_settled: "true" })
    end
  end

  describe "#on await_settled:" do
    subject(:instance) { component_klass.new }

    it "flags the trigger with the STRING \"true\"" do
      attrs = instance.send(:on, :advance, await_settled: true)

      expect(attrs[:data][:reactive_await_settled_param]).to eq("true")
      expect(attrs[:data][:action]).to eq("click->reactive#dispatch")
    end

    it "keeps await_settled: out of the explicit params payload (a reserved keyword)" do
      attrs = instance.send(:on, :advance, await_settled: true, step: 2)

      expect(JSON.parse(attrs[:data][:reactive_params_param])).to eq({ "step" => 2 })
    end

    it "emits nothing for the default or an explicit false (byte-identical markup)" do
      expect(instance.send(:on, :advance, await_settled: false)).to eq(instance.send(:on, :advance))
      expect(instance.send(:on, :advance)[:data]).not_to have_key(:reactive_await_settled_param)
    end

    it "composes with a window-bound shortcut (a keyboard Continue)" do
      attrs = instance.send(:on, :advance, shortcut: "mod+enter", await_settled: true)

      expect(attrs[:data][:reactive_await_settled_param]).to eq("true")
    end

    it "raises with debounce: or throttle: (a held gesture, not a hot event)" do
      expect { instance.send(:on, :save, event: "input", debounce: 300, await_settled: true) }
        .to raise_error(ArgumentError, /on\(:save\) got await_settled: with debounce:/)
      expect { instance.send(:on, :save, event: "scroll", throttle: 250, await_settled: true) }
        .to raise_error(ArgumentError, /on\(:save\) got await_settled: with throttle:/)
    end

    [nil, "true", 1, :yes].each do |bad|
      it "raises on await_settled: #{bad.inspect} (true or false only)" do
        expect { instance.send(:on, :advance, await_settled: bad) }
          .to raise_error(ArgumentError, "on(:advance) await_settled: must be true or false, got #{bad.inspect}")
      end
    end
  end
end
