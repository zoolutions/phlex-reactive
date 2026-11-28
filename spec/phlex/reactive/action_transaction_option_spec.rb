# frozen_string_literal: true

require "rails_helper"

# Issue #481: `action :name, transaction: false` opts ONE action out of the
# endpoint's transaction. The declaration side: what is accepted, what the
# definition carries, and what a subclass inherits.
RSpec.describe "action transaction: option (issue #481)" do # rubocop:disable RSpec/DescribeClass
  def component_class(&body)
    Class.new(Phlex::HTML) do
      include Phlex::Reactive::Component

      def self.name = "TransactionOptionThing"

      reactive_state :count
      def initialize(count: 0) = @count = count
      def id = "tx-option"

      class_eval(&body)
    end
  end

  describe "the declaration" do
    it "accepts transaction: false and records it on the definition" do
      klass = component_class { action :refresh, transaction: false }

      expect(klass.reactive_actions[:refresh].transaction).to be(false)
    end

    it "defaults to true when the option is not passed" do
      klass = component_class { action :rename, params: { title: :string } }

      expect(klass.reactive_actions[:rename].transaction).to be(true)
    end

    it "accepts an explicit transaction: true" do
      klass = component_class { action :rename, transaction: true }

      expect(klass.reactive_actions[:rename].transaction).to be(true)
    end

    it "composes with params:" do
      klass = component_class { action :sync, params: { force: :boolean }, transaction: false }

      definition = klass.reactive_actions[:sync]
      expect(definition.transaction).to be(false)
      expect(definition.params).to eq({ force: :boolean })
    end

    it "raises ArgumentError at declaration for anything but true or false" do
      [:nope, nil, "false", 0].each do |value|
        expect { component_class { action :refresh, transaction: value } }
          .to raise_error(ArgumentError, /transaction: must be true or false/)
      end
    end
  end

  describe "inheritance" do
    it "inherits the parent's value with the action definition" do
      parent = component_class { action :refresh, transaction: false }
      child = Class.new(parent)

      expect(child.reactive_actions[:refresh].transaction).to be(false)
    end

    it "lets a subclass redeclare the action with another value" do
      parent = component_class { action :refresh, transaction: false }
      child = Class.new(parent) { action :refresh }

      expect(child.reactive_actions[:refresh].transaction).to be(true)
      expect(parent.reactive_actions[:refresh].transaction).to be(false)
    end
  end

  describe Phlex::Reactive::Component::ActionDefinition do
    it "defaults transaction to true for a caller that builds it without the field" do
      definition = described_class.new(name: :save, params: {}, schema: nil)

      expect(definition.transaction).to be(true)
    end

    it "rejects anything but true or false, so a direct caller cannot skip the transaction by accident" do
      expect { described_class.new(name: :save, params: {}, schema: nil, transaction: nil) }
        .to raise_error(ArgumentError, /transaction: must be true or false/)
    end

    it "keeps the value through #with" do
      definition = described_class.new(name: :save, params: {}, schema: nil, transaction: false)

      expect(definition.with(name: :other).transaction).to be(false)
    end

    it "stays Ractor-shareable once declared" do
      klass = component_class { action :refresh, transaction: false }
      definition = klass.reactive_actions[:refresh]

      expect(Ractor.shareable?(Phlex::Reactive::Shareable.share(definition))).to be(true)
    end
  end
end
