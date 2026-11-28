# frozen_string_literal: true

# The per-action transaction opt-out fixture (issue #481). Record-backed so the
# request specs can see what the endpoint's transaction does to a write: each
# action records how many transactions were open while it ran, and the pairs
# differ only in `transaction: false`.
#
#   probe / probe_untransacted                  — record the open-transaction depth
#   write_then_raise / …_untransacted           — write, then raise Boom
#   rename_unguarded_untransacted               — write, authorize nothing
#   rename_marked_untransacted                  — mark_authorized!, then write
#   rename_authorized_untransacted              — authorize! (intercepted), then write
#   rename_skipped_untransacted                 — per-action skip_verify_authorized
class TransactionProbeComponent < ApplicationComponent
  include Phlex::Reactive::Component

  class Boom < StandardError; end

  reactive_record :todo

  action :probe
  action :probe_untransacted, transaction: false
  action :write_then_raise, params: { title: :string }
  action :write_then_raise_untransacted, params: { title: :string }, transaction: false
  action :rename_unguarded_untransacted, params: { title: :string }, transaction: false
  action :rename_marked_untransacted, params: { title: :string }, transaction: false
  action :rename_authorized_untransacted, params: { title: :string }, transaction: false
  action :rename_skipped_untransacted, params: { title: :string }, transaction: false

  skip_verify_authorized :rename_skipped_untransacted

  def initialize(todo:)
    @todo = todo
  end

  def probe = record_depth
  def probe_untransacted = record_depth

  def write_then_raise(title:) = write_and_raise(title)
  def write_then_raise_untransacted(title:) = write_and_raise(title)

  def rename_unguarded_untransacted(title:)
    @todo.update!(title:)
  end

  def rename_marked_untransacted(title:)
    mark_authorized!
    @todo.update!(title:)
  end

  def rename_authorized_untransacted(title:)
    authorize!
    @todo.update!(title:)
  end

  def rename_skipped_untransacted(title:)
    @todo.update!(title:)
  end

  def view_template
    li(id:, **reactive_attrs) { "#{@todo.title} open_transactions=#{@open_transactions.inspect}" }
  end

  # The app-side authorization helper the interceptor wraps (as in
  # AuthorizedTodoComponent): a non-raising return marks the window.
  def authorize! = true # rubocop:disable Naming/PredicateMethod

  private

  # The value the template renders, and the action's return value (which the
  # endpoint ignores, but an around_action wrapper receives). No authorization
  # call: the dummy runs with verify_authorized off, and the verify-on examples
  # use the rename_* actions, so there is nothing for this one to mark.
  def record_depth
    @open_transactions = ::ActiveRecord::Base.connection.open_transactions
  end

  def write_and_raise(title)
    @todo.update!(title:)
    raise Boom, "after the write"
  end
end
