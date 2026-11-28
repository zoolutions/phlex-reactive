# frozen_string_literal: true

require "rails_helper"

# Issue #481: an action declared `transaction: false` runs without the
# endpoint's transaction. Everything else the endpoint does around an action
# (the around_action stack, the verify_authorized window, the reply) is the
# same as for a default action, on the same component.
RSpec.describe "action transaction: false (issue #481)", type: :request do
  let(:todo) { Todo.create!(title: "orig") }
  let(:payload) { { "gid" => todo.to_gid.to_s } }

  def post_probe(act, params: {})
    post_action(TransactionProbeComponent, act:, payload:, params:)
  end

  # The suite's transactional fixtures open a transaction around every example,
  # which every action would count. These examples run without it, so the
  # depths are the endpoint's own, and a write that escapes a rollback is
  # really in the database.
  context "without the suite's transactional fixture" do
    self.use_transactional_tests = false

    after { Todo.delete_all }

    it "opens no transaction for a transaction: false action" do
      post_probe("probe_untransacted")

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("open_transactions=0")
    end

    it "keeps the transaction for an action on the same component declared without the option" do
      post_probe("probe")

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("open_transactions=1")
    end

    it "keeps a write a transaction: false action made before it raised" do
      expect { post_probe("write_then_raise_untransacted", params: { title: "kept" }) }
        .to raise_error(TransactionProbeComponent::Boom)

      expect(todo.reload.title).to eq("kept")
    end

    it "still rolls back the same write in a default action" do
      expect { post_probe("write_then_raise", params: { title: "rolled back" }) }
        .to raise_error(TransactionProbeComponent::Boom)

      expect(todo.reload.title).to eq("orig")
    end

    it "runs around_action wrappers around it, outside any transaction, with its return value" do
      seen = {}
      Phlex::Reactive.around_action do |_ctx, &action|
        seen[:outside] = ActiveRecord::Base.connection.open_transactions
        seen[:returned] = action.call
      end

      post_probe("probe_untransacted")

      expect(response).to have_http_status(:ok)
      expect(seen).to eq(outside: 0, returned: 0)
    ensure
      Phlex::Reactive.reset_around_actions!
    end

    context "with verify_authorized on" do
      around do
        previous = Phlex::Reactive.verify_authorized
        Phlex::Reactive.verify_authorized = true
        it.run
      ensure
        Phlex::Reactive.verify_authorized = previous
      end

      it "raises AuthorizationNotVerified for an action that never authorizes, and keeps its write" do
        expect { post_probe("rename_unguarded_untransacted", params: { title: "sneaky" }) }
          .to raise_error(Phlex::Reactive::AuthorizationNotVerified, /rename_unguarded_untransacted/)

        # Documented: nothing to roll back. Authorize before any side effect.
        expect(todo.reload.title).to eq("sneaky")
      end

      it "renders no reply for that action" do
        # The reply would re-render the component (the implicit self-replace).
        expect_any_instance_of(TransactionProbeComponent).not_to receive(:view_template) # rubocop:disable RSpec/AnyInstance

        expect { post_probe("rename_unguarded_untransacted", params: { title: "sneaky" }) }
          .to raise_error(Phlex::Reactive::AuthorizationNotVerified)
      end

      it "answers 200 for an action that calls an intercepted authorization method" do
        post_probe("rename_authorized_untransacted", params: { title: "authorized" })

        expect(response).to have_http_status(:ok)
        expect(todo.reload.title).to eq("authorized")
      end

      it "answers 200 for an action that calls mark_authorized!" do
        post_probe("rename_marked_untransacted", params: { title: "marked" })

        expect(response).to have_http_status(:ok)
        expect(todo.reload.title).to eq("marked")
      end

      it "answers 200 for an action named in skip_verify_authorized" do
        post_probe("rename_skipped_untransacted", params: { title: "skipped" })

        expect(response).to have_http_status(:ok)
        expect(todo.reload.title).to eq("skipped")
      end
    end
  end

  describe "a controller subclass that overrides transaction_wrapper" do
    let(:subclass) do
      Class.new(Phlex::Reactive::ActionsController) do
        attr_reader :wrapped

        def transaction_wrapper(&)
          (@wrapped ||= []) << true
          super
        end
      end
    end

    # The subclass's own run_action_wrapped, the method the endpoint calls with
    # the resolved component (the around_action stack is empty here).
    def run_in(controller, action)
      component = TransactionProbeComponent.new(todo:)
      controller.send(:run_action_wrapped, component, TransactionProbeComponent.reactive_actions[action], {})
    end

    it "does not call the override for a transaction: false action" do
      controller = subclass.new

      run_in(controller, :probe_untransacted)

      expect(controller.wrapped).to be_nil
    end

    it "calls the override for a default action" do
      controller = subclass.new

      run_in(controller, :probe)

      expect(controller.wrapped).to eq([true])
    end
  end

  describe "an overridden transaction_wrapper" do
    it "is called for a default action and not for a transaction: false action" do
      calls = []
      # The endpoint's documented override point; a controller subclass that
      # overrides it is reached by the same dispatch this stub intercepts.
      allow_any_instance_of(Phlex::Reactive::ActionsController) # rubocop:disable RSpec/AnyInstance
        .to receive(:transaction_wrapper).and_wrap_original do |original, *args, &block|
          calls << :wrapped
          original.call(*args, &block)
        end

      post_probe("probe_untransacted")
      expect(response).to have_http_status(:ok)
      expect(calls).to be_empty

      post_probe("probe")
      expect(response).to have_http_status(:ok)
      expect(calls).to eq([:wrapped])
    end
  end

  # The reply's deferred and pending segments are built after the action
  # returned, so they do not depend on the transaction.
  describe "deferred and pending replies" do
    # The [action, target] of every turbo-stream in a reply, in order: what the
    # client applies. Tokens and handles differ per request, so they are left out.
    def stream_shape(body)
      body.scan(/<turbo-stream action="([^"]+)"(?: [^>]*?)? target="([^"]+)"/)
    end

    it "produces the same streams for reply.defer as a default action" do
      untransacted = stub_const("UntransactedDeferDemo", Class.new(DeferDemoComponent) { action :bump, transaction: false })

      post_action(DeferDemoComponent, act: "bump", payload: { "s" => { "count" => 1 } })
      default_shape = stream_shape(response.body)
      post_action(untransacted, act: "bump", payload: { "s" => { "count" => 1 } })

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('action="reactive:defer"')
      expect(stream_shape(response.body)).to eq(default_shape)
    end

    context "with reply.pending" do
      before do
        stream = double("stream", broadcast: nil)
        stub_const("Pgbus", Module.new) unless defined?(Pgbus)
        allow(Pgbus).to receive(:stream).and_return(stream)
        allow(Phlex::Reactive).to receive(:settle_capable?).and_return(true)
        allow(Phlex::Reactive::Defer).to receive_messages(
          one_shot_stream_key: "prdefer_deadbeef", signed_stream_src: "/pgbus/streams/signed"
        )
      end

      around do
        previous_adapter = ActiveJob::Base.queue_adapter
        previous_after_commit = ArchiveTodoJob.enqueue_after_transaction_commit
        ActiveJob::Base.queue_adapter = :test
        ArchiveTodoJob.enqueue_after_transaction_commit = true
        it.run
      ensure
        ActiveJob::Base.queue_adapter = previous_adapter
        ArchiveTodoJob.enqueue_after_transaction_commit = previous_after_commit
      end

      it "produces the same streams, and the job still carries the settle handle" do
        untransacted = stub_const("UntransactedArchiveQueue", Class.new(ArchiveQueueComponent) do
          action :archive, params: { id: :integer }, transaction: false
        end)

        post_action(ArchiveQueueComponent, act: "archive", params: { id: todo.id })
        default_shape = stream_shape(response.body)
        post_action(untransacted, act: "archive", params: { id: todo.id })

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("data-reactive-pending")
        expect(stream_shape(response.body)).to eq(default_shape)
        handles = ArchiveTodoJob.queue_adapter.enqueued_jobs.map { it["phlex_reactive_settle"] }
        expect(handles.size).to eq(2)
        expect(handles).to all(include("key" => "prdefer_deadbeef"))
      end
    end
  end
end
