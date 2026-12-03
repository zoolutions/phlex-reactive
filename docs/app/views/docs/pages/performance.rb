# frozen_string_literal: true

module Views
  module Docs
    module Pages
      class Performance < DocsUI::Page
        title 'Performance'
        eyebrow 'Guide'
        description 'How phlex-reactive keeps the component re-render, identity-token signing, param coercion, and broadcast fan-out fast, plus how to benchmark them yourself'

        def lead
          'phlex-reactive aims to be fast in the places that run on every interaction — the re-render, ' \
            'the token signing, the param coercion, and the client hot path.'
        end

        def content
          overview
          hot_paths
          observability
          measuring
          before_change
          numbers
          verify_and_sign
          deferred_segments
          cached_fragments
          client_numbers
          loading_the_client
          dormant_roots
          what_loads_when
          ci
          every_change
          adding_a_benchmark
        end

        private

        def overview
          DocsUI::Section('What we optimize') do
            DocsUI::Prose() do
              p do
                plain 'phlex-reactive aims to be fast in the places that run on every interaction: the '
                plain 'component re-render, the identity-token signing, the param coercion, and the client '
                plain 'request hot path. This page documents how those paths are kept fast, how to measure '
                plain 'them yourself, and how performance is part of every change.'
              end
              p do
                plain 'The honest summary: the re-render is the part we control and the part we optimized '
                plain 'hardest, but a full HTTP action is dominated by the Rails middleware stack and (for '
                plain 'record-backed components) the database — so the render wins matter most for '
                strong { 'broadcasts' }
                plain ', which have no HTTP overhead to amortize against. To be precise about the fan-out: '
                plain 'a '
                code { 'broadcast_to' }
                plain ' call renders the component '
                strong { 'once' }
                plain ' and hands the finished HTML to the transport, so every subscriber of that stream '
                plain 'shares one payload (the per-subscriber cost is transport-side, not a render). The '
                plain 'render cost multiplies per '
                strong { 'call' }
                plain ': pushing one change to K different stream keys with a hand-written loop over '
                code { 'broadcast_to' }
                plain ' is K builds + K renders + K token signings of byte-identical HTML. For that same-payload, '
                plain 'many-key fan-out, passing '
                code { 'each:' }
                plain ' (issue #119) renders '
                strong { 'once' }
                plain ' and loops only the cheap channel call — measured at ~9.5× throughput and ~8× fewer '
                plain 'allocations at K=10 (see the fan-out table below). Per-viewer content ('
                code { 'visible_to:' }
                plain '-style rendering, DIFFERENT HTML per viewer) stays the irreducible render-per-viewer case. '
                plain 'Measure before you optimize; the harness below exists so you never have to guess.'
              end
            end
          end
        end

        def hot_paths
          DocsUI::Section('The hot paths') do
            DocsUI::Prose() do
              ul do
                li do
                  code { 'render_component' }
                  plain ' — every action re-render and every broadcast render. Renders through '
                  plain "phlex-rails' lightweight "
                  code { '#render_in' }
                  plain ' against a memoized off-request view context, instead of '
                  code { 'ActionController.renderer.render' }
                  plain '. ~1.9× faster, ~half the allocations, byte-identical HTML.'
                end
                li do
                  plain 'view context / '
                  code { 'TagBuilder' }
                  plain ' — built once per thread per component class and reused. The context is '
                  plain 'request-bound ('
                  code { 'Phlex::Reactive.request_bound_view_context' }
                  plain ') so request-dependent helpers — '
                  code { 'form_authenticity_token' }
                  plain ', '
                  code { 'protect_against_forgery?' }
                  plain ', host-aware '
                  code { '*_url' }
                  plain ' — keep working during a re-render/broadcast. The request setup happens only on '
                  plain 'the build, not per render, and it is reset on Rails code reload.'
                end
                li do
                  code { 'reactive_token' }
                  plain ' — every render (it is in '
                  code { 'reactive_attrs' }
                  plain '). Ivar symbols ('
                  code { ':@count' }
                  plain ') and state string-keys are precomputed per class, so signing no longer allocates '
                  plain 'a Symbol/String per state key. The HMAC itself dominates and is unavoidable.'
                end
                li do
                  code { 'on(:action)' }
                  plain ' — every trigger rendered. The no-params case (the common one) skips re-serializing '
                  code { '{}' }
                  plain ' to JSON.'
                end
                li do
                  code { 'coerce_params' }
                  plain ' — every action with a param schema. Three wins on this path: the schema is '
                  strong { 'compiled once at declaration' }
                  plain ' ('
                  code { 'ParamSchema.compile' }
                  plain ', from '
                  code { 'action :name, params:' }
                  plain '), so a click never re-walks or re-validates it; the per-request work is '
                  strong { 'bracket-key expansion' }
                  plain ' of Rails-form field names ('
                  code { 'invoice[items][0][qty]' }
                  plain ' → nested hash) using a frozen '
                  code { 'BRACKET_SEGMENT' }
                  plain ' regex (no per-key recompile); and each scalar dispatches through the '
                  strong { 'param-type registry' }
                  plain ', which is frozen after boot ('
                  code { 'freeze_param_types!' }
                  plain ') so lookups hit a stable hash with no allocation.'
                end
                li do
                  plain 'client meta lookups — every dispatch. The page-stable action path is resolved once '
                  plain 'per controller; CSRF + pgbus connection id stay live (they can rotate).'
                end
              end
            end
          end
        end

        def observability
          DocsUI::Section('Observability (ActiveSupport::Notifications)') do
            DocsUI::Callout(:tip) do
              plain 'Turnkey APM adapters ('
              code { 'Phlex::Reactive.apm = :appsignal' }
              plain '), error reporting, and the full event reference now live on the '
              a(href: '/docs/observability') { 'Observability & APM' }
              plain ' page. This section keeps the performance-relevant note: an unsubscribed '
              code { 'instrument' }
              plain ' is cheap, so the hot paths carry it unconditionally.'
            end
            DocsUI::Prose() do
              p do
                plain 'The hot paths emit '
                code { 'ActiveSupport::Notifications' }
                plain ' events so an APM (AppSignal, Datadog, Skylight) sees reactive traffic at the '
                strong { 'component level' }
                plain ' — which component/action a slow request was, how long a render took, and broadcast '
                plain 'fan-out. Three events, all in the '
                code { 'phlex_reactive' }
                plain ' namespace:'
              end
              ul do
                li do
                  code { 'action.phlex_reactive' }
                  plain ' — one per request. Payload: '
                  code { 'component' }
                  plain ', '
                  code { 'action' }
                  plain ', '
                  code { 'outcome' }
                  plain ' ('
                  code { 'ok' }
                  plain '/'
                  code { 'denied_undeclared' }
                  plain '/'
                  code { 'invalid_token' }
                  plain '/'
                  code { 'not_found' }
                  plain '/'
                  code { 'unauthorized' }
                  plain '/'
                  code { 'unverified' }
                  plain ').'
                end
                li do
                  code { 'render.phlex_reactive' }
                  plain ' — around each component render. Payload: '
                  code { 'component' }
                  plain ', '
                  code { 'bytesize' }
                  plain '.'
                end
                li do
                  code { 'broadcast.phlex_reactive' }
                  plain ' — around each '
                  code { 'broadcast_to' }
                  plain ' call (fires on Action Cable AND pgbus). Payload: '
                  code { 'component' }
                  plain ', '
                  code { 'stream_action' }
                  plain ', '
                  code { 'streamables' }
                  plain ' (the key count).'
                end
                li do
                  code { 'defer.phlex_reactive' }
                  plain ' — one per deferred render (the '
                  code { 'reply.defer' }
                  plain ' endpoint). Payload: '
                  code { 'component' }
                  plain ', '
                  code { 'outcome' }
                  plain ' ('
                  code { 'ok' }
                  plain '/'
                  code { 'no_content' }
                  plain '/'
                  code { 'invalid_token' }
                  plain '/'
                  code { 'not_found' }
                  plain '/'
                  code { 'unauthorized' }
                  plain ').'
                end
              end
              p do
                strong { 'Payloads carry names, the outcome, and sizes only' }
                plain ' — never the token, the params, or component state, so an event can never leak a '
                plain 'secret. An '
                code { 'invalid_token' }
                plain ' event has no trusted component name (the token did not verify), so it is omitted.'
              end
              p { plain 'Subscribe from an initializer exactly as you would for any Rails event:' }
            end
            DocsUI::Code(<<~'RUBY', lexer: :ruby, filename: 'config/initializers/phlex_reactive_apm.rb')
              ActiveSupport::Notifications.subscribe('action.phlex_reactive') do |*args|
                event = ActiveSupport::Notifications::Event.new(*args)
                # event.payload => { component:, action:, outcome: }
                # event.duration => ms
                MyAPM.record("reactive.#{event.payload[:outcome]}", event.duration,
                  component: event.payload[:component], action: event.payload[:action])
              end
            RUBY
            DocsUI::Prose() do
              p do
                plain 'To watch reactive traffic in your own log without an APM, flip on the bundled '
                code { 'LogSubscriber' }
                plain ' (default off). It logs one compact line per event at DEBUG:'
              end
            end
            DocsUI::Code(<<~RUBY, lexer: :ruby, filename: 'config/initializers/phlex_reactive.rb')
              Phlex::Reactive.log_events = true
              # [reactive] Counter#increment ok (3.1ms)
              # [reactive] Counter#drop_table denied_undeclared (0.2ms)
              # [reactive] render Counter 512B (0.9ms)
              # [reactive] broadcast replace Counter →2 (1.4ms)
              # [reactive] defer SlowTotals ok (18.2ms)
            RUBY
            DocsUI::Callout(:tip) do
              plain 'The events fire whether or not you enable the LogSubscriber — the flag only controls the '
              plain "gem's own log lines. An unsubscribed instrument is cheap (a few objects per call, zero "
              plain 'retained), so the hot paths carry it unconditionally.'
            end
            DocsUI::Prose() do
              h3 { 'Client debug mode (devtools-lite)' }
              p do
                plain 'The '
                code { 'LogSubscriber' }
                plain ' above is the '
                strong { 'server' }
                plain ' lens. The '
                strong { 'client' }
                plain ' lens is '
                code { 'console.error' }
                plain ' on a failure plus the lifecycle events — but on the '
                em { 'successful-but-wrong' }
                plain ' path (which streams arrived? did a token refresh come?) there was nothing to see. '
                code { 'Phlex::Reactive.debug' }
                plain ' fills that gap: turn it on and every reactive root carries '
                code { 'data-reactive-debug="true"' }
                plain ', so the generic controller '
                code { 'console.group' }
                plain 's every dispatch in the browser.'
              end
            end
            DocsUI::Code(<<~RUBY, lexer: :ruby, filename: 'config/initializers/phlex_reactive.rb')
              Phlex::Reactive.debug = Rails.env.development?
            RUBY
            DocsUI::Code(<<~TEXT, lexer: :text, filename: 'browser console')
              ▼ reactive #todo_42 rename → 200 (48ms)
                  params: [title] + collected: [title]
                  encoding: json
                  streams: replace → #todo_42
                  token: refreshed ✓
            TEXT
            DocsUI::Callout(:tip) do
              strong { 'Names and outcomes only.' }
              plain ' The trace shows the param and collected-field '
              strong { 'names' }
              plain ' (never their values — they may be sensitive), the encoding, the status, the response '
              plain 'stream actions + targets, whether a token refresh arrived ('
              strong { 'never the token value' }
              plain '), and the round-trip ms. Off (the default) it does nothing — one attribute check per '
              plain 'dispatch, no string building — so leave it gated on '
              code { 'Rails.env.development?' }
              plain '.'
            end
            DocsUI::Prose() do
              h3 { 'Why a param silently vanished (verbose_errors)' }
              p do
                plain 'The '
                code { 'LogSubscriber' }
                plain ' tells you a request happened; '
                code { 'Phlex::Reactive.verbose_errors' }
                plain ' tells you '
                em { 'why an action got its keyword default instead of your value' }
                plain ' — the drop-don\'t-fabricate contract means a param that fails coercion or isn\'t in '
                plain 'the schema is dropped '
                strong { 'without an error' }
                plain '. When on, param coercion warn-logs every dropped key with its '
                strong { 'bracketed path' }
                plain ' and reason ('
                code { 'undeclared' }
                plain ' — not in the schema, the '
                code { 'invoice[date]' }
                plain '-vs-flat-schema footgun; or '
                code { 'uncoercible' }
                plain ' — present but wouldn\'t cast), and an endpoint failure carries a plain-text '
                plain 'diagnostic body. It defaults to '
                code { 'Rails.env.local?' }
                plain ' (development '
                strong { 'and' }
                plain ' test), so production stays opaque unless you opt in.'
              end
            end
            DocsUI::Code(<<~RUBY, lexer: :ruby, filename: 'config/initializers/phlex_reactive.rb')
              Phlex::Reactive.verbose_errors = Rails.env.local?  # the default; set = false to silence
              # [phlex-reactive] dropped param invoice[date] (undeclared)
              # [phlex-reactive] dropped param invoice_items_attributes[0][qty] (uncoercible)
            RUBY
            DocsUI::Callout(:note) do
              plain 'The diagnostics collector is a '
              strong { 'nil check on the hot path' }
              plain ' — with the flag off, '
              code { 'coerce' }
              plain ' passes a '
              code { 'nil' }
              plain ' collector and every diagnostic branch early-returns, so the drop-path stays zero-cost '
              plain 'in production. The bracketed-path logging only runs when you flip the flag on.'
            end
          end
        end

        def measuring
          DocsUI::Section('Measuring') do
            DocsUI::Prose() do
              p { plain 'Everything is driven from rake:' }
            end
            DocsUI::Code(<<~SHELL, lexer: :shell)
              rake bench           # the micro-benchmark suite (alias for bench:micro)
              rake bench:micro     # render, reactive_token, verify/sign, coerce_params — isolates each method
              rake bench:request   # end-to-end POST /reactive/actions through the full Rack stack
              rake bench:client    # the client hot paths (extractToken, collectFields, recompute, runOps, connect, debounced input, listnav) via bun
              rake bench:one[render]  # a single micro-bench by name
            SHELL
            DocsUI::Prose() do
              ul do
                li do
                  strong { 'Micro-benches' }
                  plain ' ('
                  code { 'benchmark/micro/*.rb' }
                  plain ') isolate one method with benchmark-ips (throughput) and memory_profiler '
                  plain '(allocations). They boot the dummy app so they exercise the real render path.'
                end
                li do
                  strong { 'The request bench' }
                  plain ' ('
                  code { 'benchmark/request/derailed.rb' }
                  plain ") drives the dummy app's full Rack stack (middleware → router → controller → token "
                  plain 'verify → action → re-render → turbo-stream) via '
                  code { 'Rack::MockRequest' }
                  plain ' — the same call-the-app primitive derailed_benchmarks uses — so the numbers '
                  plain 'reflect production action latency.'
                end
                li do
                  strong { 'The client bench' }
                  plain ' ('
                  code { 'benchmark/client/' }
                  plain ', run with '
                  code { 'bun' }
                  plain ') covers the JS dispatch hot path — '
                  code { '#extractToken' }
                  plain ', '
                  code { '#collectFields' }
                  plain ', '
                  code { 'recompute' }
                  plain ', a debounced keystroke — with '
                  a(href: 'https://github.com/evanwashere/mitata') { plain 'mitata' }
                  plain ' + '
                  a(href: 'https://github.com/capricorn86/happy-dom') { plain 'happy-dom' }
                  plain ". It drives the controller's PUBLIC surface only (no test-only exports on the "
                  plain 'shipped controller), so nothing under '
                  code { 'app/javascript/' }
                  plain ' changes. Read the framing below before comparing numbers across machines.'
                end
              end
              h3 { 'Reading the output' }
              p do
                plain 'benchmark-ips reports '
                strong { 'i/s' }
                plain ' (iterations per second — higher is better) and '
                strong { 'μs/i' }
                plain ' (microseconds per call — lower is better). memory_profiler reports '
                strong { 'objects/bytes allocated' }
                plain ' (transient GC pressure) and '
                strong { 'retained' }
                plain ' (objects that survive — a steady climb here is a leak). For a re-render, retained '
                plain 'should be 0; a non-zero retained count per render is the smell the view-context '
                plain 'memoization fixed.'
              end
            end
          end
        end

        def before_change
          DocsUI::Section('Measure BEFORE you change') do
            DocsUI::Prose() do
              p do
                plain 'The first rule: capture the baseline before touching code, or you cannot claim a '
                plain 'delta. The cleanest way for a gem is an isolated worktree so '
                code { 'main' }
                plain ' and your branch run the same script on the same machine:'
              end
            end
            DocsUI::Code(<<~SHELL, lexer: :shell)
              git worktree add --detach /tmp/baseline main
              # Copy the harness AND the Rakefile/Gemfile so `rake bench` exists in the
              # pristine tree (main predates the bench task).
              cp -r benchmark /tmp/baseline/ && cp Gemfile Rakefile /tmp/baseline/
              (cd /tmp/baseline && bundle install && RAILS_ENV=test bundle exec rake bench:micro) > /tmp/before.txt
              RAILS_ENV=test bundle exec rake bench:micro > /tmp/after.txt   # your branch
              diff /tmp/before.txt /tmp/after.txt
              git worktree remove --force /tmp/baseline
            SHELL
            DocsUI::Prose() do
              p do
                plain 'If the branch added a bench that calls a method not on '
                code { 'main' }
                plain ' (e.g. a new '
                code { 'reset_*!' }
                plain '), write a baseline-safe script that only calls methods present on '
                code { 'main' }
                plain ' and run that in both trees.'
              end
            end
            DocsUI::Callout(:note) do
              plain 'There is no committed baseline file — shared CI runners are too noisy for a hard ' \
                    'regression gate — which is exactly why the before/after has to be a deliberate ' \
                    'same-machine measurement, not a comparison against a number from another box.'
            end
            DocsUI::Prose() do
              p do
                plain 'Toggling a single optimization in place (e.g. '
                code { 'PHLEX_REACTIVE_NO_CACHE=1 ruby benchmark/micro/render.rb' }
                plain ') is an even cleaner apples-to-apples for one change — it removes machine-to-machine '
                plain 'and worktree variance.'
              end
            end
          end
        end

        def numbers
          DocsUI::Section('Representative numbers') do
            DocsUI::Prose() do
              p do
                plain 'Measured on Ruby 3.4 +YJIT, Apple Silicon, the dummy app — the before column is '
                plain 'pristine '
                code { 'main' }
                plain ' run in an isolated worktree with the same script as the after column, so it is a '
                plain 'true same-machine before/after. '
                strong { 'Your absolute numbers will differ; the ratios are the point.' }
              end
              ul do
                li do
                  code { 'render_component' }
                  plain ' throughput: 6.99k i/s (143 μs) → 14.1k i/s (71 μs) — '
                  strong { '2.0× faster' }
                  plain '.'
                end
                li do
                  code { 'render_component' }
                  plain ' allocations: 212 obj → 99 obj — '
                  strong { '−53%' }
                  plain '.'
                end
                li do
                  code { 'to_stream_replace' }
                  plain ' throughput: 4.60k i/s (217 μs) → 8.00k i/s (125 μs) — '
                  strong { '1.7× faster' }
                  plain '.'
                end
                li do
                  code { 'to_stream_replace' }
                  plain ' allocations: 331 obj → 191 obj — '
                  strong { '−42%' }
                  plain '.'
                end
                li do
                  code { 'reactive_token' }
                  plain ' (state) allocations: 14 obj → 11 obj — −21%.'
                end
                li do
                  code { 'on(:action)' }
                  plain ' (no params) allocations: 6 obj → 5 obj — −17%.'
                end
              end
              h3 { 'Multi-key broadcast fan-out (issue #119)' }
              p do
                plain 'The '
                code { 'broadcast' }
                plain ' bench doubles the transport out to a no-op, so what is measured is the server-side '
                plain 'build + render + identity-HMAC cost a broadcast pays before the wire. Fanning one '
                plain 'component out to K=10 stream keys, a hand-written loop over '
                code { 'broadcast_to(key, replace:)' }
                plain ' vs '
                code { 'broadcast_to(each: keys, replace:)' }
                plain ':'
              end
              ul do
                li do
                  plain 'Throughput: 2.88k i/s (347 μs) → 27.3k i/s (37 μs) — '
                  strong { '9.5× faster' }
                  plain ' (and within ~4% of a single 1-key broadcast: K renders + K HMACs collapse to 1 + 1).'
                end
                li do
                  plain 'Allocations: 1250 obj / 186 KB → 151 obj / 22 KB — '
                  strong { '−88%' }
                  plain ' objects, 0 retained.'
                end
                li do
                  code { 'model_param_name' }
                  plain ' (the measure-first candidate): 815k i/s, 8 obj/call — immaterial next to the '
                  plain '~37 μs build, so it was measured and left alone (no memoization).'
                end
              end
              h3 { 'Full-stack request numbers' }
              p { plain 'No clean before/after — these are reference figures for production action shape:' }
              ul do
                li do
                  code { 'POST /reactive/actions' }
                  plain ' (state-backed): ~1.6k req/s (636 μs), 828 obj/req.'
                end
                li do
                  code { 'POST /reactive/actions' }
                  plain ' (record-backed, +DB): ~1.1k req/s (895 μs), 1316 obj/req.'
                end
                li do
                  code { 'coerce_params' }
                  plain ' (2-row nested form): ~37k i/s (27 μs), 218 obj/call.'
                end
              end
              h3 { 'What these tell you' }
              ul do
                li do
                  plain 'The render path got ~2× faster and halved its allocations — but at the full request '
                  plain 'level that delta is within noise, because routing + middleware + token verify + '
                  plain 'transaction dominate. Do not expect a render optimization to move request '
                  plain 'throughput; expect it to move broadcast-heavy code — one render per broadcast '
                  plain 'call, so K stream keys (or per-viewer rendering) = K renders with no HTTP — and '
                  plain 'to cut GC pressure under load.'
                end
                li do
                  plain 'Record-backed actions are ~1.4× slower than state-backed — that is the GlobalID '
                  plain 're-find + DB write, which is the security model working as designed (state lives in '
                  plain 'the database), not overhead to remove.'
                end
                li do
                  plain 'Signing a record-backed token no longer builds a GlobalID URI. For a record whose '
                  code { 'to_gid' }
                  plain " is GlobalID's own and whose id is an Integer, the gid string is built directly "
                  plain '(byte-identical, pinned by a spec); anything else still calls '
                  code { 'to_gid' }
                  plain '. In-place A/B: the record-backed token went from ~11.4 µs and 54 objects to '
                  plain '~5.2 µs and 20, so a 100-row record-backed list signs its rows in about half the time.'
                end
              end
            end
          end
        end

        def verify_and_sign
          DocsUI::Section('Verify & sign numbers') do
            DocsUI::Prose() do
              p do
                plain 'The two MessageVerifier HMAC paths run on every interaction: '
                code { 'Phlex::Reactive.verify' }
                plain ' before anything else on every request ('
                code { 'ActionsController#verified_payload' }
                plain ' is the first line — a garbage-token flood pays it too), and '
                code { 'Phlex::Reactive.sign' }
                plain ' once per rendered component ('
                code { 'reactive_token' }
                plain ' — so N times for an N-row reactive collection). '
                code { 'benchmark/micro/verify.rb' }
                plain ' isolates both. Ruby 3.4 +YJIT, Apple Silicon, the dummy app:'
              end
              h3 { 'verify — four cost classes' }
              ul do
                li do
                  strong { 'garbage' }
                  plain ' ('
                  code { '"x" * 64' }
                  plain ', the flood cost): ~1.2M i/s (0.8 μs), 4 obj/call. A malformed token bails at '
                  plain 'format parsing before the HMAC ever runs, so a bad-token flood is the '
                  em { 'cheapest' }
                  plain ' path — nothing to optimize.'
                end
                li do
                  strong { 'tampered' }
                  plain ' (valid shape, corrupted signature): ~203k i/s (4.9 μs), 9 obj/call — '
                  strong { '6× slower than garbage' }
                  plain '. A near-miss forgery pays the full constant-time HMAC compare of the whole '
                  plain 'digest; garbage never gets there. That gap is the security model working as '
                  plain 'designed (no early-exit oracle on the signature).'
                end
                li do
                  strong { 'valid, state-backed' }
                  plain ' ('
                  code { '{c, s}' }
                  plain '): ~136k i/s (7.4 μs), 20 obj/call.'
                end
                li do
                  strong { 'valid, record-backed' }
                  plain ' ('
                  code { '{c, gid}' }
                  plain '): ~147k i/s (6.8 μs), 20 obj/call. (The GlobalID re-find + DB load happens '
                  plain 'downstream, in the action — not in verify.)'
                end
              end
              h3 { 'sign — per component, and at collection scale' }
              ul do
                li do
                  code { 'sign' }
                  plain ' ×1 (state or record): ~155k i/s (6.5 μs), 12 obj/call.'
                end
                li do
                  code { 'sign' }
                  plain ' ×100 — '
                  strong { 'the collection cost' }
                  plain ' (rendering a 100-row reactive collection signs once per row): ~1.6k i/s '
                  plain '(610 μs), 1200 obj/call. It scales linearly, as expected — the HMAC is '
                  plain 'unavoidable and there is no shared work across rows to hoist.'
                end
              end
              h3 { 'Digest / serializer: measured, and the question is closed' }
              p do
                plain 'The default verifier uses whatever '
                code { 'Rails.application.message_verifier' }
                plain ' hands back — SHA1 with the JSON-with-Marshal-fallback serializer. The bench '
                plain 'compares that against explicitly-built verifiers on the same secret with SHA256 '
                plain 'and/or a strict JSON serializer, for both verify and sign. '
                strong { 'Every variant falls within measurement noise' }
                plain ' — the differences reorder run-to-run and benchmark-ips reports them as '
                em { '"difference falls within error"' }
                plain '. The HMAC over a ~120-byte payload is not where the time goes, and the '
                plain 'serializer choice does not move it either.'
              end
              DocsUI::Callout(:note) do
                plain 'Verdict: verify is not a bottleneck (a garbage flood is ~1.2M i/s, and even a ' \
                      'valid verify is ~7 μs against a full action that is ~600 μs), and no ' \
                      'digest/serializer configuration wins measurably — so phlex-reactive ships no ' \
                      'opt-in recipe and keeps the app default. If your own profile ever shows verify ' \
                      'as hot, the setter is there — '
                code { 'Phlex::Reactive.verifier = ActiveSupport::MessageVerifier.new(secret, digest: "SHA256")' }
                plain ' — but the measurement says you will not need it. The question is closed until ' \
                      'the numbers say otherwise.'
              end
            end
          end
        end

        def deferred_segments
          DocsUI::Section('Deferred segments (reply.defer) — a latency shape, not a throughput win') do
            DocsUI::Prose() do
              p do
                code { 'reply.defer' }
                plain ' (#165) moves an expensive reply segment OFF the actor\'s critical path. Be precise ' \
                      'about what that buys: the actor\'s reply latency improves by roughly the deferred ' \
                      'segment\'s render cost, while time-to-full-content gets slightly WORSE (one extra ' \
                      'hop). The cost moves; it never disappears. The request-level A/B spec ('
                code { 'spec/requests/deferred_latency_spec.rb' }
                plain ') pins exactly that: with a 120 ms segment, the sync reply pays ≥ 120 ms, the ' \
                      'deferred reply dodges it, and the deferred fetch pays it instead.'
              end
              p do
                plain 'The machinery itself stays off the hot paths — the same-machine, same-checkout ' \
                      'before/after against main held '
                code { 'to_stream_replace' }
                plain ' at 14.4k → 14.2k i/s (within ±3.7% noise) and the identity token at ' \
                      '199.9k → 196.7k i/s (state-backed), allocations byte-identical. Per deferred ' \
                      'segment the reply pays one purpose-scoped '
                code { 'sign_defer' }
                plain ' (~120k i/s) and the directive build (~11 μs, 0 retained); the defer endpoint ' \
                      'pays one '
                code { 'verify_defer' }
                plain ' (~99k i/s). '
                code { 'benchmark/micro/defer_token.rb' }
                plain ' isolates all three.'
              end
              DocsUI::Callout(:warning) do
                plain 'Profile FIRST. An app-side N+1 or a missing eager-load looks exactly like ' \
                      'framework lag — the feature\'s own origin story was a scoreboard that "felt slow" ' \
                      'per keystroke and turned out to be 2+N queries fixed by one eager load. Make the ' \
                      'synchronous path cheap before making it async; defer only a segment that is ' \
                      'GENUINELY expensive.'
              end
            end
          end
        end

        def cached_fragments
          DocsUI::Section('Cached fragments (reactive_lazy cache:) — the request that never happens') do
            md <<~MD
              A lazy fragment that is the same for a viewer on every page was fetched
              and rendered once **per page view**. `reactive_lazy cache: { max_age: }`
              (#277) makes that render a privately cacheable GET, so a repeat view
              costs neither a network request nor the render. This is a request-level win,
              and the only one on this page that removes server work outright rather
              than moving or shrinking it — but only for the hits: the first view of
              each (viewer, version) still pays the full render.

              | Page view | Without `cache:` | With `cache:` + `reactive_cache_viewer` |
              |---|---|---|
              | first | 1 request, 1 render | 1 request, 1 render |
              | later, within `max_age` | 1 request, 1 render each | 0 requests, 0 renders |
              | after `max_age` | 1 request, 1 render | 1 conditional request, 1 render, `304` when the body is unchanged |

              Without `reactive_cache_viewer` the reply varies on the cookie, and
              Rails' cookie session store changes the cookie on every response — so
              the reuse is limited to one page (a refresh morph). Declare the viewer
              to reuse across page views. See
              [Deferred rendering](/docs/deferred-rendering).

              The shell costs a few microseconds more than the one it replaces: it
              signs a fragment id where the plain shell signs a defer token, plus one
              keyed digest for a declared viewer; an `on:` + `cache:` shell signs the
              identity token for its trigger as well. Once per page render, same
              machine, `benchmark/micro/fragment.rb`:

              | Per call | Throughput | Allocations |
              |---|---|---|
              | `sign_fragment` | ~195k i/s (5.1 μs) | 13 objects |
              | `verify_fragment` (once per origin hit) | ~145k i/s (6.9 μs) | 24 objects |
              | `sign_defer` (the plain shell's token) | ~133k i/s (7.5 μs) | 30 objects |
              | plain lazy shell render | ~83k i/s (12.0 μs) | 77 objects |
              | cached shell render (URL + viewer) | ~63k i/s (16.0 μs) | 50 objects |
              | `on:` shell render | ~71k i/s (14.2 μs) | 40 objects |
              | `on:` + `cache:` shell render | ~40k i/s (24.8 μs) | 64 objects |

              So `cache:` adds roughly 4 μs to a plain lazy shell and 10 μs to an
              `on:` shell — against the request and render it removes on every
              later view. The existing shells are untouched: against `main`, the
              plain lazy shell and the `on:` shell allocate the same 77 and 40
              objects, and `reactive_token` the same 18.
            MD
          end
        end

        def loading_the_client
          DocsUI::Section('Loading the client lazily') do
            DocsUI::Prose() do
              p do
                plain 'An app that keeps light pages light loads its Stimulus controllers on demand '
                plain '(stimulus-loading, a '
                code { 'preload: false' }
                plain ' pin). The reactive controller can load that way too, as long as '
                code { 'phlex/reactive/early' }
                plain ' is imported eagerly (issue #273). It is under 1.5 KB gzipped (a test asserts '
                plain 'it) and has no Stimulus import. Until a root connects, it queues the trigger events '
                plain 'that reach it and stops their native default where the controller would; the '
                plain 'controller replays them when it connects. Without it, a click in the load window '
                plain 'is lost, so the only safe choice used to be loading the full client on every page '
                plain 'that might contain a root.'
              end
              p do
                plain 'Each root marks the moment with '
                code { 'data-reactive-connected' }
                plain ' and a bubbling '
                code { 'reactive:connect' }
                plain ' event. Queued triggers older than '
                code { 'Phlex::Reactive.early_event_ttl_ms' }
                plain ' (10 s by default, read from '
                code { '<meta name="phlex-reactive-early-ttl">' }
                plain ') are dropped rather than fired out of nowhere.'
              end
            end
          end
        end

        def dormant_roots
          DocsUI::Section('Dormant roots') do
            DocsUI::Prose() do
              p do
                plain 'Loading the controller lazily only helps on pages with no reactive root. One root in '
                plain 'a shared layout (a closed dialog, a collapsed panel, a menu that loads its items on '
                plain 'open) puts the client back on every page, because a root renders '
                code { 'data-controller="reactive"' }
                plain ' and that is what makes Stimulus load and connect it. Measured on such a page '
                plain '(issue #274), with the controller pinned '
                code { 'preload: false' }
                plain ' and no other reactive root:'
              end
              ul do
                li { 'Without the dialog: 21 script modules on load, no reactive client fetched.' }
                li do
                  plain 'With the dialog, never opened: 24 script modules, and the client fetched: '
                  plain '68,492 B minified, 20,009 B gzipped, 17,623 B brotli.'
                end
                li do
                  plain 'The dialog was reactive so that its list could load on open, which took about '
                  plain '0.1–0.25 KB (gzipped) of inline markup out of each page. Loading the client for it '
                  plain 'cost roughly a hundred times that in JavaScript.'
                end
              end
              p do
                plain 'A '
                strong { 'dormant' }
                plain ' root costs nothing until it is used. It renders '
                code { 'data-reactive-dormant="reactive"' }
                plain ' in place of the controller attribute, so nothing mounts and a lazily loaded '
                plain 'controller is not fetched. The first trigger that reaches it wakes it: '
                code { 'phlex/reactive/early' }
                plain ' moves the identifier into '
                code { 'data-controller' }
                plain ', Stimulus loads and connects the controller, and the trigger is replayed.'
              end
            end
            DocsUI::Code(<<~RUBY, lexer: :ruby, filename: 'app/components/items_panel.rb')
              class ItemsPanel < ApplicationComponent
                include Phlex::Reactive::Component

                reactive_dormant              # every root of this component, inherited
                action :load

                def view_template
                  div(**mix(reactive_root, on(:load, event: "panel:opened", once: true))) { … }
                end
              end

              # Or one render at a time:
              div(**reactive_root(dormant: true)) { … }
            RUBY
            DocsUI::Callout(:warning) do
              plain 'A dormant root needs '
              code { 'import "phlex/reactive/early"' }
              plain ' in your entry point. Without that module nothing wakes the root: a link or form '
              plain 'trigger does its native thing (the link navigates, the form posts), and a dormant '
              plain 'root nested inside an awake one hands its triggers to the outer component, which '
              plain 'runs its own action of that name or answers 403. '
              code { 'bin/rails phlex_reactive:doctor' }
              plain ' lists the dormant components and names the file it found the import in (an app '
              plain 'JavaScript entry, or an inline module script in a view or component). With more than '
              plain 'one import map, every map needs the '
              code { 'phlex/reactive/early' }
              plain ' pin: the doctor names each map without it. Set '
              code { 'Phlex::Reactive.importmaps = -> { { "landing" => landing_map } }' }
              plain ' to have it check maps other than '
              code { 'Rails.application.importmap' }
              plain '.'
            end
            DocsUI::Prose() do
              h3 { 'What renders awake' }
              p do
                plain "The actor's own reply renders a dormant root awake: the reply only exists because "
                plain "that page's controller is loaded, so a dormant replacement would cost one more "
                plain 'wake and save nothing. The same goes for a '
                code { 'reactive_lazy(on:)' }
                plain ' materialize and the defer endpoint. Every other render stays dormant: the page, a '
                code { 'broadcast_to' }
                plain ' (also one fired inside an action), a page refresh, a deferred render pushed over '
                plain 'a stream. If one of those lands on a root that is already awake, the root goes '
                plain 'back to sleep and the next trigger wakes it again; no trigger is lost.'
              end
              p do
                plain 'One case renders awake where you may not want it: a '
                code { 'to_stream_replace' }
                plain ' built inside an action and sent to other pages by hand. Use '
                code { 'broadcast_to' }
                plain ' for those.'
              end
              h3 { 'With reactive_lazy' }
              p do
                plain 'An event shell can be dormant: '
                code { 'reactive_lazy on: "panel:opened"' }
                plain ' plus '
                code { 'reactive_dormant' }
                plain ' gives "load this the first time it opens, and do not fetch the reactive controller '
                plain 'until then". '
                plain 'The event wakes the root and loads it in one request, and the content arrives awake. '
                code { 'on: :visible' }
                plain ' cannot be dormant, because its shell has no trigger to wake on; declaring both '
                plain 'raises. A plain '
                code { 'reactive_lazy' }
                plain ' shell always mounts, because it fetches on connect. On a lazy component, declare '
                code { 'reactive_dormant' }
                plain ' on the class: the framework renders the shell, so a per-render '
                code { 'reactive_root(dormant: true)' }
                plain ' in the template never reaches it.'
              end
              h3 { 'Limits' }
              ul do
                li do
                  plain 'Use it for a root whose only behaviour is its triggers. Anything the controller '
                  plain 'does at connect waits for the wake too: '
                  code { 'reactive_persist' }
                  plain ' restore, '
                  code { 'reactive_compute' }
                  plain ' seeding, show/filter sync, dirty tracking. The browser inspector ('
                  code { 'inspect.js' }
                  plain ') does not list a dormant root.'
                end
                li do
                  code { 'on' }
                  plain ' / '
                  code { 'on_client' }
                  plain ' triggers wake a root, a '
                  code { 'window:' }
                  plain ' hotkey pressed anywhere on the page included (issue #303). An '
                  code { 'outside:' }
                  plain ' trigger, and the feature actions (list navigation, tags, nested rows), do not.'
                end
                li do
                  plain 'When the root also lists a controller of your own, put it first: '
                  code { 'mix({ data: { controller: "dropdown" } }, reactive_root)' }
                  plain '. Waking appends '
                  code { 'reactive' }
                  plain ' to the list, so that order matches what an awake reply renders. In the other '
                  plain 'order, the first morph reply reorders the list and Stimulus reconnects both '
                  plain 'controllers once.'
                end
                li do
                  plain 'A dormant root nested inside an awake one belongs to the outer root until it '
                  plain 'wakes (its fields are collected with the outer root\'s actions).'
                end
                li do
                  plain 'Waking costs '
                  code { 'early.js' }
                  plain ' 53 bytes: 1,007 B → 1,060 B gzipped (bun, level 9). Recording hotkeys (issue #303) '
                  plain 'took it to 1,296 B; page-level shortcuts (issue #357) to 1,491 B, its test budget.'
                end
              end
            end
          end
        end

        def client_numbers
          DocsUI::Section('Client dispatch numbers') do
            DocsUI::Prose() do
              p do
                plain 'The client hot path — the JS that runs in the browser on every click and keystroke — '
                plain 'is benched off-browser with mitata + happy-dom ('
                code { 'rake bench:client' }
                plain '). The benched paths are '
                code { '#extractToken' }
                plain ' (regex-reading the next signed token out of the turbo-stream response body), '
                code { '#collectFields' }
                plain " (the one walk that auto-collects a root's named inputs into the action params, "
                plain 'scoped past nested reactive roots), and '
                code { 'recompute' }
                plain ' (the client-side data-binding compute), '
                code { 'runOps' }
                plain ' (a client-only binding record), and '
                code { 'connect()' }
                plain ' + '
                code { 'disconnect()' }
                plain ' over 2,000 roots (a lifecycle-cycle cost, not connect alone: what every root '
                plain 'pays once, and the one place a feature module adds work per root, issue #275), and '
                plain '1,000 debounced keystrokes on one field (each re-arms the timer the page-wide '
                plain 'pending-debounce count tracks, issue #475), and the listnav over 200 filtered '
                plain 'options: an Arrow key and a filter keystroke, plain and with '
                code { 'highlight: :first' }
                plain ' (issue #492). '
                plain 'All are driven through the '
                strong { "controller's public surface" }
                plain ' ('
                code { 'dispatch()' }
                plain ' / '
                code { 'recompute()' }
                plain ' / '
                code { 'connect()' }
                plain ' / '
                code { 'listnavNext()' }
                plain ') — no test-only export is added to the shipped controller.'
              end
              h3 { 'How to read these — two different kinds of number' }
              p do
                plain 'These are '
                strong { 'not all the same currency.' }
                plain ' Read them by what engine produced them:'
              end
              ul do
                li do
                  strong { 'engine-faithful' }
                  plain ' — '
                  code { '#extractToken' }
                  plain ' is a pure regex pass over a string. bun runs on JavaScriptCore, the same '
                  plain 'engine class a browser uses, so the regex numbers approximate real browser cost '
                  plain '(not identical, but the right order of magnitude).'
                end
                li do
                  strong { 'engine-relative' }
                  plain ' — '
                  code { '#collectFields' }
                  plain ' and '
                  code { 'recompute' }
                  plain ' walk a real DOM, provided by happy-dom (a JS DOM implementation, NOT a real '
                  plain "browser's C++ DOM). happy-dom's node/query costs differ from Blink/WebKit in "
                  plain 'absolute terms, so treat these as a '
                  strong { 'same-machine before/after baseline' }
                  plain ' — valid for measuring whether a change made THIS path faster or slower, not as '
                  plain 'an absolute "microseconds in Chrome" figure.'
                end
              end
              h3 { 'Representative baselines' }
              p do
                plain 'Measured on bun 1.3 (JavaScriptCore), Apple M2 Max. Your absolute numbers will '
                plain 'differ; capture your own before/after on one machine.'
              end
              ul do
                li do
                  strong { 'engine-faithful. ' }
                  code { '#extractToken' }
                  plain ' over a ~2KB single-component response: ~4.4 µs. Over a ~500KB 200-row reactive '
                  plain 'collection (the worst realistic scan — every row carries its own token, the '
                  plain "container's fresh token rides last): ~9 µs. For comparison, a full "
                  code { 'DOMParser' }
                  plain ' parse of that same 500KB body is ~4.3 ms — '
                  strong { '~450× slower' }
                  plain ': the targeted regex is why token extraction never parses the body into a document. '
                  plain 'The two per-id regexes are '
                  strong { 'memoized on the stable root id' }
                  plain ' (issue #118) — compiled once, reused across every response, rebuilt only if the id '
                  plain 'changes — but this was '
                  strong { 'measured, not assumed: ' }
                  plain 'extractToken is already ~0.25% of the '
                  code { 'DOMParser' }
                  plain ' ceiling, so removing two regex allocations per call is a correctness/cleanliness win '
                  plain 'that sits below the timing floor of the dispatch-driven bench. Not worth further optimization.'
                end
                li do
                  strong { 'engine-relative. ' }
                  code { '#collectFields' }
                  plain ' via a full dispatch over happy-dom: ~34 µs for a 5-field form, ~96 µs for a '
                  plain '60-field grid. Adding 2 nested server roots (a token each: the ownership filter, '
                  plain 'issue #15) adds ~4–7%; a shared field in each (issue #434) stays within noise of that. '
                  plain 'Tokenless client-only nested roots (not lazy or deferred shells) are transparent '
                  plain '(issue #410), so they take '
                  plain 'the fast path. The ownership check is hoisted to once per dispatch (issue #117): with '
                  plain 'no nested server root — the common case — the '
                  code { 'closest()' }
                  plain ' scope check per field is skipped entirely. '
                  code { 'collectFields' }
                  plain ' runs once per dispatch, so this is dominated by the dispatch overhead and the '
                  plain 'fast path does not move it out of noise.'
                end
                li do
                  strong { 'engine-relative. ' }
                  plain 'The listnav over 200 filtered options (issue #492): an Arrow key ~68 µs, a filter '
                  plain 'keystroke ~90 µs over happy-dom, up from ~63 µs and ~85 µs: the keypress now skips '
                  plain 'options under a hidden ancestor and clears the highlight from every option, and '
                  plain 'each keystroke probes once for a '
                  code { 'highlight: :first' }
                  plain ' input. With one, a keystroke also re-syncs the highlight (~180–200 µs, about one '
                  plain 'key move more). A plain filter root pays the same probe at connect: 2,000 of them '
                  plain 'connect and disconnect in ~59–78 ms, up from ~51–57 ms. Per-keystroke and per-root '
                  plain 'costs, method-level, measured on a loaded machine.'
                end
                li do
                  strong { 'engine-relative. ' }
                  plain 'A show pass over 200 options, half under a '
                  code { 'reactive_show' }
                  plain ' (issue #501): with a '
                  code { 'highlight: :first' }
                  plain ' input it now re-syncs the highlight, ~152 µs per change over happy-dom, up '
                  plain 'from ~79 µs: the listnav sync a filter keystroke also runs, on top of a show pass '
                  plain 'that is cheaper than a filter pass (the filter keystroke, ~190 µs, also matches '
                  plain 'and hides every option). A show root without one pays '
                  plain 'one probe per task: ~83 µs, up from ~78 µs, within noise on a loaded machine. '
                  plain 'Per-change, method-level.'
                end
                li do
                  strong { 'engine-relative. ' }
                  code { 'recompute' }
                  plain ' on a 30-input calculator (read every declared input, run the reducer, write '
                  plain 'one output): ~23 µs per keystroke over happy-dom, down from ~31 µs (~25%). This '
                  plain 'is where the issue #117 fast path pays off: the pre-#117 per-name '
                  code { 'querySelectorAll' }
                  plain ' + '
                  code { 'closest()' }
                  plain ' walk ran per input AND per output on every keystroke (~60 DOM queries on a '
                  plain '30-field calculator); the hoisted ownership probe plus a first-wins '
                  code { 'byName' }
                  plain ' memo collapses that to one query per distinct declared name, with the ownership '
                  plain 'decision made once. A per-keystroke (method-level) win, not a request-level one.'
                end
              end
              DocsUI::Callout(:note) do
                plain 'The '
                code { 'collectFields' }
                plain ' / '
                code { 'recompute' }
                plain " figures include the full dispatch() overhead around the walk (that's the price of "
                plain 'benching through the public surface instead of a private export). They are a '
                plain 'consistent baseline for a before/after, not the isolated cost of the walk alone.'
              end
              h3 { 'Connect and disconnect, in a real browser' }
              p do
                code { 'rake bench:browser' }
                plain ' runs the shipped minified client with the real Stimulus in headless Chromium: '
                plain 'the median of 15 insert+connect and disconnect runs for bare, dirty-guarded and '
                plain 'persisted roots at 500, 2,000 and 4,000 roots, the cost of doubling N, and a heap '
                plain 'soak (60 rounds of 500 roots mounted and unmounted, heap after a forced GC). Pass '
                plain 'another build\'s vendor directory to compare two clients: '
                code { 'bun run benchmark/browser/connect.mjs path/to/vendor' }
                plain '.'
              end
              p do
                plain 'Trust this one over the happy-dom connect bench. happy-dom showed a 5–10× connect '
                plain 'regression after the early-trigger work (#273) that was mostly its own attribute and '
                plain 'query cost (about 0.8 µs a root in Chromium), and it never showed the real problem: '
                plain 'each '
                code { 'warn_unsaved' }
                plain ' root added its own '
                code { 'window' }
                plain ' listener pair, and each persisted root its own '
                code { 'document' }
                plain ' listener. A browser scans a target\'s listeners on every add and remove, so connecting '
                plain 'N such forms was quadratic. One shared listener per window or document now serves them '
                plain 'all: 4,000 guarded roots connect in ~227 ms instead of ~306 ms, 4,000 persisted roots in '
                plain '~230 ms instead of ~280 ms.'
              end
              p do
                plain 'The bench also runs the same markup under a no-op Stimulus controller (the '
                code { 'control' }
                plain ' rows) and prints the runtime\'s own cost per root as the difference: about 10–16 µs '
                plain 'at connect and 1–3 µs at disconnect, flat across 500 to 4,000 roots. Doubling N still '
                plain 'costs more than 2× in every row, the control included (~3×): that curve is Stimulus '
                plain 'and Chromium, not the runtime. The heap stays flat.'
              end
              h3 { 'Payload size (what the browser downloads)' }
              p do
                plain 'The client runtime is auto-pinned and preloaded on every page, so its transfer size '
                plain 'is a real cost. The authored source is comment-dense on purpose (the source IS the '
                plain "documentation, and the JS suite imports it), so the gem doesn't ship it to browsers — "
                plain 'it ships a '
                strong { 'prebuilt minified twin' }
                plain ' of each module ('
                code { 'rake build:js' }
                plain ', bun) with a linked sourcemap. The engine pins the '
                code { '.min.js' }
                plain '; devtools resolves the '
                code { '.map' }
                plain ' back to the readable source on demand.'
              end
              ul do
                li do
                  code { 'reactive_controller' }
                  plain ' (the default client: the runtime and every feature module in one file): 399 KB '
                  plain 'of source → '
                  strong { '82 KB' }
                  plain ' minified (−79%). Gzipped, the source would be 125 KB; the minified file is '
                  strong { '24.9 KB' }
                  plain ' (−80%).'
                end
                li do
                  code { 'confirm.js' }
                  plain ' + '
                  code { 'compute.js' }
                  plain ' + '
                  code { 'confirm_predicate.js' }
                  plain ': 18 KB → 2.4 KB minified combined (the three override seams).'
                end
              end
              p do
                plain 'The bun minifier output is '
                strong { 'deterministic' }
                plain ' (byte-identical across bun patch releases), so the '
                code { '.min.js' }
                plain '/'
                code { '.min.js.map' }
                plain ' are committed and shipped in the gem — consumers need no bun — and CI ('
                code { 'rake build:js_check' }
                plain ') rebuilds and fails if a source edit landed without a rebuild. The system suite '
                plain 'runs the vendored minified build in a real browser under both Puma and Falcon, so '
                plain 'the code that ships is the code that is proven.'
              end
            end
          end
        end

        def what_loads_when
          DocsUI::Section('What loads when: the default client and the split client') do
            DocsUI::Prose() do
              p do
                plain 'The client ships as two entries built from the same source (issue #275). An app '
                plain 'imports one of them, never both.'
              end
              ul do
                li do
                  code { 'phlex/reactive/reactive_controller' }
                  plain ' is the default: one file with the whole client in it. Everything is there when '
                  plain 'the file has loaded, and nothing is fetched later.'
                end
                li do
                  code { 'phlex/reactive/core' }
                  plain ' is opt-in: the controller without its feature modules. It imports a feature the '
                  plain 'first time a root on the page needs it.'
                end
              end
              p do
                plain 'Size is one side of the choice; the other is '
                strong { 'when' }
                plain ' each part arrives. Gzipped sizes, as '
                code { 'spec/javascript/bundle_budget.test.js' }
                plain ' measures and holds them:'
              end
            end
            DocsUI::Table(['Module', 'Gzipped', 'Default client', 'Split client'],
                          [
                            [[:code, 'phlex/reactive/reactive_controller'], '39.5 KB',
                             'When your controllers load (or at the first trigger, for a page whose only roots are dormant).',
                             'Never.'],
                            [[:code, 'phlex/reactive/core'], '17.9 KB',
                             'Never: it is inside the one file.',
                             'When your controllers load (or at the first trigger, for a page whose only roots are dormant).'],
                            [[:code, 'phlex/reactive/features/persist'], '3.3 KB',
                             'Inside the one file.',
                             [:md, 'When the first root that declares `reactive_persist` connects, or a `persist_state` / ' \
                                   '`persist_clear` op runs.']],
                            [[:code, 'phlex/reactive/features/defer'], '3.0 KB',
                             'Inside the one file.',
                             [:md, 'When the first `reactive_lazy` shell connects, a morph turns a root into one, or a ' \
                                   '`reply.defer` arrives.']],
                            [[:code, 'phlex/reactive/features/form'], '1.3 KB',
                             'Inside the one file.',
                             [:md, 'When the first root that tracks dirty fields (`track_dirty:`, `warn_unsaved:`) or ' \
                                   'holds a `paste_into` trigger connects.']],
                            [[:code, 'phlex/reactive/features/effects'], '1.7 KB',
                             'Inside the one file.',
                             [:md, 'When the first root that declares an effect connects, or when the first stream ' \
                                   'that needs it arrives: one with an effect, or with a `dismiss_after:` flash.']],
                            [[:code, 'phlex/reactive/features/bindings'], '8.4 KB',
                             'Inside the one file.',
                             [:md, 'When the first root with a `reactive_show` / show targets / ' \
                                   '`reactive_on_complete` / `reactive_filter` / `reactive_tags` / `reactive_editable` / ' \
                                   '`reactive_css_vars` / nested-rows binding, or a conditional `confirm:`, connects.']],
                            [[:code, 'phlex/reactive/features/compute'], '2.1 KB',
                             'Inside the one file.',
                             [:md, 'When the first `reactive_compute` root connects. Its outputs show the ' \
                                   'server\'s values until then: about 20–25 ms with the module served from ' \
                                   'the same host (measured in the browser suite), one request on a real network.']],
                            [[:code, 'phlex/reactive/features/sortable'], '3.2 KB',
                             'Inside the one file.',
                             [:md, 'When the first root that is, or holds, a `reactive_sortable` or ' \
                                   '`reactive_sortable_source` list connects.']],
                            [[:code, 'phlex/reactive/features/drag'], '3.6 KB',
                             'Inside the one file.',
                             [:md, 'When the first root that is, or holds, a `reactive_frame`, `reactive_box` or ' \
                                   '`reactive_point` connects.']],
                            [[:code, 'phlex/reactive/features/presence'], '1.4 KB',
                             'Inside the one file.',
                             [:md, 'When the first `reactive_presence` root connects.']],
                            [[:code, 'phlex/reactive/features/countdown'], '1.0 KB',
                             'Inside the one file.',
                             [:md, 'When the first root that is, or holds, a `reactive_countdown` connects.']],
                            [[:code, 'phlex/reactive/features/hints'], '1.0 KB',
                             'Inside the one file.',
                             [:md, 'When the first root whose trigger declares `optimistic:` or `busy:` ' \
                                   'connects; a click before that waits for it.']],
                            [[:code, 'phlex/reactive/features/devtools'], '1.6 KB',
                             'Inside the one file.',
                             [:md, 'With the core (effectively eager) on a page that carries the ' \
                                   '`phlex-reactive-env` development meta or while a latency delay is stored; ' \
                                   'at connect for a root in debug mode; otherwise the first time a verbose root ' \
                                   'has something to warn about. In production with none of these, never.']],
                            [[:code, 'phlex/reactive/early'], '1.6 KB',
                             'On every page, if you import it.',
                             'The same.']
                          ])
            DocsUI::Prose() do
              p do
                plain 'A page that uses none of these features downloads 21.7 KB less with the split '
                plain 'client. A page that uses every one of them downloads 8.8 KB more, in thirteen requests '
                plain 'instead of one. This is the whole split: everything that can leave the core has. '
                plain 'The maintainer\'s target for the core was 10,240 B; the honest moves leave it at '
                plain '18,300 B, which the budget test holds as its ratchet (and prints the target against).'
              end
              p do
                plain 'The default file is laid out for gzip (issue #310). Gzip only matches text within '
                plain '32 KB, and the bundler places the features ahead of the runtime in import order, so '
                plain 'the order is the one that puts the features repeating the runtime closest to it: '
                plain 'about 450 B less than the connect order. With the features\' per-root records '
                plain 'rewritten as closures (a property name is the one thing a minifier never renames), '
                plain 'the default file went from 25,933 B to 24,925 B. The target is 22,700 B (the file '
                plain 'before the split, plus a loader\'s worth); the features added since, bulk selection '
                plain 'alone about 800 B, keep it out of reach without changing behaviour.'
              end
              p do
                plain 'Two things are not feature modules, in either client. The offline hook ('
                code { 'data-reactive-offline' }
                plain ' on '
                code { '<html>' }
                plain ') and the offline fallback flash stay in the core: they are needed exactly when '
                plain 'the network is gone, which is when a module cannot be fetched.'
              end
              h3 { 'What the split client makes you wait for' }
              p do
                plain 'With the default client a feature is simply there when a root connects. With the '
                plain 'split client the first root of a page load that needs a feature waits for one small '
                plain 'request. The module is cached afterwards, and on a Turbo visit it is already loaded, '
                plain 'so later roots do not wait. These behaviours exist '
                strong { 'only' }
                plain ' in that window, and only with the split client:'
              end
              ul do
                li do
                  plain 'A draft is restored a moment after the root connects, not inside the connect. '
                  plain 'Until then the form shows what the server rendered.'
                end
                li do
                  plain 'An action fired in the window waits for the restore, then posts the restored '
                  plain 'values. If the module is slower than the feature timeout (10 s), fails to load, '
                  plain 'or the root leaves the page first, the action goes out with the values on the page.'
                end
                li do
                  plain 'What the user changes in the window is kept, and drafted when the module arrives, '
                  plain 'also when they leave the page before it does.'
                end
                li do
                  plain 'A lazy shell shows its placeholder a little longer; an '
                  code { 'on:' }
                  plain ' event in the window loads the shell once the module is there.'
                end
                li do
                  plain 'A stream that brings the page\'s first effect or dismissing flash (a broadcast, '
                  plain 'an action\'s reply) is rendered when the effects module has arrived, so that very '
                  plain 'stream is animated and its flash is dismissed on time: '
                  code { 'dismiss_after:' }
                  plain ' counts from the render. Every stream that arrives while it waits renders after '
                  plain 'it, in order. The wait is capped at one second; after that the streams render '
                  plain 'without the effect, and a flash they brought is dismissed counting from the '
                  plain 'module\'s arrival. A root that declares an effect loads the module when it '
                  plain 'connects, so this happens only on a page where no root does.'
                end
                li do
                  plain 'A dirty-tracked form counts an edit made in the window when the module arrives. '
                  code { 'warn_unsaved:' }
                  plain ' does not prompt for a navigation in the window itself; preload the form module '
                  plain 'on a page where that matters.'
                end
                li do
                  plain 'A form\'s bindings ('
                  code { 'reactive_show' }
                  plain ', '
                  code { 'reactive_filter' }
                  plain ', the tag chips, the nested-row JSON field) and a '
                  code { 'reactive_compute' }
                  plain ' root show what the server rendered until their module arrives, then seed from '
                  plain 'the fields as the user left them: a choice made in the window is kept and '
                  plain 'reflected, an edit is recomputed from the typed value, never overwritten. Both '
                  plain 'hold the root\'s requests until the module is here (the JSON-mode rows and the '
                  plain 'computed outputs are fields a request collects). Preload the module on a page '
                  plain 'where the first paint must already reflect them.'
                end
                li do
                  plain 'A trigger with an '
                  code { 'optimistic:' }
                  plain ' or '
                  code { 'busy:' }
                  plain ' hint: its request waits for the hints module (at most the feature timeout); '
                  plain 'the hint applies if the module arrives in time, and after a timeout or a failed '
                  plain 'load the request goes out once without it. The busy markers are on from '
                  plain 'the click; a failure after a late apply still reverts the optimistic hint. A root '
                  plain 'whose triggers declare a hint loads the module at connect, so this is the first '
                  plain 'click of a page\'s first root at most.'
                end
                li do
                  plain 'The latency simulator delays a request from the first one on: the request waits '
                  plain 'for the module. A zero-target warning or a debug trace is logged once the '
                  plain 'devtools module is here.'
                end
                li do
                  plain 'A module that cannot be imported leaves its feature off for that page load: one '
                  plain 'console error, '
                  code { 'data-reactive-error="feature"' }
                  plain ' on the root, and a '
                  code { 'reactive:error' }
                  plain ' event.'
                end
              end
              h3 { 'Taking the small core without the network wait' }
              p do
                plain 'Preload the features you know a page uses:'
              end
            end
            DocsUI::Code(<<~RUBY, lexer: :ruby, filename: 'config/importmap.rb')
              # after the engine's own pins
              pin "phlex/reactive/core", to: "phlex/reactive/core.min.js", preload: true
              pin "phlex/reactive/features/persist", to: "phlex/reactive/features/persist.min.js", preload: true
              pin "phlex/reactive/features/form", to: "phlex/reactive/features/form.min.js", preload: true # the unsaved guard a task after connect
              pin "phlex/reactive/features/bindings", to: "phlex/reactive/features/bindings.min.js", preload: true # show/filter/tags a task after connect
              pin "phlex/reactive/features/compute", to: "phlex/reactive/features/compute.min.js", preload: true # computed fields a task after connect
            RUBY
            DocsUI::Prose() do
              p do
                plain 'That preloads the module on every page. To preload it only where it is used, render '
                code { '<link rel="modulepreload">' }
                plain ' for it on those pages. The module is then already loaded, so there is no network '
                plain 'wait — but a preloaded module still arrives through '
                code { 'import()' }
                plain ', which resolves in a later task: the feature connects in the task '
                strong { 'after' }
                code { ' connect()' }
                plain ', not inside it (measured: with '
                code { 'modulepreload' }
                plain ' the compute seed lands 29–51 ms after '
                code { 'reactive:connect' }
                plain ' on localhost), '
                code { 'featuresReady' }
                plain ' is pending for that moment, and the first root\'s request gate applies to it. '
                plain 'The default bundle is the only way to get connect-time seeds.'
              end
              h3 { 'Verified on' }
              p do
                plain 'Chromium (the browser suite, under Puma and Falcon). Not run: Firefox or WebKit; a real '
                plain 'importmap-rails app with Propshaft digests on the default entry (the docs site is one, '
                plain 'and its suite passes, but its network requests were not inspected); the per-root '
                code { 'connect()' }
                plain ' bench on a quiet machine.'
              end
              h3 { 'With dormant roots and early capture' }
              ul do
                li do
                  strong { 'Default client, lazily loaded, dormant root: ' }
                  plain 'nothing reactive is fetched until the first trigger. '
                  code { 'phlex/reactive/early' }
                  plain ' wakes the root, the one file loads, and the trigger is replayed with every '
                  plain 'feature already in place.'
                end
                li do
                  strong { 'Split client, lazily loaded, dormant root: ' }
                  plain 'the same, in two steps. The core loads and the trigger is replayed; if the root '
                  plain 'needs a feature, that is one more request, and the replayed trigger waits for it '
                  plain 'where it has to (a draft-keeping root\'s action, a lazy shell\'s load).'
                end
                li do
                  strong { 'Hotkeys, in both: ' }
                  code { 'phlex/reactive/early' }
                  plain ' records a '
                  code { 'window:' }
                  plain ' trigger (issue #303), which is how a hotkey is usually bound: a hotkey pressed '
                  plain 'before the controller connects wakes a dormant root and is replayed, if the '
                  plain 'controller connects within 1.5 s of the keypress (or the early-event TTL, if that is '
                  plain 'shorter). It is never prevented, so a '
                  plain 'browser shortcut on the same key still fires. An '
                  code { 'outside:' }
                  plain ' trigger is not recorded.'
                end
              end
            end
          end
        end

        def ci
          DocsUI::Section('CI') do
            DocsUI::Prose() do
              p do
                plain 'The '
                code { 'bench' }
                plain ' job in '
                code { '.github/workflows/main.yml' }
                plain ' runs the micro suite and the request bench on every PR and uploads the report as '
                plain 'the '
                code { 'benchmarks' }
                plain ' artifact. It is run-and-report, never a hard fail — it surfaces trends, it does not '
                plain "gate merges on a flaky threshold. Download the artifact from the PR's checks tab to "
                plain 'see the numbers for that branch.'
              end
            end
          end
        end

        def every_change
          DocsUI::Section('Performance is part of every change') do
            DocsUI::Prose() do
              p do
                plain 'See '
                a(href: 'https://github.com/zoolutions/phlex-reactive/blob/main/AGENTS.md') do
                  plain 'AGENTS.md (Performance)'
                end
                plain ': any change to a hot path ships with a bench, the README/CHANGELOG/docs are updated, '
                plain 'and the JS vendored copy is re-synced. Run '
                code { '/ruby-gem:perf' }
                plain ' to benchmark the current branch and get a written before/after.'
              end
            end
          end
        end

        def adding_a_benchmark
          DocsUI::Section('Adding a benchmark') do
            DocsUI::Prose() do
              p do
                plain 'A new hot path gets a new '
                code { 'benchmark/micro/<name>.rb' }
                plain '. Use the shared harness:'
              end
            end
            DocsUI::Code(<<~RUBY, lexer: :ruby, filename: 'benchmark/micro/my_hot_path.rb')
              require_relative "../support/boot"   # boots the dummy app + schema

              BenchSupport.header("my hot path")
              BenchSupport.ips { |x| x.report("thing") { thing_under_test } }
              BenchSupport.allocations("thing") { thing_under_test }
            RUBY
            DocsUI::Prose() do
              p do
                code { 'rake bench:micro' }
                plain ' picks it up automatically (it globs '
                code { 'benchmark/micro/*.rb' }
                plain ').'
              end
              p do
                plain 'A new '
                strong { 'client' }
                plain ' hot path gets a '
                code { 'benchmark/client/<name>.bench.js' }
                plain ' that registers its benches with mitata and is imported by '
                code { 'benchmark/client/index.bench.js' }
                plain '. Drive the controller through its public methods (as '
                code { 'benchmark/client/support/harness.js' }
                plain ' does) — never add a test-only export to the shipped controller, which would trip '
                plain 'the vendored-client re-sync rule.'
              end
            end
          end
        end
      end
    end
  end
end
