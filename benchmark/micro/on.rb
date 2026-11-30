# frozen_string_literal: true

# Micro-bench: on(), which builds a server trigger's attributes on EVERY render
# (a list of N rows calls it N times). Each reserved keyword adds a check to
# it — issue #475's await_settled: is the latest — so this pins the per-call
# cost of the common shapes: a bare click, a debounced input, a trigger with
# params.
#
#   ruby benchmark/micro/on.rb

require_relative "../support/boot"

component = CounterComponent.new(count: 42)

BenchSupport.header("on throughput")
BenchSupport.ips do
  it.report("on(:increment)") { component.send(:on, :increment) }
  it.report("on(:set, event: input, debounce:)") { component.send(:on, :set, event: "input", debounce: 300) }
  it.report("on(:set, count: 3)") { component.send(:on, :set, count: 3) }
  it.report("on(:increment, await_settled: true)") { component.send(:on, :increment, await_settled: true) }
end

BenchSupport.header("on allocations (per call)")
BenchSupport.allocations("on(:increment)") { component.send(:on, :increment) }
BenchSupport.allocations("on(:set, event: input, debounce:)") { component.send(:on, :set, event: "input", debounce: 300) }
BenchSupport.allocations("on(:set, count: 3)") { component.send(:on, :set, count: 3) }
BenchSupport.allocations("on(:increment, await_settled: true)") do
  component.send(:on, :increment, await_settled: true)
end
