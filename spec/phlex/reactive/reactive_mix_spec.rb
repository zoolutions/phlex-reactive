# frozen_string_literal: true

require "rails_helper"

# Issue #494: on(:action) and on_client(:click, ops) each force type="button"
# on an element-bound click trigger, and Phlex's mix joins two strings with a
# space, so two click bindings on one button rendered type="button button" —
# not a button type, so the browser treated it as a submit button.
# reactive_mix combines binding hashes the way mix does but keeps one `type`.
RSpec.describe Phlex::Reactive::Component, "#reactive_mix" do
  let(:klass) do
    Class.new(Phlex::HTML) do
      include Phlex::Reactive::Component

      def self.name = "ReactiveMixThing"

      reactive_state :count
      action :bump
      action :save

      def initialize(count: 0, build: nil)
        @count = count
        @build = build
      end

      def id = "reactive-mix-thing"
      def bump = @count += 1
      def save = nil

      # Renders whatever element the example builds, inside a form, so a
      # wrong type would make the button a submit button.
      def view_template
        div(**reactive_root) { form { instance_exec(&@build) } }
      end
    end
  end

  let(:component) { klass.new }

  around do
    it.run
  ensure
    if Phlex::Reactive.instance_variable_defined?(:@verbose_errors)
      Phlex::Reactive.remove_instance_variable(:@verbose_errors)
    end
  end

  def mixed(*hashes) = component.send(:reactive_mix, *hashes)

  def button_html(&build)
    html = klass.new(build:).call
    html[/<button[^>]*>/]
  end

  it "renders one type=\"button\" for on + on_client click bindings, with both descriptors" do
    tag = button_html { button(**reactive_mix(on(:bump), on_client(:click, js.toggle("#panel")))) { "Bump" } }

    expect(tag).to include('type="button"')
    expect(tag).not_to include("button button")
    expect(tag).to include("click-&gt;reactive#dispatch")
    expect(tag).to include("click-&gt;reactive#runOps")
  end

  it "renders one type=\"button\" for two on_client click bindings, and keeps both records" do
    attrs = mixed(component.send(:on_client, :click, component.send(:js).toggle("#a")),
      component.send(:on_client, :click, component.send(:js).toggle("#b")))

    expect(attrs[:type]).to eq("button")
    expect(attrs[:data][:action]).to eq("click->reactive#runOps click->reactive#runOps")
    records = attrs[:data][:reactive_ops_param].split
    expect(records.size).to eq(2)
    expect(records.map { JSON.parse(it).dig("ops", 0, 1, "to") }).to eq(["#a", "#b"])
  end

  it "still joins class and data-action the way mix does" do
    attrs = mixed(component.send(:on, :bump), { class: "btn" },
      component.send(:on_client, :dblclick, component.send(:js).toggle("#x")), { class: "btn-sm" })

    expect(attrs[:class]).to eq("btn btn-sm")
    expect(attrs[:data][:action]).to eq("click->reactive#dispatch dblclick->reactive#runOps")
    expect(attrs[:data][:reactive_action_param]).to eq("bump")
    expect(attrs[:type]).to eq("button")
  end

  it "matches mix when no hash carries a type" do
    a = { data: { action: "input->reactive#trackDirty" }, class: "a" }
    b = { data: { action: "change->reactive#dispatch" }, class: "b" }

    expect(mixed(a, b)).to eq(component.send(:mix, a, b))
  end

  it "keeps a lone type as it is" do
    expect(mixed(component.send(:on, :bump), { class: "btn" })[:type]).to eq("button")
    expect(mixed({ class: "x" }, { type: "submit" })[:type]).to eq("submit")
  end

  it "keeps a Symbol type, so Phlex still renders its underscores as dashes" do
    attrs = mixed(component.send(:on_client, :change, component.send(:js).toggle("#x")), { type: :datetime_local })

    expect(attrs[:type]).to eq(:datetime_local)
    html = Class.new(Phlex::HTML) { define_method(:view_template) { input(**attrs) } }.new.call
    expect(html).to include(%(type="datetime-local"))
  end

  it "keeps one type when a hash spells the key as a String" do
    Phlex::Reactive.verbose_errors = true
    attrs = mixed(component.send(:on, :bump), { "type" => "button", "class" => "btn" })

    expect(attrs).to include(type: "button", "class" => "btn")
    expect(attrs).not_to have_key("type")
  end

  it "ignores a nil type" do
    expect(mixed(component.send(:on, :bump), { type: nil })[:type]).to eq("button")
  end

  it "lets a type! override win, without raising" do
    Phlex::Reactive.verbose_errors = true

    expect(mixed(component.send(:on, :bump), component.send(:on_client, :click, component.send(:js).toggle("#x")),
      { type!: "submit" }))
      .to include(type: "submit")
  end

  it "takes trailing keyword attributes like mix" do
    attrs = component.send(:reactive_mix, component.send(:on, :bump), class: "btn", data: { testid: "bump" })

    expect(attrs).to include(type: "button", class: "btn")
    expect(attrs[:data]).to include(testid: "bump", reactive_action_param: "bump")
  end

  it "treats a Symbol and the String it renders as the same value" do
    Phlex::Reactive.verbose_errors = true

    expect(mixed(component.send(:on, :bump), { type: :button })[:type]).to eq(:button)
    expect(mixed({ type: :datetime_local }, { type: "datetime-local" })[:type]).to eq("datetime-local")
  end

  it "refuses two on() hashes: one element carries one action param" do
    expect { mixed(component.send(:on, :bump), component.send(:on, :save, event: "dblclick")) }
      .to raise_error(ArgumentError, /two on\(\) bindings on one element \(:bump, :save\)/)
  end

  describe "conflicting types" do
    let(:hashes) { [component.send(:on_client, :click, component.send(:js).toggle("#x")), { type: "checkbox" }] }

    it "raises under verbose_errors, naming both values" do
      Phlex::Reactive.verbose_errors = true

      expect { mixed(*hashes) }
        .to raise_error(Phlex::Reactive::Error, /reactive_mix got conflicting type values: "button", "checkbox"/)
    end

    it "names the values as the caller wrote them" do
      Phlex::Reactive.verbose_errors = true

      expect { mixed(hashes.first, { type: :check_box }) }
        .to raise_error(Phlex::Reactive::Error, /conflicting type values: "button", :check_box\./)
    end

    it "keeps the last value when verbose_errors is off (never a joined value)" do
      Phlex::Reactive.verbose_errors = false

      expect(mixed(*hashes)[:type]).to eq("checkbox")
    end
  end

  it "is available to a client-only component" do
    client = Class.new(Phlex::HTML) do
      include Phlex::Reactive::ClientBindings

      def self.name = "ReactiveMixClientThing"
    end.new

    attrs = client.send(:reactive_mix, client.send(:on_client, :click, client.send(:js).toggle("#a")),
      client.send(:on_client, :click, client.send(:js).toggle("#b")))
    expect(attrs[:type]).to eq("button")
  end
end
