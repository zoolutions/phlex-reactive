# Changelog

All notable changes to this project are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project
adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- **`Phlex::Reactive::RoutesBeforeRender`: route helpers before render (#507).** A
  component's `*_path`, `*_url` and `url_for` raised `HelpersCalledBeforeRenderError`
  in an action, because phlex-rails hands out the view context only during a
  render; the README's own `reply.redirect(article_url(@article))` needed it.
  Include this module and, while phlex-reactive handles a request, route helpers
  answer before render with the acting request's protocol, host and port. Any
  other view helper still raises. `run_reactive` sets the same request settings.
- **`Phlex::Reactive.actor_request?` (#507).** Whether phlex-reactive is handling a
  request on this fiber: an action, a defer, a lazy load or a fragment.

## [1.0.0] - 2026-12-11

The 1.0 release: 1.0.0.rc1 plus `on_client(..., except_submitter:)`.

### Added

- **`on_client(..., except_submitter: "<selector>")` (#504).** Skips the
  binding for a submit whose button matches the selector: Turbo's
  `event.detail.formSubmission.submitter` on `turbo:submit-start`/`-end`, a
  native submit's `event.submitter`. A form bound with
  `detail: { success: true }, except_submitter: "[formaction]"` clears its
  selection after its own submit and keeps it after a second button posts the
  same fields to its own `formaction`. A submit without a submitter never
  matches, so the ops run; a skip is a complete no-op, before connect too
  (`phlex/reactive/early` neither prevents nor queues it). A selector that does
  not parse skips the binding (warned under `verbose_errors`). An empty or
  non-String value, `once:`, and any event but `submit` or a namespaced custom
  event (a `click` has no submitter) raise at render. Records without the key
  are unchanged.

## [1.0.0.rc1] - 2026-12-03

The first release candidate for 1.0. The code is the same as 0.19.5. It
supports Phlex 2 and Phlex 3 (phlex-rails 3.0.0.beta2 or later, Rails 8.0+),
and CI runs both.

## [0.19.5] - 2026-12-03

### Added

- **`js.listnav_reset(to = :root)` (#501).** Starts a `reactive_listnav` over
  with the query as it is, for a list that re-opens (a `<dialog>`) on its
  first option when `set_value` fired no `input` because the query was
  already empty: a `highlight: :first` listnav highlights its first navigable
  option, every other option's client-written `aria-selected` goes, the
  input's `aria-activedescendant` names the new one, and the list scrolls back
  to the top. A plain listnav only clears its highlight; a `focus: true` one is
  left alone. It takes the trigger or a container (the root by default: every
  listnav trigger it owns, a nested root's excluded). Actor-only like focus:
  `broadcast_to(js:)` refuses it.

### Changed

- **A listnav sync that moves the highlight to the first option scrolls its
  list to the top (#501).** A new query or a hidden group that sends the
  `highlight: :first` highlight back to the first option resets the scroll
  boxes between the option and the input, so the option (and a heading above
  it) shows. A box holding the input, the root and the page are never
  scrolled; a first highlight (connect, a re-rendered list) does not scroll.
- **Typing into a `highlight: :first` listnav inside a `reactive_show` root
  moves the highlight at once (#501).** Without a `reactive_filter` the
  keystroke's show pass now re-syncs, so a changed query puts the highlight
  back on the first option before a server search answers, instead of at the
  morph.
- **perf: a `reactive_show` pass asks the listnav to re-sync (#501).** A show
  root with no `highlight: :first` input pays one probe per task (~4 µs,
  within noise at 200 options); one with such an input now runs the sync the
  filter pass runs (a show pass over 200 options: 79 → 152 µs in happy-dom,
  `rake bench:client`'s new show-pass row).

### Fixed

- **`reactive_listnav(highlight: :first)` re-syncs after a show pass (#501).**
  A `reactive_show` that hid the highlighted option's group left the highlight
  (and `aria-selected`, and the input's `aria-activedescendant`) on the hidden
  option, and one that revealed the only navigable options highlighted none.
  The pass now re-syncs like a filter pass, and so does a
  `reactive_show_targets` target that flips inside another root.

## [0.19.4] - 2026-12-02

### Added

- **`reactive_listnav(highlight: :first)` (#492).** The first navigable option
  stays highlighted whenever none is — at connect, after a `reactive_filter`
  pass, after a morph or a stream into the root — so "type, Enter" opens the
  top match. A highlight moved with the arrows survives while its option is
  visible; a changed query, or a morph that re-renders the options, puts it
  back on the first. Home/End move it while the query is empty
  (`ctrl+Home`/`ctrl+End` always), `meta`/`ctrl`+Enter clicks the option with
  that modifier held (a link opens as a modified click does), and Escape is
  not bound. The highlight is announced: the option gets `aria-selected="true"`
  (one it already carries from the server is left alone) and the input's
  `aria-activedescendant` names its id (generated when missing). Combining it
  with `focus: true`, or any other value, raises. Without it the markup and
  the ARIA are unchanged.

### Changed

- **perf: the listnav keypress and the filter keystroke cost a little more
  (#492).** Skipping options under a hidden ancestor, clearing the highlight
  from every option, and probing for a `highlight: :first` input add ~5 µs to
  an Arrow key and a keystroke over 200 options, and ~2–10 µs to a filter
  root's connect (happy-dom, `rake bench:client`, which gains a listnav bench
  and a filter-root connect shape). See the performance page.

### Fixed

- **Listnav skips options under a hidden ancestor (#492).** An option counts
  only when no ancestor up to the root is `hidden`, so the arrows no longer
  walk into, and Enter no longer activates, an option in a group a
  `reactive_show` hid.
- **A stream into a client-only root re-runs its client bindings (#492).** A
  root without a token had no listener for a stream rendered into it, so its
  `reactive_filter`, show bindings and listnav highlight went stale until the
  next morph or keystroke.
- **Listnav ignores a key an IME is composing with (#492).** Its Enter commits
  the composition; it no longer picks an option or adds a tag.
- **One listnav highlight at a time (#492).** Moving the highlight clears it
  from every option the selector matches, so an option highlighted, hidden
  and shown again no longer comes back as a second highlight. Under
  `highlight: :first` a tag picked without a `reactive_filter` moves the
  highlight on too.

## [0.19.3] - 2026-12-02

### Added

- **Key sequences on `shortcut:` (#491).** `shortcut: "g i"` (two or three
  space-separated strokes, each a chord: `"mod+k m"`) runs when the keys are
  pressed in order, each within `within:` ms of the one before
  (`shortcut: { keys: "g i", within: 1500 }`, default 1000), on `on(...)` and
  on `on_client` bound to a bare keydown (`:keydown` or `"keydown"`). Every stroke follows the shortcut rules: nothing
  while typing in a field unless `in_editable: true`, nothing after a key
  another handler prevented unless `handled: true`; only the completing stroke
  is prevented. One page-wide log of strokes serves every root and starts
  over after a completed sequence, on a Turbo render, on window blur and when
  focus moves into a field. Strokes pressed before the controller connects do
  not count. A fourth stroke, an unknown key in any stroke, `within:` on a
  single chord and `once:` raise at render. A single chord's markup is
  unchanged.

### Changed

- **Phlex 3.0.0.beta2.** The gem's own bundle tracks phlex and phlex-rails
  3.0.0.beta2, and an app opting into Phlex 3 asks for
  `gem "phlex-rails", "3.0.0.beta2"`. Beta2 registers phlex-rails' reload
  callbacks only where the app reloads (yippee-fun/phlex-rails#359), so the
  dummy app's production config no longer turns the Phlex compiler off: the
  Ractorize lane boots and runs `ractorize!` with components compiled.

### Fixed

- **`keydown.delete` / `keydown.backspace` on an element-bound binding (#491).**
  `on_client("keydown.backspace", …)` and `on(…, event: "keydown.backspace")`
  rendered a Stimulus key filter Stimulus's default key map lacks, so every
  keypress threw `contains unknown key filter: backspace`. They now render the
  bare event and the client matches the filter (modifiers included, and with
  `window: true` too, in any order or case: `"keydown.Backspace+Shift"`); any
  other key is a complete no-op, and `prevent: false` keeps Backspace's
  character removal. `phlex/reactive/early` matches it the same way before the
  controller connects, so typing in the field is never prevented. `once:` on
  such a binding, or a filter naming a second key or repeating a modifier,
  raises.
- **`on_client` on an event whose name has a dot (`"panel.opened"`) never ran
  (#491).** The client read the dot as a key filter on every event; like
  Stimulus, it now does so on `keydown`/`keyup`/`keypress` only.
- **Two click bindings on one element keep `type="button"` (#494).**
  `on(:action)` and `on_client(:click, …)` each force `type="button"`, and
  Phlex's `mix` joins two strings, so a button carrying both rendered
  `type="button button"`, which the browser treats as a submit button: a click
  before the controller connected submitted the surrounding form. The new
  `reactive_mix(*hashes)` combines binding hashes the way `mix` does but keeps
  one `type`: `button(**reactive_mix(on(:bump), on_client(:click, js.toggle("#panel"))))`.
  It also covers one click binding plus an explicit `type: "button"`.
  `class`, `data-action` and the `on_client` records still join, a `type!:`
  override wins, a Symbol type keeps rendering with dashes, two different
  values raise under `Phlex::Reactive.verbose_errors` (with it off, the last
  value wins), and two `on(...)` hashes raise `ArgumentError` (one element
  carries one action param). The README and docs use `reactive_mix` wherever
  two binding hashes meet on one element; existing `mix` calls render as
  before.

## [0.19.2] - 2026-12-01

### Fixed

- **`js.focus` and `js.focus_first` act on the first match (#488).** The
  client focused every match in turn, so with several matches the last one
  kept focus (`focus_first`: the last match's first focusable descendant),
  although the doc promised the first. Both now act on the first match only,
  like `js.click`, on the client and in a reply's `js`. `js.blur` still acts
  on every match: focus inside any of them ends. A selector whose first match
  cannot take focus (a Rails `check_box`'s hidden twin, a hidden copy of a
  field, a `focus_first` container with nothing focusable inside) now focuses
  nothing where a later match used to win: name the element alone
  (`js.focus("#todo_done")`). `js.focus_first` no longer picks a hidden input
  or a disabled control either, even one with a `tabindex`: a form whose first
  field is its authenticity token now focuses its first real control instead
  of nothing.

## [0.19.1] - 2026-11-30

### Added

- **A click can wait for the page's pending debounced saves (#475).** A
  "Continue" beside debounced autosave fields used to race the last save: the
  click could reach the server first, and a submit that skips the blur (Enter
  in the field, a button that takes no focus, `requestSubmit()`) left the save
  in its timer. `reactive_await_settled` marks a form, its submit button or a
  link (every component has it; a plain Phlex view includes
  `Phlex::Reactive::AwaitSettled`), and `on(:advance, await_settled: true)` a
  reactive trigger. A marked submit or click made while a debounce is pending
  or a request is in flight is held: the client sends every pending debounce
  on the page at once, waits until the last reply is applied, then replays it
  (`requestSubmit(submitter)` through Turbo, or the link's click), following a
  re-rendered element only to its one exact stand-in (same tag, still marked,
  same action/method or href; the button by name, value, formaction and
  formmethod). Nothing is replayed after a failure in that wait (the failing
  root keeps its error marker), a page change, a newer held click, or a wait
  past twice the request timeout. With nothing pending the click is untouched. A marked link is never prefetched by
  Turbo. The client exports the pieces:
  `reactiveDebounceCount()` (with `<html data-reactive-debouncing>`),
  `flushReactiveDebounces()` and `reactiveSettled({ timeout })`. A pending
  debounce is counted apart from the activity count, so `reactive:idle` and
  `data-reactive-active` keep their meaning. `await_settled:` is a new reserved
  keyword on `on()`. The default bundle grows by 1,149 B gzip (the split core by 1,170 B).

- **Phlex 3 (phlex-rails 3).** The gemspec takes `phlex-rails >= 2.0, < 4`,
  and the gem's own bundle tracks Phlex 3.0.0.beta1. Bundler picks a
  prerelease only when asked, so an app opts in with
  `gem "phlex-rails", "3.0.0.beta1"`; Phlex 3 needs Rails 8.0 or later and
  Ruby 3.3 or later. Apps on Phlex 2 keep working, and CI runs both (the new
  `Ruby 4.0 / Phlex 2` job, `gemfiles/phlex2.gemfile`). On Phlex 3 a component
  that is not reactive renders inside a non-main Ractor (yippee-fun/phlex#1067),
  and the Ractor canary's render example passes. On Rails 8.1 a reactive root
  that carries a token (state or actions) still renders on the main Ractor
  only: it signs the token through `ActiveSupport::MessageVerifier`, which
  ActiveSupport 8.1 cannot use there. On Rails main, `Rails.application.ractorize!`
  makes the verifier shareable: with the unreleased fixes it waits on, the
  ractorize lane's bundle served `/counter` (a signed reactive root) from a
  non-main Ractor. The lane sends no action request, and the action endpoint
  stays main-Ractor only until Rails supports it (rails/rails#60049,
  rails/rails#60050, rails/rails#60051). `phlex_reactive:doctor` no longer lists Phlex rendering as a
  Ractor blocker on Phlex 3.

### Changed

- **The lockfiles move to Phlex 2.4.3 where they stay on Phlex 2** (`docs/`),
  which fixes four security advisories (Phlex 2.4.2). Phlex 2.4.2 and 3 escape
  `>` in attribute values as `&gt;` (`click-&gt;reactive#dispatch`). Browsers
  decode it, so Stimulus reads the same action.

### Fixed

- **A cacheable fragment adds `Vary: Cookie` once, in any case (#485).** A
  base controller that already varied on `cookie` (lowercase) got a second
  `Cookie` appended, and `Vary: *` became `*, Cookie`; both are now left as
  the app set them. The fragment specs no longer compare the whole `Vary`
  list, so Rails 8.1.4.1 appending `Accept, X-Requested-With` does not fail
  them.

## [0.19.0] - 2026-11-28

### Added

- **`action :name, transaction: false` runs one action without the endpoint's
  transaction (#481).** For an action that waits on something slow that is not
  the database (a remote HTTP API), which until now held a transaction and its
  connection open for the whole wait. `transaction:` defaults to `true`, takes
  only `true` or `false` (anything else raises `ArgumentError` at class load) and
  is inherited with the action; every other action keeps the transaction. Only
  the endpoint's own wrapper is skipped: an overridden `transaction_wrapper` is
  not called for the action, and a transaction opened further out is untouched.
  `verify_authorized` still raises after an action that never authorized, but
  the endpoint has nothing to roll back, so its writes stay (unless a
  transaction opened outside the endpoint rolls them back): authorize before any
  side effect. `around_action`, `reply.defer` and `reply.pending` behave as before;
  `run_reactive` honours the flag; the action inventory (`phlex_reactive:actions`,
  `find`, the MCP tools) shows it as `(no endpoint transaction)` /
  `transaction: false`.
  `Component::ActionDefinition` gains a `transaction` member that defaults to
  `true`, so existing `ActionDefinition.new(name:, params:, schema:)` callers
  keep working.

### Fixed

- **`run_reactive` scopes an authorization mark to the action (#481).** A
  `mark_authorized!` (or an intercepted authorization call) inside an action
  driven by the test helper stayed set on the thread, so a later example could
  see a stale mark. The driver now opens the same tracking window the endpoint
  does; it still does not run `verify_authorized` itself.

## [0.18.0] - 2026-11-16

### Added

- **`reactive_subscribe` catches up on a broadcast sent before its source
  connected (#478, pgbus).** On a durable stream the root carries the stream's
  watermark at render (`data-reactive-subscribe-since`, read as
  `pgbus_stream_from` reads it: one `MAX(msg_id)` query per render of a durable
  subscribing root), and the minted `<pgbus-stream-source>` opens with it as
  `since-id`. A broadcast sent between the render and the connection now
  arrives. Roots sharing a source take the lowest watermark, and a source minted
  again after a page render opens from its roots' watermarks then: it never
  skips a frame, but it may replay one a root already shows, so a `js:` or
  append frame can apply twice. A `data-turbo-permanent` subscribing root hits
  this on every Drive visit (its source is minted again each time, from the
  root's first render). Each time a
  root's source connects, the root gets `reactive:subscribed`
  (`detail: { connectionId, reconnect }`, not bubbling), so
  `on(:refresh, event: "reactive:subscribed")` refetches what an ephemeral
  stream cannot replay.

### Fixed

- **A `reactive_subscribe` stream durable by configuration no longer replays
  frames older than the render (#478).** The source opened with no `since`, which pgbus reads as
  0, so it replayed every retained frame: a `js:` broadcast sent before the
  page rendered ran again on load.

## [0.17.0] - 2026-11-16

### Added

- **`reactive_subscribe` — a component that subscribes to its own broadcast
  stream (#474, pgbus).** `reactive_subscribe :status` (the stream
  `[record, :status]`) or `reactive_subscribe key: [...]` / `key: -> { [...] }`
  puts the stream's signed pgbus source on the root. The new `subscribe` client
  feature keeps one `<pgbus-stream-source>` for it while the root is on the
  page. A morph that keeps the key keeps the connection, and roots on the same
  key share one source. `Widget.broadcast_self(replace: record)` broadcasts to
  the declared stream, so no view repeats the key in a `turbo_stream_from`. An
  action on a subscribing root sends that root's own connection id as
  `X-Pgbus-Connection`, so `exclude: reactive_connection_id` skips the actor on
  that stream but no longer on another page-level stream. On Action Cable a subscribing root raises
  `ConfigurationError` at render, naming `turbo_stream_from`. A stream name over
  pgbus's budget is refused at render. The doctor checks for pgbus and for an
  import of its client element.
- **conformance-kit 0.5, with its report-only Ractorize job (#363).** CI's
  conformance workflow and the Gemfiles move to 0.5. `.conformance.yml` sets
  `ractorize:`: the dummy boots in production on Rails main,
  `Rails.application.ractorize!` runs, `/up` and `/counter` are each served
  inside a non-main Ractor, and the audit runs again. The job never fails the
  build. As of phlex-rails 2.4.0, `/counter` stops in its `render_in`, which
  does not take Rails main's `locals:` (fixed on phlex-rails main,
  yippee-fun/phlex-rails#332, unreleased). The dummy gains a production
  environment for it and skips its test-only `Viewer` gate there. 0.5.1 caps
  prism below 2 in that job's bundle: with prism 2, refract 1.1.0 (which Phlex
  loads) fails at boot on `Prism::MissingNode` (yippee-fun/refract#6).

### Fixed

- **A per-render dormant presence roster raised nothing and never joined (#474's
  review).** `reactive_root(dormant: true)` on a `reactive_presence` root (or a
  `reactive_subscribe` one) rendered a root that never connects, so the tab never
  joined. That render now raises the `ArgumentError` a class-level
  `reactive_dormant` already raises when the class loads. An app that rendered
  the combination gets the error on that page and drops `dormant: true` for that
  root.
- **A page refresh by morph dropped a presence root's subscription (#474's
  review).** Turbo 8's page morph removes the `<pgbus-stream-source>` the client
  minted in `<body>` while the roster root stays connected, so the tab left the
  roster for good. The minted sources now sit in one hidden,
  `data-turbo-permanent` `<reactive-stream-sources>` box at the end of `<body>`,
  so the morph keeps them (and never pairs the box with a source the refreshed
  page adds) and the tab keeps its seat. Should a render drop it anyway, the client
  mints a fresh source for every presence root still on the page, and its
  `pgbus:connected` announces the tab again. `reactive_subscribe` sources do the
  same.

## [0.16.14] - 2026-11-12

### Added

- **`js.click(to = :trigger)` (#471).** A client op that activates an element
  the way a user click does: `HTMLElement#click()` on the first match, so a link
  follows its `href` (through Turbo Drive, with its own `data-turbo-*`
  attributes), a submit button submits its form and a checkbox toggles.
  `js.dispatch("click")` sends a `CustomEvent`, which carries no activation. A
  list row drawn as one link now answers Space with
  `on_client("keydown.space", js.click)`. The server never pushes it:
  `reply.js`, a settle's `js` and `broadcast_to(js:)` refuse it.
  `on_client(:click, js.click)` on its own trigger raises at render (the
  synthetic click re-enters its own binding, which prevents its default).

### Changed

- **BREAKING (minor release): `reactive_editable(on_enter:)` raises on an op
  that names `:trigger` (#471).** The Enter runs its ops with no trigger element, so an op such as
  `js.blur(:trigger)`, `js.add_class(:trigger, …)` or a bare `js.click` did
  nothing; it now raises `ArgumentError` at render. Name the element with a
  CSS selector.

## [0.16.13] - 2026-11-08

### Added

- **`reactive_nested_add(clear: :reset)` (#466).** `clear: true` empties every
  fill-then-add source after an add, so a checkbox that renders ticked was
  unticked for every row after the first. `clear: :reset` puts each source back
  to what the server rendered, the way a form reset would: a checkbox to its
  `checked` attribute, a text input or textarea to its `value`, a select to its
  `selected` option (else a single select to its first enabled one; a multiple
  select to exactly its `selected` options). Each reset source dispatches one
  bubbling `input`, as `clear: true` does, and a source that several `from:`
  keys name is cleared once. `clear: true` is otherwise unchanged.

### Changed

- **`reactive_nested_add(clear:)` raises on an unknown value (#466).** It takes
  `true`, `false`, `nil` or `:reset`; anything else (a truthy string such as
  `clear: "yes"`, which used to act as `true`) now raises `ArgumentError` at
  render. Pass `clear: true`.
- **`reactive:idle` reports what failed (#464).** Each busy window (from the
  `reactive:busy` edge to the `reactive:idle` edge) collects every failure raised
  inside it: a dispatch that failed (`http`, `timeout`, `network`, `offline`,
  `redirected`, `content-type`, `apply`), a feature that could not load, a
  deferred render that failed. `reactive:idle`'s detail gains
  `errors: [{ action, kind, status, root }]` (`[]` after a clean window), and
  when that list is not empty `<html data-reactive-errors>` holds it as JSON from
  that idle edge until the next busy edge (a clean window leaves the attribute
  absent). A stream of the reply that throws while Turbo renders it is listed as
  `apply` too (after `reactive:applied`; the drawn rest of the reply is not
  reverted). A render still running when the action timeout cuts the wait off
  is not recorded.
- **BREAKING (minor release): `wait_for_reactive` raises when the round trip
  failed (#464).** It used to return after a 500, a timeout or a redirect just as
  after a rendered reply, and the next assertion failed a full Capybara wait
  later with no word of the failure. It now raises
  `Phlex::Reactive::TestHelpers::System::ReactiveReplyError`, naming each failed
  action, kind and status (`reactive action "increment" failed (http 500) on
  #flaky-counter`); `#errors` returns the list. A test that expects the failure
  passes `wait_for_reactive(allow_error: true)`, which only waits, as in 0.16.
  A failure a `reactive:error` listener retries stays in the window the retry
  extends, so it is still listed even when the retry succeeds.
- **The next queued action starts after the previous reply is drawn (#464).** A
  root's request queue used to move on as soon as Turbo had been handed the
  reply's streams, a repaint before they rendered. It now waits for them, so a
  queued action reads the DOM (and the token) the previous reply left. A non-OK
  turbo-stream reply (an error flash) is drawn before its `data-reactive-error`
  and `reactive:error`, so a listener sees the rendered error. The busy markers
  and a busy hint's undo still revert when the reply is handed to Turbo, so an
  in-place morph's server state (a trigger it renders disabled) still wins.

### Fixed

- **`reactive:idle` fired before the reply rendered (#464).** The dispatch lane
  left the activity counter when the fetch settled, at least one animation frame
  before Turbo applied the reply's streams, so a one-shot read after
  `wait_for_reactive` could see the old DOM. It now leaves once every stream of
  the root's own reply has rendered; a reply with no stream, or one whose render
  a listener prevented, settles after one repaint, and a render that never
  finishes is cut off at the action timeout so it cannot wedge the queue.
- **A client-side apply failure now marks the root (#464).** The `kind: "apply"`
  error emitted `reactive:error` but never set `data-reactive-error`; it now sets
  `data-reactive-error="apply"` like every other failure kind.

## [0.16.12] - 2026-10-31

### Added

- **`:strict_integer` and `:strict_float` param types (#460).** `:integer` and
  `:float` cast with `to_i`/`to_f`, so a cleared number field reaches the action
  as `0` and `"12abc"` as `12`, and an action cannot tell a blank field from a
  typed `0`. The two new built-ins follow the drop contract instead: a blank or
  unparsable value is dropped, so the keyword default applies. `:strict_integer`
  is `Integer(value, 10)`, so `"1.5"`, a JSON `1.0` and `"0x10"` drop and `"010"`
  is `10`; `:strict_float` reads decimal notation, so it also drops hex and a
  string too large or too small for a Float (`"1e400"`, `"1e-400"`). Both take a JSON number
  as well as a string,
  and work in nested and array schemas, where a dropped element follows the
  existing array rule. `:integer` and `:float` are unchanged.

### Fixed

- **The docs now say what `:integer` and `:float` do (#460).** The Actions &
  events guide and the counter example said a non-numeric value is dropped; it
  never was. Both pages, and the README, now describe `to_i`/`to_f` and point at
  the strict types.

## [0.16.11] - 2026-10-19

### Added

- **`js.preview_file(…, rejected: "#refused")` names each refused file in the
  page (#445).** A `reactive:file-rejected` handler could react to the reason,
  but no op could put the refused file's name into the page, so a picker that
  refused two of five files could only say "a file was too large". `rejected:`
  is a CSS selector for a container holding an app-authored `<template>`: for
  each refused file, in pick order and before any `reactive:file-rejected`
  fires, the client deep-clones the template, writes the file's name as
  `textContent` into every `[data-reactive-file="name"]`, keeps only the
  `[data-reactive-file-reason]` parts for that file's reason, marks each
  top-level element `data-reactive-file-rejected` and appends it. Every run
  removes the marked entries first (a heading and the `<template>` stay), so the
  next pick replaces the list and a pick with no refusal empties it; a morph
  that reaches the container (the upload action's `reply.morph`) keeps them, a
  Turbo cache restore included. Works for one file and with `per_file: true`. A
  container that is not on the page, or has no `<template>`, warns on a verbose
  root and the rejections still fire. The keyword is serialized only when given,
  so every existing op is byte-identical; `broadcast_to(js:)` still refuses
  `preview_file`.

### Fixed

- **`dispatch(…, detail_from:)` refuses a `detail:` that is no Hash (#442).** The
  browser merges the reads over `detail:` as an object, so a String or an Array
  `detail:` was spread into the event detail one character or element per key.
  It now raises at render; a Hash or `nil` `detail:` is unchanged. The client
  refuses the same in a hand-built record (warned, the dispatch skipped, its
  siblings run), and reads nothing off an empty `detail_from`, so that dispatch
  fires with its literal `detail:` (before, it waited for a trigger and a
  server-pushed one was skipped; the server no longer refuses it either).
- **`preview_file` refuses `@trigger` as its `into:`, `name:` and `wrap:`
  (#442),** the sentinel string as `:trigger` already was, and `reply.js` refuses
  it there in a raw list.
- **`on_client(…, within:)` raises on an event that does not bubble (#442)**
  (`focus`, `blur`, `mouseenter`, `mouseleave`, `pointerenter`, `pointerleave`,
  `load`, `error`, `scroll`, `toggle`, `beforetoggle`, `invalid`, a dialog's
  `close`/`cancel`, media `play`/`pause`/`ended`): the bound element never hears
  it from a row, so the binding was dead. The message says to bind it on the
  rows, or names the bubbling twin where there is one (`focusin`/`focusout`,
  `mouseover`/`mouseout`, `pointerover`/`pointerout`).

## [0.16.10] - 2026-10-19

### Fixed

- **`reactive_image_fallback` marks an `img` that failed before Turbo
  inserted it (#452).** Turbo's frame render imports the fetched frame into
  the document and inserts it a few awaits later; an `img` starts loading as
  soon as it is imported, so one whose request failed in that gap fired
  `error` on a detached node, where the client's document listener could not
  hear it, and stayed on screen as a broken image. Once Turbo has inserted
  new content (`turbo:frame-render` for the frame, `turbo:render` for the
  page, and after a stream whose content holds a marked `img` has rendered),
  the client now reads the result off every `img[data-reactive-image-fallback]`
  that has no `data-reactive-image-state` yet and has finished: a
  `naturalWidth` means `loaded`, otherwise `decode()` decides, as the scan at
  registration already did. An `img` already marked is not touched, one still
  loading is left to its own event, and nothing is fetched again.

## [0.16.9] - 2026-10-19

### Added

- **One client binding for a whole list: `:trigger`, `from:`/`attr:` reads and
  `on_client(…, within:)` (#442).** Every client-op argument was a literal baked
  at render, so a pickable list whose rows each write their own value and label
  carried a full op chain on every row, differing in two or three literals.
  Three parts now let the list bind once:
  - **`:trigger`** (wire `"@trigger"`) targets the element whose `on_client`
    binding fired, wherever an op takes a target (`to`, `expanded:`,
    `submit(submitter:)`, `copy_media(from:)`). `set_value`, `paste_into` and
    `preview_file` refuse it as their field. `JS.normalize_target` (pending
    hints, `reactive_css_vars`) still refuses it.
  - **`from:` + `attr:`** on `set_value`, `text` and `set_attr` read the value in
    the browser off an element instead of a literal:
    `js.set_value("#item-value", from: :trigger, attr: "data-value")`. `from:` is
    `:trigger`, `:root` or a selector (the op's own scoping, `global:` included,
    first match); `attr:` is a `data-*` attribute or `:text` (textContent),
    enforced at render and again in the client. A missing attribute reads `""`;
    a `from:` matching nothing skips the op. Exactly one of the value or `from:`.
    **`dispatch(…, detail_from: { id: "data-id" })`** builds the event detail off
    the trigger the same way, merged over `detail:` (a key in both raises).
  - **`on_client(:click, ops, within: "[role=option]")`** runs the record only
    for an event from inside an element matching the selector, under the bound
    element and owned by this root; that element is the ops' `:trigger`.
    Anywhere else is a complete no-op (no `preventDefault`, no confirm, no ops).
    Keyboard picking through `reactive_listnav` and a click before the root
    connects reach the same binding; before connect, `phlex/reactive/early`
    leaves a click outside every row alone (a link in the list navigates). A
    `within:` selector that does not parse runs nothing (verbose: warned). The bound element is not forced to
    `type="button"`. `within:` raises with `window:`, `outside:`, `shortcut:` and
    `once:` (Stimulus would drop a `:once` listener on its first event, a miss
    included).

  A server-pushed op has no trigger: `reply.js`, `broadcast_to(js:)` and
  `reactive_on_complete` refuse `@trigger` and `detail_from:` (a chain or a raw
  list). In the browser a stream op naming `@trigger`, or one in a window-bound
  binding, resolves to nothing (verbose: warned). Every record that
  asks for none of this is byte-identical. Client: the core gains 314 B
  gzipped, the default bundle 364 B, `phlex/reactive/early` 129 B.

## [0.16.8] - 2026-10-19

### Changed

- **A `reactive_shared_field` drives its host's client bindings too (#440).**
  A widget with its own root (a `ClientBindings` picker with a filter and
  `on_client` ops, or a server component) that keeps its value field inside
  that root left the host's bindings blind to it: a host
  `reactive_show(if: { choice: "b" })` or `reactive_enable` never followed the
  pick, and a `reactive_show(disable: true)` group around the widget never
  disabled its `required` field, which then blocked a native submit from a
  hidden section. The `data-reactive-shared-field` marker (#434) now also
  counts for the next root up's client bindings, one level, client-only roots
  between skipped (the #434 rule): `reactive_show` (every term, `after:`,
  `clear:`), `disable: true` (the marked control is disabled and re-enabled
  with the group), `reactive_enable`, `reactive_show_targets`,
  `reactive_group_targets`, `checked_*` counts and `reactive_count`,
  `reactive_on_complete`, `reactive_media`, `reactive_css_vars`, and
  `reactive_compute`: a marked control is an input (an edit inside a nested
  root now recomputes the host, which Stimulus never routed there) and, when
  its name is a declared output, an output the host writes. A nested root that
  comes back through a plain replace, or restores a `reactive_persist` draft,
  re-syncs the host's bindings and (when it seeds) its compute, as a morph
  already did. Which bindings a root evaluates is unchanged:
  a nested root's own bindings stay its own. Client ops, listnav, `busy_on`,
  `reactive_filter`, a select-all header (its checked state and the boxes it
  ticks leave the marked box out, while `reactive_count` and `checked_*`
  include it), dirty tracking and `reactive_persist` keep strict ownership. Without the
  marker nothing changes. A root with no nested root keeps the constant-true
  fast path; a compute root reads one attribute per `input` event.

### Fixed

- **A reply's `focus`, `focus_first` and `blur` ops stick (#446).** Turbo
  renders every stream message inside its focus preservation: one animation
  frame after the streams render, it focuses the element that had focus
  before again, when that element has an `id` and focus moved. The
  `reactive:js` stream ran its ops inside that window, so a reply's blur or
  focus was undone and the old field's `on_client(:focus, …)` binding ran
  again (a listnav pick that hid its list and blurred the query showed the
  list again). The first focus op in a reply's chain, and the ops after it,
  now run on the next frame (in a hidden tab, once it is visible again), after
  Turbo has found nothing to restore. The ops before it still run in the
  render pass; a chain without a focus op, and a separate `.js` stream in the
  same reply, are unchanged. After a `morph` or `update` that keeps the field,
  its focus binding no longer runs again; a `replace` still hands focus to the
  new field first (Turbo's own restore), so chain `js.blur(…).hide(…)` there.
  `on_client` ops run in no stream render and stay synchronous.

## [0.16.7] - 2026-10-18

### Added

- **`js.preview_file(…, per_file: true)` checks every file of a `multiple`
  input and drops only the refused ones (#439).** The op checked one file, the
  first image its `accept` list took, so on an `<input type="file" multiple>` an
  oversize or wrong-type file next to good ones was never refused, and the only
  way to keep a refused file from being posted was to clear the whole input.
  With `per_file: true` on a `multiple` input every file is checked (`accept:`,
  then `max_bytes:`), `input.files` is rebuilt from the accepted ones (through a
  `DataTransfer`, synchronously, so an `on(:action, event: "change")` mixed in
  after the op posts only those), one `reactive:file-rejected` fires per refused
  file with `detail.reason`, `detail.file`, `detail.index` (its place in the
  pick) and `detail.remaining` (how many files the input keeps), and the first
  accepted image is painted. Every file refused empties the input, and the
  action receives no file. Without a `DataTransfer` the rejections still fire
  and the input keeps every file (`remaining` counts them all; a verbose root
  is told). A single input, and `per_file:` omitted, behave as before;
  `per_file:` takes only `true`, `false` or `nil`.

## [0.16.6] - 2026-10-18

### Added

- **A field inside a nested component can post with its host's actions:
  `reactive_shared_field` (#434).** A reactive component rendered inside
  another is its own root, and its named fields are its own (#15), so a form
  widget with actions of its own (a picker that keeps the chosen id in a
  hidden field) could not hand its value to the form around it without a
  second component beside it and a `js.set_value` in every action.
  `input(type: "hidden", **reactive_shared_field(name: "item[choice]", value: @choice))`
  renders the name, the value and a `data-reactive-shared-field` marker: the
  widget's own actions still collect the field, and so do the actions of the
  next server component above it (client-only roots in between stay
  transparent, #410), on the JSON body and the multipart one alike. One level
  only: a component above that host collects it only when the host marks a
  copy of its own. The name is the host's param, verbatim (the widget's own
  actions receive it under that name too, so they declare it there when they
  read it, or the action drops it); a String or Symbol name only, a blank
  one raises at render. Without the marker nothing changes. A conditional
  `confirm:` reads the fields the action posts, so it sees the shared field
  too; dirty tracking, `reactive_persist` and the client bindings keep strict
  ownership. The
  collect walk is unchanged for a root with no nested server component; with
  one, an unmarked foreign control costs one attribute read.

- **`prevent: false` lets an element-bound trigger keep the event's native
  default (#433).** By default, a matching element-bound `on`/`on_client`
  trigger calls `preventDefault()` before its ops or action run (only a
  click-bound checkbox/radio with `optimistic: { checked: :keep }` was exempt),
  which cancelled a `drop` a native `<input type="file">` inside the bound
  element needed: the file never reached the input. `on_client(:drop,
  js.remove_class("#zone", "is-over"), prevent: false)` runs the ops and leaves
  the default alone, so the browser sets the input's files and fires `change`
  (verified in Chromium); `on(:track, event: "drop", prevent: false)` does the
  same for a server trigger. The flag belongs to its binding: `on_client` writes
  `"prevent":false` into its binding record (right after `"on"`), `on` writes
  `data-reactive-prevent-param="false"`, and a sibling binding on another event,
  or one on the same event without the flag, is still prevented.
  `phlex/reactive/early` follows the same rule before the controller connects.
  The default, `prevent: true`, renders nothing, so existing markup is
  byte-identical. A `window:` or `outside:` trigger never prevents, so the
  keyword changes nothing there; with `shortcut:` it raises `ArgumentError` at
  render, as does anything but `true`/`false`. A click trigger keeps its forced
  `type="button"`. The default bundle grows by 34 B gzipped (40,880 B), the
  split core by 34 B (18,438 B), `early.min.js` by 103 B (1,746 B).

### Changed

- **`prevent:` is a reserved keyword on `on(...)` (#433).** It used to pass
  through as an action param; it now takes `true` or `false` only (anything
  else raises `ArgumentError`). Rename an action param called `prevent`.

## [0.16.5] - 2026-10-18

### Fixed

- **A presence component no longer raises `FrozenError` when pgbus's presence
  settings are frozen (#427).** pgbus 0.19 and later freeze the
  configuration's Arrays and Hashes once boot is over (an app can also freeze
  its own Hash). `reactive_presence ..., ttl:` added its seconds to
  `streams_presence_ttl` in place, so a component that loaded after boot
  (`eager_load` off, the development and test default) raised
  `can't modify frozen Hash` when that setting was a frozen Hash.
  The ttl, and the presence stream pattern that boot registers in
  `streams_presence_patterns`, now go through pgbus's setters as a new value.
  The development and test pin moves to pgbus 0.20.1: from that release,
  presence runs its SQL under the adapter's lock (zoolutions/pgbus#566).

## [0.16.4] - 2026-10-18

### Added

- **A draggable box or point can write its fields on another scale (#428).**
  `reactive_box(..., scale: 100)` and `reactive_point(..., scale: 100)` make
  the fields hold the fraction's 4 decimals times the scale — `25` where they
  held `0.25`, `12.35` (never `12.350000000000001`), `3.0875` on 25: every
  digit the fraction has, with the float noise removed. Only the fields
  change: `value:`, the rendered position, the `action:` params and the
  live-region words stay fractions, so the server contract and a re-render do
  not depend on how a form shows the numbers. The morph hook that brings the
  fields along compares on the scale, and a field the drag does not move
  keeps its text (`25.0`, as Ruby prints it, is already 25), with no `input`
  and no `change`. The app renders the fields' first value on the scale
  itself (`value: (@box[:x] * 100).round(2)` on the field); otherwise the
  first drag or morph rewrites them. `scale:` must be a positive Numeric that
  is finite and above 0 as a Float (`0`, `-1`, `"100"`, `Float::INFINITY`,
  `10**400` and `Rational(1, 10**400)` raise `ArgumentError` at render); the default,
  `1`, emits no `data-reactive-box-scale` / `data-reactive-point-scale`, so an
  existing region's markup is byte-identical. `features/drag` grows by 101 B
  gzipped (3,677 B), the default bundle by 90 B (40,736 B).

### Changed

- **A drag leaves a field it did not move alone, when it already holds that
  number (#428).** Without `scale:`, a field whose text is the same fraction
  to 4 decimals in other words (`0.10` for `0.1`) is no longer rewritten (to
  `0.1`, with an `input` and a `change`) by a drag that moves the box along the
  other axis. A field rendered from a Ruby Float (`0.1`) sees no difference.

### Fixed

- **A morph that moves a box to 0 fills an empty field (#428).** The hook that
  brings a box's fields along left an empty field empty when the box moved to
  0 (an empty field read as 0), so a form submit sent `""` for it. It now
  writes `0`, as a drag already did.

- **A `shortcut:` skips a key another handler already handled (#429).**
  Escape during a drag (`reactive_box`, `reactive_point`, keyboard or
  pointer) cancels the drag and calls `preventDefault`, but a window
  `on(:close, shortcut: "esc")` ran on the same keypress too, so one Escape
  both put the box back and, say, left the screen. A shortcut — on `on(...)`
  and `on_client(:keydown, …)` alike — now does nothing for a keydown whose
  default a handler inside the page already prevented: the drag, a sortable
  list's keyboard Escape, `reactive_editable`'s Escape revert (an
  `in_editable: true` Escape shortcut no longer runs beside it), an
  element-bound `on`/`on_client` keydown binding, the app's own listener.
  Another shortcut's `preventDefault` does not count, so two shortcuts on one
  chord still both run, and neither does the one `phlex/reactive/early` makes
  for a root that has not connected yet (while such a root, one with a
  shortcut on the chord, is on the page, a drag's Escape still runs the
  shortcuts on it, as before). `shortcut: { keys: "esc", handled:
  true }` runs regardless; `handled:` is validated like `in_editable:` (true
  or false, else `ArgumentError` at render), and the wire Hash carries it as
  `"handled": true`. The default bundle grows by 78 B gzipped (40,814 B), the
  core by 67 B (18,367 B), `early` by 22 B (1,643 B).

## [0.16.3] - 2026-10-18

### Added

- **`reactive_filter` matches by prefix or word start, and can ignore accents
  (#425).** `match:` sets where the query must sit in an option's haystack:
  `:substring` (anywhere, the default), `:prefix` (at its start) or
  `:word_start` (at its start, or right after whitespace or one of
  `- ' ( ) , . /`, the straight apostrophe only). For a long alphabetical
  list, `match: :word_start` makes `n` keep Nantes and New York instead of
  every name with an n in it.
  `fold: true` folds diacritics on both sides before comparing (Unicode NFD,
  combining marks stripped), so `zur` finds Zürich and `zür` still does;
  a letter with no decomposition (`ø`, `æ`, `ł`, `đ`, `ß`) stays as it is.
  `reactive_filter(:q, match: :word_start, fold: true)` emits
  `data-reactive-filter-match` and `data-reactive-filter-fold`; the defaults
  emit neither, so an existing filter's markup is byte-identical. An unknown
  mode raises `ArgumentError` at render. A tag picker gets both through the
  `reactive_filter` it mixes onto the `reactive_tags` root. The client
  inspector reports each filter's mode and fold. `features/bindings` grows
  by 155 B gzipped (8,396 B), the default bundle by 151 B (40,646 B).

## [0.16.2] - 2026-10-17

### Fixed

- **An app on Rails main boots in Ractor mode with phlex-reactive mounted.**
  Rails main's `RouteSet#finalize!` makes the route set Ractor-shareable, the
  blocks engines append included. The engine's route block had the engine as
  its `self`, so with `ActiveSupport::Ractors.unshareable_proc_action = :raise`
  boot raised `Ractor::IsolationError: Proc's self is not shareable`. On Ruby
  4.0+ the block is now built with `Ractor.shareable_proc`; the routes it
  draws are unchanged, and older Rubies get the same block as before.

- **A warmed component's class can be read from a non-main Ractor.** Boot's
  `Component::Registry.warm!` froze each class's resolution cache only at the
  top level, so the action definitions in it (their `params` Hash, their
  compiled `ParamSchema`) stayed mutable, and the class's own declarations
  (`@reactive_own_actions`, `@reactive_own_state_keys`, …) were not frozen at
  all. Every reactive render or action in a non-main Ractor raised
  `Ractor::IsolationError: can not get unshareable values from instance
  variables of classes/modules`. warm! now shares the cache, every
  `@reactive_own_*` declaration and the render memos deeply
  (`Phlex::Reactive::Shareable.share`, which learned to copy `Data` values
  that keep Data's own `initialize`; one with its own is kept as it is);
  a compiled `ParamSchema` is frozen with a deep-frozen copy of its schema,
  and `action` keeps a frozen copy of `params:`, so the app's own Hash is
  never frozen. A value no Ractor can share (a `reactive_collection size:`
  lambda that assigns what it captures) is kept as it is and works on the
  main Ractor; boot never raises for it. A declaration after warm! (a
  development reload) writes to a fresh copy, as before. The Ractor canary
  now reads a warmed component with an action that takes params.

## [0.16.1] - 2026-10-17

### Added

- **Draggable regions: move and resize a box, or move a point, inside a
  frame, with the result in fields (#416).** `reactive_frame` marks the
  coordinate space, `reactive_box(fields:, value:, aspect:, min:, action:,
  busy:, messages:)` a box in it, `reactive_box_handle(edge)` an edge or corner
  to resize from, and `reactive_point(fields:, value:, within:, …)` a point,
  inside the frame or inside a box. The helpers render the position as
  percentages from `value:`, so the first paint needs no JavaScript and a
  re-render with new values moves the box. The box moves and resizes with a
  mouse, a pen, a finger or the keyboard (arrows 1%, Shift 10%, Alt resizes,
  Escape puts it back, each step announced in the words of `messages:`). It
  stays inside the frame and never goes below `min:`. `aspect:` locks the
  ratio (a Numeric, or a field such as a row of preset radios, which re-fits
  the box when it changes). The fields hold fractions rounded to 4 decimals,
  with `input` as the box moves (at most once per field a frame) and one
  `change` on release. `action:` is sent once per release through the root's
  pipeline, with `x`, `y`, `width`, `height`. Without it the binding is
  client-only and works on a `ClientBindings` root. A morph that lands
  mid-drag does not interrupt it. The helpers check their arguments' keys,
  types and ranges at render (an undeclared action under `verbose_errors`).
  Client: a new `drag` feature module (3,576 B gzipped): +2,789 B in the
  default bundle, +51 B in the split core, which loads it only on a page with
  a frame, a box or a point. Docs: a "Draggable regions" guide with a live demo.

- **Fields that feed CSS custom properties: `reactive_css_vars` (#417).** A
  preview that follows a control (a slider that brightens an image, a select
  that rotates it) needed app JavaScript or a request per input event.
  `reactive_css_vars(to: "#sample", vars: { "--light" => "light",
  "--turn" => { field: "turn", unit: "deg" } })` reads each field as
  `reactive_show` does (a checkbox gives `1` or `0`, a radio group its checked
  value), parses it as a finite number and writes `number + unit` on every
  `to:` element with `style.setProperty`, on connect, on `input`/`change` and
  after a morph, with no request. Anything that is not a number removes the
  property, so the `var()` fallback applies: no text from a field reaches CSS.
  Units come from a fixed list (`""`, `px`, `%`, `deg`, `turn`, `ms`, `s`,
  `em`, `rem`, `fr`) and names match `--[a-zA-Z0-9-]+`, checked at render and in
  the browser. `to:` resolves like a client op's (`:root`, inside the root,
  `global: true`, an Array). It goes on the root or on any element inside it,
  and works on a `ClientBindings` view. Client: +460 B gzipped in the default
  bundle; +462 B in `features/bindings` and +16 B in the split core.
  Docs: "Live CSS properties" on the client-ops page, with a demo.

### Fixed

- **A reply that refuses the posted values keeps the held marks (#413).**
  Every reply to a root's own request released the fields a morph held
  (#370), so after an action refused a save the user's next keystroke posted
  no held names and went through over the other change. Return
  `reply.morph.refused` (every mark) or `reply.morph.refused("title")` (only
  those fields) and the client keeps the marks: the root's next action names
  them in `reactive_held_fields` again, until the action stores the field or
  the user takes the other value. The endpoint sends it as the
  `X-Reactive-Refused` response header; the reply stays a 200, with no error
  marker and no `reactive:error`. `run_reactive(…).refused?` and
  `response.refused?` / `response.refused_fields` assert it in a unit test.
  Client: +65 B gzipped in the default bundle, +60 B in the split core.
  Docs: "Knowing what was held" on the architecture page, the `reply` table
  in the README.

## [0.16.0] - 2026-10-16

### Upgrading from 0.15.x

- **The configuration is finalized automatically at boot (#364).** Nothing to
  call: the engine runs `Phlex::Reactive.finalize!` once the app has booted,
  after every initializer and every `after_initialize` block the app
  registered. From then on every setting reads back as a frozen copy, and the
  param-type and named-schema registries are closed (registering into either
  after boot already raised). Booting the gem without the engine, call
  `Phlex::Reactive.finalize!` at the end of your own boot.

- **The configuration's lists are frozen once the app has booted (#364).**
  Append to `authorization_errors` in an initializer or an `after_initialize`
  block, as before; after boot, assign a new list (`<<` raises `FrozenError`).
  `around_action`, `on_action_error` and `register_token_upgrader` now replace
  a frozen list instead of appending to it; `around_actions`,
  `on_action_error_hooks` and `token_upgraders` are frozen, and
  `authorization_methods`' default is a frozen list. A setting reads back
  frozen too: change it by assigning, never in place.

- **Nothing an app configures makes boot raise (#364).** A value no Ractor can
  share is kept as it is and works on the main Ractor only: a block written in
  an initializer (`around_action`, `on_action_error`, `param_type`), a lambda
  that closes over app state, a logger, an APM object, the verifier. An app
  booting without a `secret_key_base` (a production rake task or build step)
  keeps the verifier lazy, as before: the first token raises, not boot.

### Added

- **`Phlex::Reactive.finalize!`, `finalized?` and a test-only
  `reset_finalization!` (#364).** `finalize!` freezes the param-type and
  named-schema registries and stores every setting as a deep-frozen,
  Ractor-shareable copy (the objects an app handed in are never frozen), so a
  non-main Ractor can read the configuration. The engine calls it at boot (see
  Upgrading). Writers keep working afterwards, and what they write is shared
  too.

- **`Phlex::Reactive.renderer` takes a name (#364).** `renderer =
  "ApplicationController"`, like `base_controller_name`, resolves on every read,
  so a class Zeitwerk reloaded in development is picked up (and the per-thread
  view contexts rebuild for it). A class keeps working, and keeps rendering the
  class object it was given. The README and the install template show the name.

- **`phlex_reactive:doctor` reports Ractor readiness (#364).** An advisory line
  (never a failure): eager loading on, the configuration finalized, and each
  setting `finalize!` shares that still holds a value a non-main Ractor cannot
  read, with its class (the verifier, never shareable, is left out).

- **RBS signatures (#364).** `sig/` covers the configuration and token surface
  of `Phlex::Reactive`, a component's class-level DSL, Streamable (its instance
  methods and its class methods), `Response`, `ParamSchema`, `Store` and
  `Shareable`, and ships with the gem. Lint runs `rbs -I sig validate`; a spec
  fails when a public method has no signature.

- **Concurrency conformance (#364).** conformance-kit 0.4's gates run in CI:
  every `rubocop-thread_safety` cop, with no directory excludes (`NewThread`
  is excluded only from the five spec files that start threads on purpose),
  thread and Async contention examples over rendering, tokens, params and
  broadcasts, a
  Ruby 4.0 Ractor canary (param coercion, Stream wrapping, `Streamable#dom_id`,
  configuration reads and token upgrades run in a non-main Ractor; rendering and
  signing are pending on Phlex and ActiveSupport), and `conformance-audit
  --strict`. A report-only kino smoke serves the dummy app in Ractor mode and
  records the first blocker. Docs: a new "Concurrency & Ractors" guide page.

### Changed

- **No reader writes on first use (#364).** Every setting starts at its default
  when the gem loads (the param-type registry is seeded then too; the verifier,
  which needs `Rails.application`, is built by `finalize!` at boot when it can
  be). With eager loading the engine also prepends `verify_authorized`'s
  interceptor to every component and resolves every component's registries and
  render memos at boot (a `ClientBindings`-only view's too), so a request
  writes no class.

- **Per-Ractor state instead of `Concurrent::Map` and lock constants (#364).**
  The fragment viewer warnings, the CSRF-name patterns, the once-per-process
  config warnings, the APM adapter memo, the Streamable class registry, the
  pending-markup variants and the registry's write lock live in
  `Phlex::Reactive::Store` (`Ractor.store_if_absent`, with a Mutex-guarded
  table on an engine without Ractors). `lib/` and `app/` no longer reference
  `concurrent-ruby`, which was never a declared dependency.

### Fixed

- **Eager loading the gem raised `NoMethodError: undefined method 'to_json'`
  in a process that had not loaded json yet (#364).** `Component::Sortable`
  calls `Hash#to_json` while it loads; it now requires json itself.

- **`verify_authorized` could prepend two interceptors to one class (#364).**
  The lazy, request-path `Authorization.instrument!` checked and prepended
  without a lock; two threads first-calling it for one class both prepended.
  It now holds a lock across the check and the prepend.

## [0.15.5] - 2026-10-15

### Fixed

- **A server trigger inside a client-only root reaches the component around it
  (#410).** A `ClientBindings` component (a `reactive_filter` list, a
  `reactive_show` wrapper, an `on_client` menu) renders a root with no token.
  Rendered inside a server component, it swallowed that component's `on(...)`
  triggers: Stimulus sends the action to the nearest root, which had no token,
  and the outer root's field collection skipped every control under it (the
  #15 rule). A tokenless client-only root is now transparent to server round
  trips: `dispatch` forwards to the nearest token-bearing root above (skipping
  further client-only roots, waking a dormant one), and that root's action
  collects the controls under nested client-only roots. A nested server
  component keeps its own fields and triggers, and client bindings stay on
  their own root. With no token-bearing root above, nothing is sent, and
  `verbose_errors`/debug logs one warning. Lazy and deferred shells are not
  client-only. Client: +414 B gzipped in the default bundle, +415 B in the
  split core.

## [0.15.4] - 2026-10-14

### Added

- **A server deadline counted down on the client — `reactive_countdown(until:, format: :ms, waiting:, done:)` (#400).**
  `span(**reactive_countdown(until: deadline.iso8601, waiting: "#wait", done: "#done")) { "2:00" }`
  puts the deadline on the element; the client paints the time left from
  `Date.now` at connect and on each second boundary (unpadded minutes, a colon,
  padded seconds; `textContent` only), and re-reads it when a hidden tab is
  shown, so a woken tab jumps to the real value. At zero, or with `until:`
  already past on connect (no timer starts), the text is `0:00`,
  `data-reactive-countdown-state` is `done`, `waiting:` hides, `done:` shows and
  the element dispatches `reactive:countdown-done` once per deadline: a morph
  or replace that keeps `until:` repaints the done state without a second
  event, one that changes it counts down again ("once" is remembered per
  root, countdown id or position, and deadline for the life of the document). Timers are cleared on
  disconnect. No request and no frame reload: the event is the hook. The server
  renders the initial text and visibility. `format:` other than `:ms`, an
  `until:` that is not an ISO8601 date-time with a zone (or a `Time`), and a
  `waiting:`/`done:` that is not a non-blank selector (or is `@root`) raise at
  render. Client: a new `countdown` feature module (966 B gzipped); +653 B in
  the default bundle, +31 B in the split core. Docs: "Counting down to a server
  deadline" on the client-ops example.

- **`js.blur(to, global: false)` (#399).** Blurs `document.activeElement` when
  it is the target or sits inside it, so
  `on_client("keydown.esc", js.blur("#menu"))` ends a menu's `:focus-within`;
  focus elsewhere is left alone, and a missing target is skipped (warned
  under `verbose_errors`/debug). Actor-only like `focus`: `broadcast_to(js:)`
  refuses it. Client: +41 B gzipped in the default bundle, +39 B in the
  split core.

- **`on_client` takes `debounce:` and `throttle:` like `on` (#393).**
  `input(**on_client(:input, js.submit("#search"), debounce: 300))` runs the
  ops once, 300 ms after the last `input` of a burst; `throttle: 250` runs on
  the first event and drops the rest until 250 ms have passed. Non-negative
  Integer milliseconds; both at once raise at render with `on`'s message, and
  a negative or non-Integer value raises too. The wait rides on the binding
  record, so mixed bindings keep their own, and the client runs it on the
  timers `on` uses (a blur flushes a pending debounce, except on a
  window-bound binding; disconnect clears it). `once:` still means one run,
  after the wait. `on` is unchanged. Client: +150 B gzipped in the default
  bundle, +127 B in the split core. Docs: "Waiting: debounce: and throttle:"
  on the client-ops example.

- **`reactive_image_fallback(wrap:)` hides the box around a broken image
  (#392).** `img(**reactive_image_fallback(hide: false, wrap: "#badge"))` hides
  `#badge` (a selector inside the root, like `show_alt:`) on `error` and marks
  the hide `data-reactive-wrap-hidden`, the mark `preview_file`'s `wrap:` uses.
  Recovery (any later `src` that loads, `copy_media`, `reactive_media`,
  `preview_file`) shows it again only when it carries that mark, so a wrapper
  the author hid stays hidden; a morph that keeps the broken `src` hides it
  again. The wrapper may hold the `img`: its text is never written. `hide:
  true` without `wrap:` still hides only the `img`. A `wrap:` that matches
  nothing warns and is skipped (the `img` fallback still runs); a `wrap:` that
  is not a non-blank String, or is `@root`, raises at render. Client: +45 B
  gzipped in the default bundle, +51 B in the split core.

- **`js.preview_file` hides its frame and refuses a file by size or type —
  `wrap:`, `max_bytes:`, `accept:` (#391).** `wrap: "#photo-frame"` shows that
  element when an image is painted and hides it when the preview clears. The
  hide is marked `data-reactive-wrap-hidden`; only a wrapper carrying the mark
  is shown again, so a wrapper the author hid stays hidden (render the mark
  with `hidden` to start hidden). The wrapper's text is never written. A
  `wrap:` that is not on the page warns and is skipped. `max_bytes:` (a
  positive Integer) refuses a larger file before `URL.createObjectURL` runs;
  `accept: true` reads the input's `accept` attribute (extensions, MIME types,
  `type/*`), a String is the list for this op, and omitted keeps the `image/*`
  rule. Only an image is painted: a listed non-image (a PDF) clears the preview
  and hides `wrap:` without a rejection. A refused file clears the `img` and the name, hides `wrap:`, and
  dispatches `reactive:file-rejected` (bubbling) on the input with
  `detail.reason` `"type"` or `"size"` and `detail.file`. A non-image file
  under today's rule now dispatches it too. The op never clears `input.files`
  and never calls `setCustomValidity`. The op still carries no URL, and
  `broadcast_to(js:)` still refuses it. Client: +351 B gzipped in the default
  bundle, +336 B in the split core.

- **Clear, focus and scroll when `reactive_show` changes visibility — `clear:`, `focus:`, `scroll:` (#394).**
  `div(**reactive_show(if: { kind: "other" }, clear: :notes, focus: "#notes", scroll: true))`.
  When the section goes from visible to hidden, each `clear:` field (one
  owned, scope-aware name or an Array) gets `js.set_value`'s write — `.value`
  becomes `""` and one bubbling `input` is dispatched per field that changed;
  a checkbox or radio is unchecked. (A file input is rejected at render.) When it goes from
  hidden to visible, the first element inside the root matching `focus:` is
  focused and `scroll: true` calls `scrollIntoView` on the section. None of it
  runs on first paint, so a value the server rendered into a hidden section
  stays. The previous visibility is kept on the root's controller (absent on
  connect, kept by a morph — so a `morph: true` reply that flips the predicate
  runs it, while a plain replace reconnects the root and counts as first
  paint). The work runs after the show pass, so the `input`
  a clear dispatches re-syncs from fresh values. A `clear:` name the render
  never produced, or one that names a file input, raises at render; so does a
  `focus:` that is not a non-empty String or a `scroll:` that is not a
  boolean. Without these keywords, a binding behaves as before (`hidden`, and
  `disable:` if given). The
  feature handle gains `setValue` (the runtime's `set_value` write). Client:
  +282 B gzipped in the default bundle, +10 B in the split core.

- **A digit format, and a hint that waits for blur — `{ digits: 10, starts_with: "9" }`, `after: :blur` (#396).**
  `digits:` (a non-negative Integer or an Integer Range, counted in
  codepoints) holds while every character is ASCII `0-9` and the count fits;
  `starts_with:` adds a prefix that must itself be a String of digits, so the
  term cannot become a pattern. One wire term carries `digits_eq` (or
  `digits_gte`/`digits_lte`/`digits_lt`) plus `prefix`, and `"negate" => true`
  under `unless:`. `reactive_show(…, after: :blur)` keeps the section hidden
  until the condition's one field has fired `blur` once since connect
  (`after: :code` names it when the condition has several); after that, every
  `input` updates it at once. The touched flag lives on the root's controller:
  a morph keeps it, a full navigation drops it. First paint is hidden unless an
  explicit `hidden:` says otherwise. A
  `starts_with:` that is not a String of digits, a malformed `digits:`, an
  `after:` that is not a field of the condition, or one the render never
  produced, raises at render. Client: +232 B gzipped in the default bundle.
  Docs: "A digit format, and only after blur" on the client-ops example.

- **Compare two fields in a show condition — `{ same: :email, case: :fold }` (#395).**
  `button(**reactive_enable(if: { confirm_email: { same: :email, case: :fold } }))`
  enables the button only while the two values are equal (an empty pair is
  equal); `reactive_show(unless: { … })` shows a hint while they differ. Both
  sides are read as strings; `case: :fold` lowercases ASCII `A-Z` only, with
  the same explicit replace in Ruby and the client, so a non-ASCII case
  difference stays unequal. The wire term is
  `{ "field", "same", "fold"? }`, plus `"negate" => true` under `unless:`. The
  `same:` name is scope-aware and must name a field the render produces: the
  check runs when the outermost Phlex render finishes and raises
  `ArgumentError` for an unknown name. A `case:` other than `:fold` raises at
  render. First paint needs both fields in `reactive_values`. Works in
  `reactive_show`, `reactive_enable`, the `"#id" => { if: … }` form of
  `reactive_show_targets`, `reactive_on_complete` and a conditional
  `confirm:` (only the first two check the name at render). Client: +103 B gzipped
  in the default bundle. Docs: "Compare two fields" on the client-ops example.

- **Nested checkbox groups — `reactive_select_all(group, under: "a.b")` (#398).**
  A header with `under: "library"` owns the boxes of the name whose
  `data-reactive-group` is `library` or below it (`library.books`; whole
  segments, so never `libraryx`). It ticks or unticks them, dispatching
  `input` + `change` on each one it flips, and is checked / indeterminate /
  unchecked from them, so a parent follows its nested headers. Every leaf still
  posts under the one name; headers have no `name` and never post;
  `reactive_count` and `reactive_enable` keep counting the leaves. A nested
  reactive root's boxes stay that root's own (#15). `reactive_select_all`
  without `under:` renders the same attrs as before and still flips every box
  of the name. A blank `under:`, or one with an empty or space-padded segment, raises at
  render. Client: +76 B gzipped in the default bundle (+66 B in
  `features/bindings`, the split core unchanged). Docs: "Bulk selection" on
  the client-ops example; demo at `/nested_selection` in the dummy app.

- **`reactive_media(when:)` tests the whole field (#390).** `when:` is a
  Regexp the client tests against the whole field value before the pool
  lookup, while the pool key stays the `take:` prefix: with `take: 3,
  when: /\A\d{3,24}\z/`, `007bad` is pending (no pool lookup, never
  `blank_label`: the default clears the preview and label, `pending: :keep`
  leaves them as they are; either way `data-reactive-media-state="pending"`) and
  `007123` hits `"007"`. It compiles with the same rules as `match:` (a
  refused regexp raises at render, naming `when:`). `match:` still tests the
  key only; omit `when:` and nothing changes. Client: +25 B gzipped default
  bundle, +22 B bindings module, core unchanged.

- **A tab-only draft — `reactive_persist(storage: :session)` (#397).** The
  draft lives in `sessionStorage` instead of `localStorage`: a reload in the
  same tab restores it, another tab never sees it (a tab opened from it with
  an opener, or duplicated, starts with the browser's one-time copy),
  closing the tab drops it.
  Same key, same skipped controls, same `restore:`, and every read, write,
  `ttl` expiry, successful-submit clear and `persist_state`/`persist_clear`
  op goes to that store only — a `:local` draft is never restored by
  `:session`, and a missing `sessionStorage` is "no draft", never a fallback
  to `localStorage`. `storage: :local` (the default) keeps today's behavior
  and today's wire byte-for-byte; `"local"`/`"session"` strings are accepted,
  anything else raises at render. Client: +27 B gzipped in the default
  bundle, +20 B in the persist module; the split core unchanged.

## [0.15.3] - 2026-10-13

### Added

- **An image fallback that recovers — `reactive_image_fallback(hide: true, show_alt: nil)` (#383).**
  `img(**reactive_image_fallback)` marks an `<img>` whose `src` fails with
  `data-reactive-image-state="error"` and hides it; `show_alt: "#bank-name"`
  also writes its `alt` (as `textContent`) into that node inside the root and
  shows it; `hide: false` only sets the state, for CSS. `load` sets
  `"loaded"`. A later `src` tries again: `copy_media`, `reactive_media` and
  `preview_file` clear the error as they write the `src`, any `src` that loads
  clears it, and a morph that changes the `src` lets the browser retry (one
  that keeps it keeps the state). Removing the `src` is not an error. Only the
  `hidden` the fallback added is ever removed. Composes with `reactive_media`
  (`reactive_media(…, **reactive_image_fallback)`). The client listens once on
  the document in the capture phase (`error`/`load` do not bubble) and reads
  images that failed before it registered; nothing runs per root at connect.
  No URL in any argument; `set_attr` still refuses `src`/`srcset`. `hide:`
  that is not a boolean, or a `show_alt:` that is not a non-blank String (or
  is `@root`), raises at render; a String that is not a valid CSS selector is
  ignored by the client. Client: +597 B gzipped in the default bundle,
  +550 B in the split core. Docs: "An image that falls back, and recovers" on
  the client-ops example.

### Fixed

- **`reactive_media` waits for `take` characters before calling a key a miss
  (#380).** A value shorter than `take:` sliced to a short key, missed the
  pool and wrote `blank_label` while the user was still typing. It is now
  *pending*: `blank_label` only names a full-length key that misses. New
  options: `match:` (a Regexp, anchored to the whole key; a key it rejects is
  pending too) and `pending: :clear` (default: clear the preview, empty the
  label) or `:keep` (leave both alone). The preview carries
  `data-reactive-media-state="pending|hit|miss"`, so a row can hide itself
  with CSS. `match:` reaches the browser as a JS pattern: its `\A`/`\z`
  anchors are dropped (a trailing `\Z` becomes `\n?`), and what JS reads
  differently raises at render (options, escapes such as `\h`/`\p{…}`/`\s`/
  `\u{…}`, POSIX and nested classes, `&&`, `(?i)`/`(?>…)`, characters above
  U+FFFF). **Behaviour change:** with `take:`, a short value now leaves the
  label empty instead of writing `blank_label`. Without `take:` or `match:`
  nothing changes. Client: +160 B gzipped in the default bundle (+152 B on
  top of #381/#382), +152 B in the bindings module, the split core unchanged. Docs: "Media
  previews" on the client-ops example.

- **A pool `<img>` with an `alt` and no `src` keeps its name (#381).**
  `js.copy_media` and `reactive_media` treated a source `<img>` without `src`
  as a clear: the preview's `alt` was emptied and `label:` got `blank_label`,
  so a known entry with no logo file lost its name. Such a source is now a hit
  without an image: the target's `src` and `srcset` are removed, its `alt` is
  set, and `label:` gets that `alt`. Only a pool miss, a selector that matches
  nothing, or a source that is not an `<img>` clears. Client: +1 B gzipped in
  the default bundle, −2 B in the split core; the bindings module is
  unchanged.

- **`js.preview_file` follows an app's upload validation (#382).** A preview
  ran once, on `change`, so a file the app then rejected (cleared with
  `input.value = ""`, no new `change`) stayed on screen. Two pieces fix it.
  `js.preview_file(…, valid: true)` treats an input whose `validity.valid` is
  false (`setCustomValidity`, `required`) as empty: it never gets a preview,
  and one it had is cleared and its URL revoked. And `reactive:file-changed`
  is the documented event for "the app changed this input's files without a
  `change` event": bind the op to it as well,
  `mix(on_client(:change, op), on_client("reactive:file-changed", op))`, and
  the app dispatches it after it clears or invalidates the field. That works
  whichever `change` listener runs first. Without `valid:` the op behaves as
  before. Client: +22 B gzipped in the default bundle, +34 B in the split
  core (on top of #381). Docs: "Preview a chosen image" on the client-ops example.

### Performance

- **Guarded and persisted forms connect in linear time.** Each `warn_unsaved`
  root added its own `beforeunload` / `turbo:before-visit` pair on `window`,
  and each persisted root its own `turbo:submit-end` listener on `document`.
  A browser scans a target's listeners on every add and remove, so connecting
  and disconnecting N of them was quadratic. One shared listener per window or
  document now serves them all, added with the first root and removed with
  the last; behaviour is unchanged (live dirty count, one prompt per visit,
  #298). Headless Chromium, insert + connect: 4,000 guarded roots ~306 ->
  ~227 ms, 4,000 persisted roots ~280 -> ~230 ms. +194 B gzipped in the
  default bundle (110 B for the guard, 84 B for persist).
- **A record-backed token no longer builds a GlobalID URI.** For a record
  whose `to_gid` is GlobalID's own and whose id is an Integer, the gid is
  built directly as `gid://<app>/<Class>/<id>` (byte-identical, pinned by
  `identity_gid_spec.rb`); anything else still calls `to_gid`. The token goes
  from ~11.4 µs and 54 objects to ~5.2 µs and 20 (in-place A/B).
- **`rake bench:browser`.** Connect, disconnect and a heap soak for the
  shipped client in headless Chromium. The happy-dom connect bench is
  engine-relative and missed the quadratic above; this is the one to trust.
- **The doctor's authorization check is linear, not quadratic.** It rebuilt
  the Inspector's whole component list (a Prism scan per action) once for
  every component. It now reads it once: `doctor.checks` over the dummy app's
  90 components drops from 1,337 ms to 55 ms, and an app with a few hundred
  components no longer waits tens of seconds on `rake phlex_reactive:doctor`.
- **`on()` checks for removed keywords without building arrays.** Every
  trigger ran `params.keys & REMOVED_ON_KWARGS.keys`. It now returns at once
  when there are no extra keywords. `on(:increment)` allocates 5 objects
  instead of 8; a 7-trigger component's `render_component` 118 instead of 136
  (~5% faster in an in-place A/B, a method-level win that shows on broadcast
  fan-out, not request latency).
- **The request bench measures production, not a file watcher.** The dummy
  app's test env left code reloading on, so every request globbed `app/`:
  `rake bench:request` read ~1.7-2.0 ms and 1,272 objects per state-backed
  action, against ~0.30-0.35 ms and 824 objects with it off (same machine,
  interleaved). Test-env only; the gem is unchanged.

## [0.15.2] - 2026-10-13

### Added

- **Media previews — `js.copy_media` and `reactive_media` (#373).**
  `js.copy_media("#logo", from: "#logo-007")` copies `src`, `srcset` and `alt`
  from an `<img>` the server rendered onto a preview `<img>`; the URL is read
  from the live source element and is never an op argument, so `set_attr`
  still refuses `src` (#96). A missing source or a non-`<img>` source clears
  the target (an `<img>` source without `src` keeps its `alt`, #381); a target that is not an `<img>` (an
  `iframe`, `script`, `object`, `embed`, `frame`) is warned about and skipped;
  the same URL twice is not written again. `img(**reactive_media(from: :code,
  take: 3, pool: { "007" => "#logo-007" }, label: "#caption", blank_label:
  "Unknown"))` is a binding: the field's value (its first `take:` characters)
  picks the pool image by key, a miss clears the preview, and `label:` gets
  the alt via `textContent`. Pool values are selectors only. `reactive_media`
  raises at render without `pool:` or with a `take:` that is not a positive
  Integer. `set_attr` / `toggle_attr` / `remove_attr` now refuse `srcset`
  too, on both sides (a URL list that picks what an `<img>` loads); copy it
  with `copy_media`. Client: +416 B gzipped in the default bundle, +170 B in the split
  core, +231 B in the bindings module. Docs: "Media previews" on the
  client-ops example.

- **Preview a chosen file — `js.preview_file(to, into:, name: nil, global: false)` (#375).**
  `on_client(:change, js.preview_file("#photo-file", into: "#photo", name:
  "#photo-name"))` paints the input's first `image/*` file onto the `img`
  before any upload, through an object URL the client makes from the `File`
  itself, and puts `file.name` in the `name:` node. An empty selection or a
  non-image file removes the `src` and clears the name. The runtime keeps the
  last URL per `img` and revokes it on a re-pick, a clear, and when the `img`
  leaves the page or a morph strips its `src`. The op carries no URL (a `url`
  key on a raw op list is ignored), `set_attr` of `src` (and, with #373, `srcset`) still raises, and only
  an `<img>` ever gets a `src`. Actor-only: `broadcast_to(js:)` refuses it.
  Client: +323 B gzipped in the default bundle, +356 B in the split core (on
  top of #369, #370 and #374).
  Docs: "Preview a chosen image" on the client-ops example.

- **`js.set_value(to, value)` — a field's live value from a client op
  (#374).** `on_client(:click, js.set_value("#notes", "Thanks for your
  order.").set_value("#template_key", "thanks"))` fills a field from text
  already on the page, with no clipboard and no round trip. It assigns the
  IDL `.value` of an `input`, `textarea` or `select` (never the attribute,
  never parsed as HTML; the value is stringified, `nil` and `""` clear), then
  dispatches one bubbling `input` when the value changed (for a
  `<select multiple>`, when its selection changed), so compute reducers
  and `reactive_show` react as if the user typed. It never dispatches
  `change` and never moves focus. A `select` selects the matching option; a
  file input accepts `""` only. A `contenteditable`, any other non-field, and
  a non-empty value for a file input warn and are skipped; `:root` raises at
  render. Actor-only: `on_client`, `reply.js` and a reducer's `$ops` (the
  compute builder gains `ops.set_value`) carry it, `broadcast_to(js:)`
  refuses it. `js.set_attr(…, "value", …)` is unchanged and still writes only
  the attribute. Client: +134 B gzipped in the default bundle, +117 B in the
  split core (on top of #369 and #370). Docs: the client-ops example.

- **`reactive_held_fields` — the action knows when a morph held a focused
  field over a changed server value (#370).** Since #338 a morph keeps the
  value of the field being typed in; when the render's value differs from the
  field's default, another tab changed it while the user typed, and the next
  save silently overwrote that change. The client now marks such a field
  `data-reactive-held` (kept through later morphs while focused) and
  dispatches a bubbling `reactive:held` with `{ name, theirs }`; a render
  equal to the default marks nothing. The root's next action request names its
  held fields in an `X-Reactive-Held` header (absent when nothing is held, so
  every other request is byte-identical), and `reactive_held_fields` in the
  action returns them (`[]` without the header), so the action can refuse or
  merge. The marks clear once the reply to the root's own request is applied
  (that reply never marks), or when a field is set back to its default; an
  error reply never marks and keeps them. Broadcast with
  `exclude: reactive_connection_id` (pgbus): without it (Action Cable), an
  echo of an older save landing after a newer reply can mark too. The
  header is untrusted: names only, capped, and filtered to the action's
  declared params. `run_reactive(form, :save, held: ["title"], …)` stands in
  for it in unit tests. Client: +534 B gzipped in the default bundle, +559 B
  in the split core (on top of #369). Docs: "Knowing what was held" under Morphing on the
  architecture page.

- **`keep:` on client ops — a morph no longer undoes them (#369).**
  `js.add_class("#item-2", "selected", keep: true)` (and `keep:` on
  `remove_class`/`toggle_class`, `show`/`hide`/`toggle`,
  `set_attr`/`remove_attr`/`toggle_attr`, in the Ruby builder and the client
  `ops` builder) records what the op left on each target — the class on or
  off, `hidden`, the attribute's value or its absence — and the client puts it
  back after Turbo morphs that element (a `reply.morph`, a
  `broadcast_to(…, morph: true)`, a page-refresh morph). A selection, an expanded row
  or a highlighted item now survives another viewer's broadcast. Classes and
  attributes no kept op touched still follow the render; a later kept op on the
  same class or attribute replaces the earlier one ("clear all, then select
  one"); an element a stream replaces starts clean. `broadcast_to(js:)` refuses
  `keep:` with an `ArgumentError`. Without `keep:` the wire is byte-identical.
  Client: +251 B gzipped in the default bundle, +247 B in the split core.
  Docs: "Keeping client state through a morph" on the client-ops example.

## [0.15.1] - 2026-10-12

### Added

- **Modal dialogs — `js.show_modal` / `js.close_dialog` and
  `data-reactive-modal` (#365).** `js.show_modal("#picker")` calls
  `HTMLDialogElement#showModal()`, so an `on_client` dialog gets the browser's
  top layer, focus trap, `::backdrop`, Escape and focus restored to the opener;
  `js.close_dialog("#picker")` calls `close()`. A dialog already open
  non-modally is reopened as a modal; a non-dialog target is skipped. A
  `dialog(open: true, data: { reactive_modal: true })` the server renders (a
  full page, a reply, a broadcast) is made modal at connect, after a morph and
  after a stream that brings a dialog; a morph that renders it without `open`
  closes it with `close()`, so the page behind is interactive again. Both ops
  are actor-only, refused by `broadcast_to(js:)` like `focus`. Client: +499 B
  gzipped in the default bundle, +425 B in the split core. Docs: "Modal
  dialogs" on the client-ops example.

- **`shortcut: "delete"` / `"backspace"` (#366).** `on(:remove_selected,
  shortcut: "delete")`, `"backspace"` and `"mod+backspace"` are accepted, on
  `on(...)` and `on_client(:keydown, ...)`. Stimulus's default key map lacks
  these keys (a `keydown.delete` filter throws "unknown key filter" at
  keypress), so such a shortcut renders a bare `keydown@window` descriptor and
  the client matches the chord itself, with the usual rules: prevented, this
  platform's `mod`, skipped while typing unless `in_editable: true`.
  `phlex/reactive/early` queues and prevents the chord before connect and leaves
  every other key alone (+134 B gzipped). `once:` raises on these keys. Existing
  chords render unchanged.

## [0.15.0] - 2026-10-12

### Added

- **Presence — `reactive_presence`, `presence`, `js.presence` (#358).** A
  roster component declares the presence stream it shows
  (`reactive_presence :viewers, state: { selected: :integer }, ttl: 45`) and
  reads it with `presence`: one peer per browser tab (`seat`, `member_id`,
  `metadata`, `state`), grouped by person with `members`, filtered with
  `where(selected: id)`. Tabs join on SSE connect, leave on disconnect and
  expire after `ttl:` seconds of silence; each change re-renders the roster for
  every viewer (one coalesced morph). Each tab's declared state is set with
  `js.presence(**state)` (through the generated `presence_set` action, typed,
  default-deny, and exempt from `verify_authorized` unless the component defines
  `authorize_presence_state!`) or `presence.set(**state)` from an action. The
  client marks this tab's element `data-reactive-presence-me` and the same
  person's other elements `data-reactive-presence-same-member`, and fires
  `reactive:presence` with the seats that joined and left. A new `presence`
  feature module (1.3 KB gzipped): the default client bundles it (+992 B), the
  split client fetches it only for a page with a presence root (+100 B in the
  core). Needs pgbus 0.18.1 or later; without it a presence root raises
  `Phlex::Reactive::ConfigurationError` at render. Create the table with
  `rails g pgbus:add_presence` (or upgrade it with
  `rails g pgbus:add_presence_seats`), return each viewer's identity from
  `config.streams_authorize` (with none, pgbus joins the connection to no
  roster), and run an ActiveJob adapter (joins, leaves and expiries render in
  `PresenceRenderJob`). A closed tab leaves within about a second.
  `ttl:` must be above pgbus's `streams_heartbeat_interval` (15 s by default). `js.presence` is refused on a broadcast, like `focus`. `reactive_presence_stream_name_for(record)` on the class gives a record's stream name, for a per-record check in `streams_authorize`. Docs: "Presence".

- **`shortcut:` on `on()` and `on_client(:keydown, …)` — page-level keyboard
  shortcuts (#357).** `on(:undo, shortcut: "mod+z")` binds a window keydown
  where `mod` is ⌘ on Apple platforms and Ctrl elsewhere (rendered as a meta
  twin and a ctrl twin; the client runs its platform's, the other is a no-op).
  The shortcut does nothing while focus is in an `input`, `textarea`, `select`
  or anything `contenteditable`, so native text undo keeps working
  (`shortcut: { keys: "esc", in_editable: true }` opts in), and a matching
  chord is `preventDefault`-ed before any `confirm:` dialog, also when pressed
  before the controller connects (`phlex/reactive/early`). `shortcut:` with
  `event:`, `window:` or `outside:`, a key outside Stimulus's default key map,
  or an `on_client` event other than `:keydown` raises `ArgumentError` at
  render. The inspector shows `keydown@window shortcut=mod+z`. `early.min.js`
  grows 195 B gzipped (1,491 B); the default client 177 B.
  **Compatibility:** `shortcut` is now a reserved keyword on `on(...)` and no
  longer passes through as an action param. `event: "keydown.meta+z", window:
  true` without `shortcut:` behaves exactly as before (never prevented, no
  editable guard).

### Fixed

- **A stream that renders into a connected root wires what its content needs
  (#356).** A root read its feature markers only at connect and after a morph
  of itself, so a `reactive_show` target, select-all/count group, filter,
  nested list, dirty field or paste trigger that an `append`, `prepend`,
  `update`, `before`, `after` or child `replace` brought into it stayed dead
  until the root reconnected. Now, once such a stream has rendered, the root
  re-runs the seeds of the features it has (a new show target takes the
  field's current value) and connects any feature its new content needs, in
  both clients; bindings and form also wire a binding whose gate reads true
  only then. As after a morph, this covers a root with an action token or a
  lazy shell; a tokenless, client-only root does not re-read. On the split
  client the stream's render waits for the module the content needs, as it
  already did for an incoming root, so the content lands wired; the wait is
  capped at 1 s, after which Turbo renders and the root connects the module
  when it arrives. A draft
  restore no longer marks fields `data-reactive-dirty` on a root that never
  opted into dirty tracking (one that only gates a paste trigger).

- **An editable is editable in an engine without `contenteditable="plaintext-only"`,
  however it reaches the page (#355).** Such an engine reads the server's
  `plaintext-only` as invalid, so the element cannot even be focused. The
  bindings feature switched it to `"true"` only when it connected, or after a
  morph of the root, which left an editable that a stream appended, a frame
  loaded or an unfocused morph rewrote uneditable. The runtime now does the
  switch with one observer, installed only in such an engine (elsewhere the
  probe is all that runs). Bundle: default +157 B gzip, split core +241 B,
  `features/bindings` -138 B.

## [0.14.4] - 2026-10-11

### Added

- **Sortable lists — `reactive_sortable`, `reactive_sortable_source`,
  `reactive_sortable_item` (#350).** Rows drag to reorder a list with a mouse,
  a finger (a 200 ms press) or the keyboard (Space picks up, arrows move,
  Space drops, Escape cancels, each step announced in the list's own
  translatable words), and one declared action receives `item`, `position`,
  `after` and `from` through the normal action pipeline (declare the ones you
  want in `params:`; undeclared ones are dropped). The row moves at once
  and goes back when the action fails or its reply does not render the list.
  Sortables of one `group:` exchange rows (`name:` and static `params:` for a
  kanban), and a `reactive_sortable_source` list's rows are copied in, routed
  to their own action with `from:`. `handle:`, `disabled:`, `busy:` and the
  `data-reactive-sortable-active` / `-dragging` / `-placeholder` styling hooks
  round it out. The client is a new `sortable` feature module, about 3.1 KB
  gzipped: the default client bundles it, and the split client fetches it only
  for a page with a sortable. `core.proceed` now resolves with the reply's
  HTML on success, so a feature can tell an applied reply from a failure. The
  Project board demo drags its cards. Docs: "Sortable lists".

- **`reactive_editable(:title)` — a contenteditable element as a first-class,
  plain-text field (#351).** The helper renders `name` (scope-aware),
  `contenteditable="plaintext-only"`, `role="textbox"`, `aria-multiline`,
  `aria-placeholder` and `data-reactive-placeholder` onto your own element. Its
  value is its text with line breaks as `\n` (folded to spaces when
  single-line). While it is focused a `reply.morph` or broadcast morph keeps its
  text and caret and still applies its attributes; unfocused, the server's text
  wins, and `data-reactive-morph-value` opts out. Paste and drop insert plain
  text (a handler, and a downgrade to `contenteditable="true"`, where the engine
  lacks `plaintext-only`); Enter runs `on_enter:` (a `js` chain or `:submit`)
  and is swallowed in a single-line field; Escape reverts to the last
  server-rendered text (`on_escape: :revert`). `reactive_dirty` diffs it against
  that text and `reactive_persist` drafts it with its line breaks. Bare named
  `[contenteditable]` elements keep the `textContent` reading. An editable that a
  stream appends into a root already on the page gets its keys and paste from
  its first focus (the root loads the bindings feature then, and on the split
  client the stream that brings it starts the import). Bundle: default
  +977 B gzip, split core +412 B, `features/bindings` +524 B.

## [0.14.3] - 2026-10-07

### Fixed

- **A `checked:`-only `reactive_show_targets` entry hides at zero boxes
  (#348).** `"#bulk-bar" => { if: { "ids[]" => { checked: 1.. } } }` was left
  visible once the owning root held no box of the group (the last ticked row
  stream-removed, or a morph that emptied the list), while
  `reactive_group_targets` beside it wrote 0. A target made only of `checked_*`
  terms is now always evaluated, as the in-root `reactive_show` and the server
  first paint already were. A target with any value term keeps the skip when
  none of its fields is owned.

## [0.14.2] - 2026-10-07

### Added

- **`on_client(…, detail: { success: true })` — run ops only when the event's
  payload qualifies (#346).** A binding can require top-level `event.detail`
  keys to strictly equal JSON scalars, so `on_client("turbo:submit-end",
  js.check_group("ids[]", false), detail: { success: true })` clears a bulk
  selection after a successful submit and keeps it after a failed one. A
  missing detail or key never matches; a miss runs no confirm and no
  `preventDefault`. Each binding record carries its own filter, so two bindings
  on one element can split success and failure. A non-scalar value, an empty
  Hash, or `detail:` with `once:` raises at render. Records without `detail`
  are byte-identical.

## [0.14.1] - 2026-10-07

### Added

- **`js.check_group(group, checked = true, global: false)` — "clear selection"
  without a controller (#342).** A client op that ticks or unticks every owned
  box of a checkbox group from any control (a bulk-action bar's ✕), dispatching
  `input` + `change` on each box it flips and re-syncing the header,
  `reactive_count`, `reactive_show` and `reactive_enable` once — the select-all
  header's own path. A nested root's boxes are left alone; `global: true` (a
  trigger outside the owning root) flips the group in every connected reactive
  root that owns boxes of it. Actor-only: `broadcast_to(js:)` refuses it. A form
  `reset` inside the root now re-syncs the group bindings and re-arms
  checked-count `reactive_on_complete` latches.

- **A count and an enable outside the root that owns the checkboxes (#343).**
  `reactive_group_targets("ids[]", count: "#bulk-count", enable: { "#bulk-archive" => 1.. })`,
  spread on the root that owns a checkbox group, drives outside, id-allowlisted
  elements: the ticked count as text, and `disabled` from an Integer (exact
  count), a Range (threshold) or a full conditions Hash. It is the count and
  enable sibling of `reactive_show_targets`, so a list that is its own reactive
  root can drive a bulk bar the page renders. Targets re-sync on every change,
  the header's flip, `js.check_group`, a morph of the owning root and rows
  added or removed; a non-id selector raises at render and is warn-skipped on
  the client. `reactive_group_target_attrs(group, :count)` /
  `(group, :enable, 1..)` give the outside markup its first paint from
  `reactive_values`.

## [0.14.0] - 2026-10-07

This section also covers 0.9.1 through 0.13.4, which were released without
changelog sections of their own.

### Added

- **Bulk-selection lists without a per-list controller (#319).**
  `reactive_select_all("ids[]")` makes a header box that ticks or unticks every
  owned box of the group (dispatching `input` and `change` on each one it flips) and shows
  checked / indeterminate / unchecked from the group. `reactive_count("ids[]")`
  writes the ticked count. `reactive_enable(if:/if_any:/unless:)` is
  `reactive_show`'s sibling that flips the element's own `disabled` (a button,
  a fieldset), with the same server first paint. The conditions language gains
  `{ checked: n }` / `{ checked: 1.. }` — the ticked count of a checkbox group,
  in every binding that takes conditions, evaluated for first paint from
  `reactive_values` (an Array of checked values, or a count). Rows appended or
  removed by a stream re-sync the header, the count, the show/enable bindings
  and show targets, and re-arm `reactive_on_complete` without firing it; a
  header sets every box before dispatching, so a count condition sees the
  final count; a nested root's boxes are never counted or flipped. `js.submit(to,
  submitter: "#delete-submit")` submits through that submit control, so its
  `name=value` posts; anything that is not a submit control of the form warns
  and falls back to a plain submit. The client grows by about 0.8 KB gzip
  (the default bundle 24,976 → 25,786 B).

- **`phlex_reactive:doctor` flags Falcon under `:thread` isolation (#321).**
  Falcon serves each request as a fiber on one thread, so under Rails' default
  `config.active_support.isolation_level = :thread` every piece of thread-keyed
  state (`CurrentAttributes`, `IsolatedExecutionState`, thread variables, the
  transactional-test connection lock) is shared between requests. A new
  `fiber_isolation` check fails when Falcon serves the app and the level is
  `:thread`, with the fix (`config.active_support.isolation_level = :fiber` in
  `config/application.rb`); it passes under `:fiber` and for Puma or any other
  server. The server is read from the bundle and the server constants already
  loaded, never by requiring one; when Falcon is bundled beside another server
  and is not the only server loaded, the line is advisory. The installation docs gain a
  "Running under Falcon" section.

- **A hotkey pressed before the controller connects is no longer lost (#303).**
  `phlex/reactive/early` now records `window:` triggers — how a hotkey is
  usually bound (`on(:toggle, event: "keydown.k", window: true)`,
  `on_client("keydown.k", …, window: true)`) — by a capture listener on
  `window`, and the controller replays them on connect. Such a keypress also
  wakes a dormant root. It is never prevented (a window binding is not prevented
  once connected either), and it is replayed only if the controller connects
  within 1.5 s of the keypress, or the early-event TTL if that is shorter.
  `outside:` triggers and non-bubbling events from inside the page are not
  recorded (Stimulus's window listener never hears the latter). Two roots
  sharing a hotkey both hear it, as they do once connected. `early.min.js`
  grows from 1,060 B to 1,296 B gzipped; its test budget moves from 1,100 to
  1,300 B. The replay side adds about 210 B gzipped to both the default bundle
  and the opt-in core.
- **`phlex_reactive:doctor` finds the early import anywhere and checks every import map (#307).** The dormant-roots check now scans every app JS entry and inline module scripts in `app/views` and `app/components` (naming the file), and a new advisory line per import map lacking the `phlex/reactive/early` pin; set `Phlex::Reactive.importmaps = -> { { "landing" => map } }` for maps outside `Rails.application.importmap`.
- **`reactive_lazy(cache:)` — privately cacheable lazy renders (#277).**
  `reactive_lazy cache: { max_age: 10.minutes }` (combinable with `on:` and
  `tag:`) renders a stable signed URL into the shell and the client GETs it; the
  new `GET /reactive/fragment/:id` answers `Cache-Control: max-age=…, private`
  with an ETag, so the browser reuses the fragment instead of asking again. With
  `on:` that is "load on first open, reuse across page views", and a refresh
  morph re-materializes from the browser cache. By default the reply says
  `Vary: Cookie`; define `reactive_cache_viewer` to key the URL on the viewer
  instead (needed for reuse across page views under Rails' cookie session store,
  whose cookie changes on every response) and `reactive_cache_version` to bust
  it. Every non-200 reply is `no-store`, a component without `cache:` is 404, the
  id is purpose-scoped (not an identity or defer token), a blank
  `reactive_cache_viewer` falls back to `Vary: Cookie` (never a shared anonymous
  key) and `u` is a keyed digest, a cacheable reply carries no `Set-Cookie` (a
  request during which any callback changed the session, set or consumed a
  flash, minted a CSRF token, or wrote a cookie is `no-store` instead; a filter
  can tighten the policy — `no_store`, `expires_now`, a shorter `max-age`,
  `must-revalidate`, and `max-age=0` means `no-store` — never loosen it; the
  ETag is the body only, so `etag { }` blocks do not apply to fragments), a redirected or non-turbo-stream reply is a failed load,
  and
  a render that embeds a form authenticity token is served `no-store`. New
  settings: `Phlex::Reactive.fragment_path` (if you change it, also render
  `<meta name="phlex-reactive-fragment-path">`), and
  `Phlex::Reactive.fragment_cache_max_age_limit` (1 hour). `phlex_reactive:doctor`
  checks the GET route. Not breaking: opt-in.

- **`reactive_lazy(on:)` — load on an event or on visibility (#276).**
  `reactive_lazy on: "panel:opened"` keeps the placeholder shell until that
  event reaches it (bubbling from inside counts), then fetches the real render
  once; `on: :visible` (or `on: { visible: "200px" }`) does the same when the
  shell first enters the observer region (the viewport, grown by any
  rootMargin). No request on page load, no re-arm after the
  replace, and no TTL: the shell carries the identity token and a
  framework-owned `__materialize` trigger, which the action endpoint answers
  with the real render (403 for components that aren't `reactive_lazy(on:)`).
  `action :__materialize` is now refused at declaration. A Turbo morph that
  turns the loaded root back into the shell re-materializes it at once, and a
  shell that is still unloaded after a morph is re-armed (a failed load's retry
  path). Plain `reactive_lazy` is unchanged.

- **`phlex/reactive/early`: triggers that fire before the controller connects
  are replayed, not lost (#273).** Import it eagerly
  (`import "phlex/reactive/early"`; the engine pins it with `preload: true`) and
  the `reactive` controller may load lazily: a click, submit, key or custom
  event that reaches an element-bound `on`/`on_client` trigger (not a `window:`
  or `outside:` one) before its root connects is
  queued — its native default stopped where the controller would stop it — and
  replayed once on connect. `:once` triggers replay once. Entries older than
  `Phlex::Reactive.early_event_ttl_ms` (10 s, read from
  `<meta name="phlex-reactive-early-ttl">`) or whose element left the page are
  dropped, with a warning under `data-reactive-verbose`. The module is under
  1.1 KB gzipped, asserted by a test. Every root now also sets
  `data-reactive-connected` and emits a bubbling `reactive:connect` event when
  its controller connects. Apps that never import `early` see no change beyond
  that event and attribute. If you add the import, remove any hand-written
  "wait for the controller, then dispatch" loop, or the trigger fires twice.

- **Dormant roots: mount the controller on first use (#274).**
  `reactive_dormant` (class-level, inherited) or `reactive_root(dormant: true)`
  / `reactive_attrs(dormant: true)` renders `data-reactive-dormant="reactive"`
  in place of `data-controller="reactive"`, so a root that only matters after a
  gesture neither mounts the controller nor, when it loads lazily, fetches it
  (68 KB minified, 20 KB gzipped). The first element-bound `on`/`on_client`
  trigger (not a `window:` or `outside:` one) wakes the
  root: `phlex/reactive/early` moves the identifier into `data-controller`
  (other controllers on the root stay connected) and the trigger is replayed
  once on connect. Requires `import "phlex/reactive/early"`;
  `phlex_reactive:doctor` lists the dormant components and whether it found
  the import. The actor's reply, a `reactive_lazy(on:)` materialize and the
  defer endpoint render the root awake; the page and broadcasts render it
  dormant, and a dormant render landing on an awake root is re-woken by the
  next trigger. A `reactive_lazy(on: "event")` shell can be dormant (the event
  wakes and loads it in one request); `on: :visible` cannot, and declaring both
  raises. Non-dormant roots render the same
  bytes as before. `early.min.js` grows 53 B (1,007 → 1,060 B gzipped; the test
  budget moves from 1,024 to 1,100 B).

- **`phlex_reactive:actions` tells a deliberate skip from a forgotten check
  (#278).** The `auth` column now has three states: `authorized*` (a call was
  detected), `skipped` / `skipped (class)` (declared `skip_verify_authorized`,
  per action or component-wide, inherited too) and `unverified` (neither).
  `UNVERIFIED=1` lists only the unverified rows. The JSON and the MCP
  `phlex_reactive_actions` / `phlex_reactive_find` tools add `authorization`
  (`detected`/`skipped`/`none`) and `authorization_skip` (`class`/`action`/`null`);
  `authorization_call_detected` stays for compatibility.

- **System-test helpers that count reactive requests (#279).**
  `reset_reactive_requests!`, `have_reactive_requests(n, kind: nil)` and
  `reactive_request_count` in `TestHelpers::System` answer "one request on
  first open, none after" without a fetch spy. The matcher waits until the
  layer is idle, then asserts the exact count (`kind: :action` or `:defer`),
  failing at once if the count overshoots. The client keeps per-kind totals on
  `<html data-reactive-requests>` only under the verbose gate (dev/test by
  default); production writes nothing.

- **Several `on_client` bindings on one element (#271).** Two `on_client`
  calls merged with `mix` now both work — e.g. a root that closes a menu on an
  outside click AND on Escape. Each call carries its own descriptor, flags and
  `confirm:`, and the client runs only the binding whose event (type, key
  filter, window-boundness) fired. An outside guard or confirm never leaks onto
  a sibling binding.

- **`toggle_attr(to, name, on, off)` — flip between two values (#271).**
  `js.toggle_attr("#trigger", "aria-expanded", "true", "false")` keeps a
  two-valued attribute (`aria-expanded`, `aria-pressed`, `data-state`) honest;
  an absent attribute becomes `on`. One value, or two equal values, raise at
  build time. Without values it is the presence toggle it always was.

- **`expanded:` on `show`/`hide`/`toggle` (#271).** `js.toggle("#menu",
  expanded: "#trigger")` writes the op's intended state into the trigger's
  `aria-expanded` (`show` → `"true"`, `hide` → `"false"`, `toggle` → the
  state after the flip: `"true"` when the target was hidden), before any
  transition. Resolved with the op's own scoping.

- **`reactive_listnav(focus: true)` — roving focus for menus (#271).** Spread
  on a `role="menu"` container: Arrow Down/Up move real focus among
  `[role=menuitem]` (wrapping), Home/End jump to the edges. Enter/Space stay
  native activation; Escape is the caller's `on_client("keydown.esc", …)`.
  Without `focus:` the helper is byte-identical to before.

- **`pending_template` — opt-in pending MARKUP for `reply.pending` (#249).** A
  row component that defines `pending_template` now has its markup swapped by
  `reply.pending` (a real "Queued" badge, a genuinely removed button), in
  addition to the #248 markers. The swap renders a memoized anonymous subclass
  whose `.name` is the row's own, so a row that signs its token still verifies
  on its next action; the memo resets on Rails code reload. A template that
  drops the row's `id` raises before anything is enqueued. Rows without the
  hook are byte-identical to before. The swapped markup is undone only by a
  settle that replaces or removes the row.

- **`bin/release` — the release front door, ported from pgbus.** Works out the
  next version (`patch` by default, `minor`, `major`, or an explicit `X.Y.Z`
  with an optional `v`), prints the commits since the last tag, and hands off
  to `rake release[X.Y.Z]` after a y/N confirm. `list` and `--dry-run` are
  read-only. It refuses to run off anything but a clean, up-to-date `main` —
  the rake task pushes `origin main`, so starting anywhere else either fails
  the push or ships whatever local commits happen to be sitting there — and
  refuses an existing tag unless `--force` (which maps to `release[X.Y.Z,force]`).
  It also warns when `version.rb` and the newest `v*` tag disagree.

- **Async-action lifecycle: `reply.pending` + `reactive_settle` (#248).** An
  action that *enqueues* work can now reply truthfully. The endpoint renders the
  reply inside the action's transaction while the queue publishes on commit, so
  any `reply.morph` after an enqueue is guaranteed to draw the pre-job world —
  rows still present, buttons still live — beside the "Queued 177" flash the
  same reply emitted. Apps worked around it with a `queued:` kwarg threaded into
  every row component plus a second render branch; ~60 lines per screen, and the
  page still never learned the outcome.

  `reply.pending(records, in: :collection, job:, args:)` — or the block form,
  `reply.pending(records, in: :collection) { MyService.call(...) }`, which every
  ActiveJob enqueued inside captures — marks the targets with
  `data-reactive-pending` + `aria-busy` (style it in one CSS rule), opens ONE
  shared durable subscription anchored on the container, and hands the
  fulfilment to your job. The job includes `Phlex::Reactive::Settles` and calls
  `reactive_settle { |s| s.remove(record) }` (also `replace` / `append` /
  `prepend` / `move(from:, to:)` / `count` / `flash` / `js` / `streams!`), which
  emits the row **plus** the count companion **plus** the 0↔1 empty-state
  toggle. `peers: true` broadcasts the same delta to the container's record
  stream for a second operator watching the batch.

  The handle rides **ActiveJob metadata**, so `perform`'s arity is untouched and
  every other caller of the same job — a nightly sweep, a webhook — runs
  unchanged with `reactive_settle` as a no-op. The `job:`/`args:` form narrows
  each job's handle to its own record, so a job that raises clears exactly that
  row's markers before re-raising for the retry policy. No client changes: the
  markers ride the existing `reactive:js` op lane and the subscription is the
  `reactive:defer` push-lane wire from #165.

- **`Phlex::Reactive::Collections` — the collection bookkeeping is now a public
  module (#248).** The count companion and the 0↔1 empty-state boundary used to
  live in `Response`'s privates, reachable only from `reply.*`, so a job or a
  broadcast had to re-derive them by hand and got the boundary subtly wrong.
  `Response.build_collection_*` now delegates, and the settle and broadcast
  paths read the same `count_refresh` / `empty_toggle` decisions — they cannot
  drift. No behavior change for existing `reply.append` / `reply.remove` calls,
  except that each delta now resolves the `size:` proc **once** instead of twice
  (one fewer query per add/remove, and the count companion can no longer
  disagree with the empty-state toggle it ships beside when a concurrent write
  lands between the two reads).

- **`Container.broadcast_collection_to(*keys, container:, in:, append:/prepend:/remove:)`
  (#248).** The broadcast-side counterpart of `reply.append` / `reply.remove`:
  the row **plus** the count companion **plus** the empty-state toggle, instead
  of the bare row `broadcast_to(append:)` emits. `coalesce:` applies to the
  aggregate streams only (idempotent replaces of stable targets), so a 177-row
  fan-out collapses to a handful of count refreshes; the row stream is never
  coalesced. Needs pgbus with zoolutions/pgbus#465 — a thread-local an older
  pgbus simply ignores, so it degrades to "chattier, equally correct" rather
  than breaking.

- **`Phlex::Reactive.settle_coalesce_window_ms` (50) and `.settle_capable?`
  (#248).** The window governs the aggregate (count / empty-state) streams on
  the peers path. `settle_capable?` reports whether `reply.pending` has a lane
  at all; without one it degrades to a plain enqueue (no markers, no lie) with a
  one-time warning. There is deliberately no `settle_token_ttl` — a settle has
  no pull lane for a token to govern.

- **`reactive_persist` drafts rich editors (#241).** A named `lexxy-editor`,
  `trix-editor` or bare `[contenteditable]` inside a `reactive_persist` root is
  now drafted and restored through its **own** value surface — the editor's
  `value` getter/setter (its serialized HTML, replayed through the editor's own
  sanitizing import: Trix `HTMLParser`, Lexxy `$generateNodesFromDOM` +
  sanitizer), a bare contenteditable's `textContent` — never `innerHTML`. The
  name resolves from the element's `name` attribute or, for Trix in the Rails
  `rich_text_area` shape, from the `input=`-paired hidden input (never a
  separate key). `restore: :blank` asks the editor whether it is empty (Lexxy
  `isEmpty`, Trix `editor.getDocument().isEmpty()`, an exact-string fallback),
  so an attachment-only server body is never overwritten. An editor not yet
  upgraded at connect (Trix defines its elements in a `setTimeout`; a lazily
  imported Lexxy) is restored once `customElements.whenDefined` resolves; a
  throwing setter never escapes `connect()` (one `console.info` under
  `Phlex::Reactive.debug`). The editors' own `lexxy:change` / `trix-change`
  events drive the debounced write (neither lets its native `input` bubble),
  and their toolbar chrome (Lexxy's code-language select and link `href`
  input, Trix's `trix-toolbar`) is never drafted. `fields:`,
  `reactive_persist_skip` (on the editor element) and nested-root ownership
  apply unchanged. The dummy vendors the
  real Trix 2.1.19 and Lexxy 0.9.31 and the browser suite drives both under
  Puma and Falcon.

- **`reactive_persist` — client-only localStorage drafts (#239).** "Don't make
  me start over": spread `reactive_persist(key:, ttl: 7.days)` on a root and
  the generic controller keeps a `localStorage` draft of every **owned**
  control — a debounced write on `input`, immediate on `change`, flushed on
  disconnect — and restores it on the next connect, **first** among the
  client bindings so `reactive_show` / `reactive_on_complete` (armed, never
  fired) / `reactive_filter` / a compute root read the restored values on
  first paint with no synthetic events. A draft lands only in controls the
  server rendered blank (`restore: :always` lets it win); a morph is never
  re-restored. Cleared by a successful `turbo:submit-end` of the containing
  form, `ttl` expiry, or the new actor-only `js.persist_clear` op;
  `js.persist_state(step: 2)` merges a flat state bag into the draft (restored
  as `data-reactive-persist-state` + the `reactive:persist-restored` event).
  `hidden`/`file`/`password`/`submit` controls, `reactive_persist_skip`
  markers and nested roots are never persisted; `fields:` narrows the set. Storage failures are silent (a `console.info` under
  `Phlex::Reactive.debug`). Works from `ClientBindings` (no token, no POST).

- **Dev-mode warning when a client op resolves zero targets (#237).** A client
  op that matches nothing is indistinguishable from a working no-op, and the
  three documented scoping traps — the nested-root ownership filter, a selector
  that matches the component's own root (root-scoped resolution never includes
  the root itself), and the op stream's default target scope — all present
  exactly that way. Now `verbose_errors` (on by default in dev/test) reaches
  the client as `data-reactive-verbose="true"` on reactive roots and on
  server-emitted `reactive:js` streams, and under that gate (or full
  `debug` mode) the interpreter `console.warn`s once per unique
  (op, selector, scope) naming the op, the selector, and the scoping root —
  plus the documented escape (`to: :root` / `global: true`) as a hint when the
  element exists in the DOM but sits outside the op's scope. Covers `on_client`
  ops, reducer `$ops`, `reply…js(...)` / `broadcast_js_to` streams (including a
  stream whose `target` root id has left the DOM), and busy/optimistic hint
  targets. Production (flag off) renders no attribute and stays byte-identical
  and silent; resolution behavior itself is unchanged everywhere.

- **`js.paste_into(selector)` — the clipboard-source trigger (#228).** A field
  whose real `<input>` is visually hidden (an OTP cell UI painted by a
  `reactive_compute` reducer) has no mouse-reachable paste path: right-click →
  Paste targets the decorative cells, never the off-screen input. One declared
  line — `button(hidden: true, **on_client(:click, js.paste_into("[name=code]")))
  { "Paste code" }` — replaces the bespoke Stimulus controller:
  - **The op** (the one async, value-reading member of the vocabulary): on the
    user's gesture it starts `navigator.clipboard.readText()` fire-and-forget
    (the browser's own permission UX — Chromium prompts, Safari shows its
    paste pill) and, when the read resolves, feeds the text through the
    **normal `input` pipeline** — set `.value`,
    dispatch a bubbling `input` (reducers / `reactive_show` /
    `reactive_on_complete` run exactly as if typed), then focus the field so a
    partial paste continues from the caret. A denied/dismissed read, empty
    text, or a missing API is a **silent no-op**; the op is fire-and-forget,
    so chained siblings never wait.
  - **Availability gating**: `on_client` marks a paste trigger with
    `data-reactive-clipboard`; on connect (and every `turbo:morph-element`)
    the controller sets `hidden = !available` on owned markers. Author the
    trigger `hidden` and it is revealed only where the Async Clipboard API
    exists — a dead button never shows in insecure contexts or webviews.
  - **Actor-only, default-deny**: `paste_into` joins `focus`/`focus_first`/
    `submit` in `BROADCAST_REFUSED_OPS` — `broadcast_to(js:)` raises
    (a broadcast that reads every subscriber's clipboard would be hostile);
    `reply.js` and gesture paths remain allowed.
  - Dummy flagship: the `VerificationCodeComponent` OTP field gains the
    hidden "Paste code" trigger — paste drives the otp reducer's normalize +
    `$ops` auto-submit end to end, with a real-browser system spec covering
    reveal-on-connect, dirty-paste auto-commit, partial-paste focus, and the
    denied-read no-op.

- **Reducer-emitted client ops (`$ops`), a `submit` op, and declarative
  `reactive_on_complete` (#226).** The "normalize on input, commit when
  complete" field (a one-time-code entry being the canonical case) is now
  declarable end to end, single- or multi-input, with no bespoke controller:
  - **`js.submit(to = :root)`** joins the op vocabulary: requestSubmit the
    target's own form (the target itself when it *is* a form, `input.form`
    for a control, else `closest("form")`). A real cancelable `submit` event
    fires, so it composes with native/Turbo forms AND
    `on(:save, event: "submit")` interception —
    `select(**on_client(:change, js.submit("form")))` is the one-line general
    autosubmit. **Actor-only like focus**: refused in `broadcast_to(js:)`
    (allowed in `reply.js`); `on_client(:submit, js.submit)` raises (it would
    re-fire itself).
  - **The reserved `$ops` reducer output**: a `reactive_compute` reducer may
    return `$ops` holding an op chain — built with the new immutable `ops`
    builder exported from `phlex/reactive/compute` (verbs mirror the wire op
    names) or a raw `[[op, args], …]` list — run through the same frozen
    client-op whitelist as a final phase after the write set settles.
    **Rising-edge, keyed on chain content, event-gated**: an identical chain
    never re-fires (a capped 7th keystroke can't re-submit), a changed chain
    fires again (per-digit focus advance across split boxes), and the
    connect/morph seed pass arms without firing (a validation-error re-render
    with a complete value never self-submits).
  - **`{ length: … }` in the ONE conditions language**: exact
    (`{ length: 6 }`) or Integer-Range length predicates for
    `reactive_show` / `reactive_show_targets` / `reactive_on_complete`,
    counted in **codepoints** on both sides (Ruby `String#length`, client
    `[...value].length`) — the shared parity fixture gains a multibyte proof
    vector.
  - **`reactive_on_complete`** — the zero-JavaScript declarative twin: the
    same `if:`/`if_any:`/`unless:` kwargs as `reactive_show` plus `run:` (a
    `js` chain, now buildable at class level, or an allowlist-checked raw
    list), emitted as one root attr and evaluated by the generic controller
    with the same rising-edge/arming semantics as `$ops`.
    `reactive_on_complete if: { code: { length: 6 } },
    run: js.dispatch("code:complete")` + `on(:verify, event: "code:complete")`
    is a complete auto-committing code field with no reducer at all.
  - Dummy flagships: `VerificationCodeComponent` (single input + `$ops`
    submit), `SplitCodeComponent` (six boxes: paste redistribution,
    reducer-driven focus advance, hidden joined-code output),
    `CodeCompleteComponent` (declarative, zero JS), and the
    `AutosubmitFilterComponent` select-driven GET filter — each with a
    real-browser system spec.

- **Instance-dynamic wire names — keyword escape hatches on the
  field-compiling helpers (#224).** A form builder's wire name is computed per
  instance (`user[tags]`), which the class-level `reactive_scope` compile can't
  express — the gap that forced phlex-forms' `tag_field` draft
  (mhenrixon/phlex-forms#6) onto raw data attrs. Every helper that compiles a
  field name now takes a verbatim keyword escape hatch (never re-scoped,
  validated at render, mutually exclusive with the blessed field form):
  `reactive_tags(name: "user[tags]")`, `reactive_filter(input: "#tags_query")`
  (a raw CSS selector — the deliberately **name-less** query input inside a
  real form, targeted by id, so it can never submit a stray param),
  `nested_field_name(:items, :qty, scope: "order")` (a per-call parent prefix
  that wins over `reactive_scope`), and
  `reactive_nested_list(:items, as: :json, name: "order[items]")` (the hidden
  JSON sync field, JSON mode only). Server-side sugar only — the client already
  resolves these attributes as arbitrary root-scoped selectors; the shipped
  wire for existing calls is byte-identical. Note: `reactive_filter(input:)`
  deliberately re-blesses the kwarg removed in #186 — the field form stays the
  blessed default, and a pre-0.10 `input:`/`option:` call shape is valid again
  with identical semantics instead of raising the removal error.

- **Project board — the kanban flagship demo (#216).** A live three-lane board
  on the docs site (`/docs/example-project-board`, `/demos/project-board`)
  composing the toolkit end to end: each card is its own nested reactive root
  (record + signed style state) whose move is ONE reply — the row's remove
  (its exit effect animates before the element leaves), a fresh-token append
  into the new lane (wearing its enter effect), and a `reactive:js` text-op
  stream repainting all three count badges — with the same delta broadcast to
  peers, actor echo excluded. Inline rename morphs in place, archive is
  confirm-gated + optimistic, per-lane composers flash on a blank title, and
  the effect-style picker (including `random`) rides signed state to drive
  per-call `effect:` overrides. Peer count badges stay live everywhere via
  `broadcast_to(js:)` — closing the stale-badge gap the team-inbox flagship
  documents — and empty lanes are pure CSS `:empty`, so the 0↔1 boundary
  needs no bookkeeping on either delivery path. Docs-app only; no gem code
  changes.

- **Reactive effects — animate enter/exit/update on every stream render (#215).**
  Opt-in at three levels, most specific wins: `Phlex::Reactive.effects = true`
  (or a `{ enter:/exit:/update: }` hash) is the global switch AND the app-wide
  default set; `reactive_effects enter: :slide, update: false` refines per
  component (`false` opts out entirely; declaring on a component also works
  standalone with no global switch); `effect:` on every stream builder, reply
  verb, and `broadcast_to` overrides one stream (`effect: false` suppresses a
  declared effect for that call). Five built-ins ship as an engine stylesheet —
  `stylesheet_link_tag "phlex/reactive/effects"` — fade/slide/scale/highlight/
  shake, all inside `prefers-reduced-motion: no-preference` and tunable via
  `--reactive-fx-*` custom properties; `:random` picks a built-in per
  application; custom effects take the `{ during:, from:, to: }` class-legs
  vocabulary (issue #186), Tailwind-friendly and stylesheet-free. On the wire
  the resolved hooks ride the component root as `data-reactive-effect-<hook>`
  attributes (omitted entirely when off — byte-identical to previous releases)
  and per-call overrides ride the `<turbo-stream>` element itself; ONE
  document-level `turbo:before-stream-render` interceptor animates replies AND
  broadcasts identically on Action Cable and pgbus. `remove` is special: the
  exit animation runs BEFORE the element leaves the DOM, awaited via
  `animationend`/`transitionend` with a computed-duration fallback hard-capped
  at 1s — and a zero computed duration (no effects CSS loaded) skips the wait
  entirely, so a missing stylesheet can never freeze a removal. Unknown names
  raise at class load server-side and warn-and-skip client-side (two-sided
  default-deny). Zero additional allocations per render with effects on (the
  resolved fragment is a per-class memo keyed on the config + registry
  generations); the render/token hot paths hold flat with effects off.

- **Confirm on the draft-row remove — `reactive_nested_remove(confirm:)` (#218).**
  `reactive_nested_remove` now accepts the SAME `confirm:` the other triggers
  (`on`/`on_client`) do — a static message String, or the conditional Hash form
  (`{ when: …, message: }` / `{ predicate: …, message: }`, #179) — routed through
  the shared `apply_confirm!` and gated client-side behind the same overridable
  `confirmResolver` (the styled-modal seam, #52/#55/#178). On accept it does the
  existing remove (a draft row leaves the DOM; a persisted row is `_destroy`-marked
  + hidden) and the existing JSON/attributes re-sync; on cancel, nothing. Per-row
  messages come for free — the confirm is a per-render string. Works in BOTH wire
  modes (`:attributes` and `as: :json`). No confirm: → the immediate-remove fast
  path, unchanged.

- **Fill-then-add for draft nested rows — `reactive_nested_add(:assoc, from:, clear:)` (#208).**
  The draft-rows primitive's add is *inline-edit* — it clones the template and
  focuses the new row's first field, so you type INTO the row. A common
  alternative puts the add controls OUTSIDE the row (a preset `<select>`, a
  typeahead, plain inputs) and "Add" **snapshots** those values into a new row,
  then clears them for the next entry. `from: { row_field => "#source-selector" }`
  seeds each cloned-row field from its source control's current value (matching
  the field by the same trailing-bracket-segment key inference JSON mode uses),
  keeps focus on the sources rather than stealing it into the row, and `clear:
  true` resets the sources (each via the set-value + dispatch contract, so dirty
  tracking and compute observe the reset). `from:` values are raw CSS selectors
  resolved within the reactive root (#15 ownership); an unresolved source or an
  unmatched row-field key is silently skipped (the row still adds). It composes
  with BOTH wire modes: the seeded values ride the renumbered `_attributes` names
  on submit (`:attributes`) and the end-of-add JSON sync serializes them
  (`as: :json`), with no extra wiring. The no-`from:` inline-edit default is
  unchanged. See the "Draft rows for a new parent" README section and the
  `/docs/example-draft-rows` page.

- **Multi-field cross-root targets — `reactive_show_targets` speaks the full
  conditions language (#209).** A `"#id"` KEY now takes an `if:`/`if_any:`/
  `unless:` conditions Hash, so an OUTSIDE element can show/hide from a
  COMBINATION of owned fields — `reactive_show_targets("#trade-warning" =>
  { if: { type: "trade", price: ..0 } })` — the last case that forced a
  bespoke two-field JS listener on otherwise-declarative forms. The client
  folds the target's DNF payload with the SAME per-term owned-field reads as
  an in-root `reactive_show` (missing owned field reads blank, fail-closed);
  a target whose referenced fields are ALL unowned is left alone (the
  single-field skip, generalized). Target-keyed and field-keyed entries mix
  in the ONE call per root (a field name may never start with `#`, so the
  key routes unambiguously); existing field-keyed calls emit a byte-identical
  wire. Declare-time validation stays loud: a bare value, unknown keys, or an
  empty conditions Hash under a `"#id"` key raises a guided `ArgumentError`.

- **JSON mode for draft nested rows — `reactive_nested_list(:assoc, as: :json)` (#208).**
  The draft-rows primitive (#208) posts standard Rails
  `accepts_nested_attributes_for` names. But many apps persist a "new parent +
  child rows" form by serializing the rows into ONE hidden field and
  `JSON.parse`-ing it in the controller — adopting the primitive meant rewiring
  that persistence path. `as: :json` removes the choice: the list keeps the same
  `<template>` row, `nested_field_name`, and add/remove triggers, but the generic
  controller now mirrors the surviving rows into a single hidden field as a JSON
  array on every add / remove / keystroke (the set-value + dispatch contract, so
  dirty tracking and compute still see it), inferring each JSON key from the
  trailing bracket segment of a row input's name
  (`order[line_items_attributes][3][quantity]` → `"quantity"`). A removed row
  leaves the array (an absent row IS the removal — JSON has no `_destroy`
  marker). The default (`:attributes`) is unchanged, so existing draft forms are
  byte-identical. See the "Draft rows for a new parent" README section and the
  `/docs/example-draft-rows` page.

- **Turnkey APM adapters — `Phlex::Reactive.apm = :appsignal` (#207).** The gem
  already emits `*.phlex_reactive` `ActiveSupport::Notifications` events (#107), but
  every reactive action still POSTs to the same endpoint, so an APM rolled all
  reactive traffic into one blurry `ActionsController#create` transaction and an
  action-body crash surfaced as an anonymous 500. One config line closes both gaps:
  - **`Phlex::Reactive.apm = :appsignal` (or `:sentry`, `:datadog`, or a custom
    object)** names each action as its own `Component#action` transaction/span in the
    APM, tagged with the component, action, and outcome. The vendor SDK is
    **runtime-detected** (`defined?(::Appsignal)` …) — never a gemspec dependency, the
    same optionality invariant as pgbus — so a set-but-absent SDK logs one warning and
    no-ops. A custom object need only respond to `record_action(payload, duration_ms)`
    and `record_error(error, payload)`.
  - **Action-body errors are reported with context.** A previously-uncaught error from
    an action body (a genuine 500, not a registered 4xx) is now OBSERVED at the
    endpoint: the `action.phlex_reactive` event is tagged `outcome: :error` (filling the
    #107 nil-outcome gap), the exception is reported to the APM adapter AND every
    registered `Phlex::Reactive.on_action_error { |error, ctx| … }` hook WITH the
    name-only `{ component:, action: }` context, the `error_flash` renders so the actor
    sees a flash on a crash (500s now flow through the same path the 4xx errors used) —
    and THEN the error is **re-raised unchanged**, so Rails' own error reporting and the
    app's middleware fire exactly as before. Each reporter is isolated: a broken reporter
    (or a raising `error_flash` lambda) can never turn one 500 into a different 500 or
    swallow the original. The status never changes; the existing 4xx rescues, their
    statuses, and their outcomes (`invalid_token`/`denied_undeclared`/`not_found`/
    `unauthorized`/`unverified`) are untouched. Payloads and error tags stay name-only —
    never the token, params, or state.

- **Draft nested-attribute rows — the "new parent + child rows" form (#208).**
  A collection whose PARENT isn't persisted yet (a new order accumulating line
  items) can't be a reactive collection — an unsaved parent has no gid to sign.
  The pre-save window is now a client-side primitive, the `reactive_tags`
  posture: `reactive_nested_list(:assoc)` / `reactive_nested_template(:assoc)`
  mark the container + the server-owned `<template>` holding ONE row's markup;
  `reactive_nested_add(:assoc)` clones it, swapping every `NEW_ROW` placeholder
  in the clone's `name`/`id`/`for` for a fresh unique index (clock-seeded
  monotonic — server-rendered `0..n` and same-millisecond double clicks can't
  collide) and focusing the new row's first field; `reactive_nested_remove`
  deletes a draft row from the DOM, or `_destroy`-marks + hides a row carrying
  a hidden `[_destroy]` input (an edit form's persisted row) so Rails destroys
  it on save. `nested_field_name(:assoc, :field, index:)` builds the
  scope-aware Rails wire name (`order[line_items_attributes][i][quantity]`).
  Zero round trips, no token (works in a `ClientBindings` component); the REAL
  form submit reconciles parent + rows in ONE request via
  `accepts_nested_attributes_for`. Several collections can share a root
  (association-keyed); the row markup is authored ONCE and serves the template,
  server-rendered edit rows, and the persisted `reactive_collection` flow.

- **`reactive_tags` — the tag-chip input primitive (#203).** The composed
  combobox/tags widget (preload suggestions, type to narrow, Enter/click to add,
  remove chips) with zero bespoke JavaScript and zero round trips. The value is
  FORM state in a hidden **comma-joined** field the root names
  (`reactive_tags(:tags)`, scope-aware like `reactive_filter`); the chip list is
  a client projection of that field, rebuilt per change by cloning a
  server-owned `<template>` chip (`textContent` writes only — never
  `innerHTML`). Three client-only triggers: `reactive_tags_add` (Enter adds the
  typed text — composed after `reactive_listnav`, a highlighted option wins and
  Enter never submits the enclosing form), `reactive_tags_option(tag)` (click a
  suggestion to add its declared tag), `reactive_tags_remove(tag)` (a chip's
  remove button; no arg inside the template — the client fills it per chip).
  Tags dedupe case-insensitively; a comma-separated paste splits; a declared tag
  containing a comma raises at render. Selected suggestions hide + mark
  `data-reactive-tags-selected` (`reactive_filter` keeps them hidden through
  re-filters) and resurface on removal; a morph re-projects the chips from the
  field's server value; every write dispatches a real `input` event on the
  hidden field so `reactive_dirty`/`reactive_show`/`reactive_compute` see it.
  Works in a token-less `ClientBindings` component — nothing here POSTs.

- **A global reactive-activity signal — the analogue of Turbo's progress bar (#201).**
  The client now maintains a document-level count of in-flight reactive operations
  across ALL roots — incremented when a dispatch round trip or a deferred render
  starts, decremented when it settles — and exposes it two ways:
  - a marker on `<html>`: `data-reactive-active` is present while the count is `> 0`,
    so CSS can drive a global spinner and code (or a test) can read "is the reactive
    layer settling?" without knowing about any individual root;
  - events on `document`: `reactive:busy` fires on the `0 → >0` edge and
    `reactive:idle` on the `>0 → 0` edge (edges only, each carrying `{ count }`), so
    an app can flip a spinner or gate an "unsaved changes" guard globally.

  Purely additive — every per-root marker/event (`data-reactive-busy`, `aria-busy`,
  `data-reactive-defer-pending`) is unchanged. A distinct attribute name
  (`data-reactive-active`, not the per-root `data-reactive-busy`) keeps the
  document-level signal unambiguous. `compute_seed` is not counted: `recompute()` is
  synchronous, so a seed settles inline with no async window to await.

- **`Phlex::Reactive::TestHelpers::System` — system/browser test helpers built on the
  activity signal (#201).** Opt-in and loaded only when Capybara is present (the same
  optional-require gate as the RSpec matchers), so it stays entirely out of the
  runtime path. Mix it into system examples:

  ```ruby
  RSpec.configure do |c|
    c.include Phlex::Reactive::TestHelpers::System, type: :system
  end
  ```

  - `wait_for_reactive` — block until the layer is idle (every round trip AND deferred
    render settled, the `<html>` marker cleared). The system-test twin of
    `wait_for_turbo`, which watches the Turbo progress bar, not a reactive morph/seed.
  - `have_reactive_value(id, value)` / `have_reactive_text(id, value)` — assert a field
    or a mirror/recap node by RE-RESOLVING it by id every poll, so a `reactive_compute`
    re-seed or a morph that replaces the node after the action returns can never raise
    `StaleReferenceError` or read a transient blank — the matcher waits for the value
    to settle.

- **Conditional confirm — warn only when the values look suspect (#179).**
  `confirm:` now takes a Hash for soft-validation-before-submit, so the dialog fires
  ONLY when the field values are wrong — instead of a hand-written submit handler that
  inspects fields and calls `confirm()` itself. Two forms, both evaluated client-side
  over the same collected fields `reactive_compute` reads:
  - **Declarative** — `confirm: { when: { total: 0 }, message: "Total is 0 — continue?" }`.
    `when:` reuses `reactive_show`'s conditions language verbatim: a scalar is equals,
    a `Range` is a threshold (`qty: 100..`), an `Array` is membership. Zero JS. The
    dialog fires when the condition MATCHES; a clean value submits silently.
  - **Named predicate** — `confirm: { predicate: "end_before_start", message: "…" }` for
    multi-field logic the single-field form can't express. Register a pure function at
    boot (`setConfirmPredicate("end_before_start", ({ starts_at, ends_at }) => ends_at < starts_at)`),
    the twin of `setComputeReducer`. An unregistered name warns and proceeds without a
    dialog. Works on `on(...)` AND `on_client(...)`. The predicate is soft-validation UX,
    **not authorization** — a user can bypass it and the action still hits the endpoint's
    real authorize/default-deny; never let it stand in for a server-side check.

- **`confirm:` on `on_client(...)` — themed confirmation for zero-round-trip client ops (#178).**
  The client-op path gains the SAME overridable `confirmResolver` gate `on(:action, confirm:)`
  has (#52/#55). A destructive-feeling client op (clear a draft, reset a form) gets the
  app's themed dialog with one line and no round trip:
  `button(**on_client(:click, js.text("#draft", ""), confirm: "Discard this draft?"))`.
  The gate lives in the user-gesture path (`runOps`), never in the shared op applier — a
  server-pushed `reactive:js` op stream must not prompt. `setConfirmResolver` now themes
  both paths at once.

- **CI transport verification matrix — the browser suite runs on Action Cable AND pgbus (#187).**
  The system job is now `server × transport` (Puma/Falcon × cable/pgbus). The pgbus
  cells add a plain `postgres:18` (pgbus vendors the PGMQ schema via its own
  migrations — no extension image) and set `TRANSPORT=pgbus`, so the existing browser
  suite proves the reactive round trip is transport-agnostic, and new `:pgbus`-tagged
  specs prove real cross-tab broadcast delivery + actor-echo exclusion over live
  Postgres SSE. `rake spec:system_matrix` runs the 2×2 locally (pgbus cells skip with
  a note when Postgres isn't reachable); `rake pgbus:prepare_test_db` sets up the DB.
  pgbus remains an optional, non-gemspec dependency — it is now a first-class *tested*
  transport, not a required one.

- **Compound & numeric `reactive_show` predicates — `all:`/`any:` and
  `gte:`/`gt:`/`lte:`/`lt:` (#176).** Value-conditional visibility now spans
  **more than one field** and **numeric thresholds**, staying inside the
  eval-free "declared literal predicate" contract. `all:` / `any:` fold a list of
  per-field terms (`{ field:, equals:/not:/in:/gte:/… }`) with one fixed
  connective — AND vs OR over the same literal vocabulary, no expression surface;
  one flat binding replaces wrapper-div nesting and is the only way to express OR.
  `gte:`/`gt:`/`lte:`/`lt:` compare `Number(value)` against a literal number baked
  into the binding (the RHS must be a real `Numeric` — a typo fails at render); a
  non-numeric field value is `NaN` → hidden, the safe reveal-on-threshold default.
  Numeric predicates work standalone, as a compound term, and inside a
  `reactive_show_targets` map. Malformed terms fold **false** (fail-closed:
  default-deny). The single-field `reactive_show(:field, equals:)` form is
  unchanged; the additions are backwards compatible.

- **Installable Claude debugging skill + `rails g phlex:reactive:claude` (#168).**
  The gem ships a `phlex-reactive-debugging` skill (the doctor → inventory → find
  → browser `report()` → MCP workflow + a failure table) under `lib/`, and the
  new generator copies it into a host app's `.claude/skills/` and writes the MCP
  server entry to `.mcp.json` — only when absent (it never rewrites an existing
  `.mcp.json`; it prints the snippet instead). A new **Debugging & tooling** docs
  page ties the four surfaces together; the security page documents
  `verify_authorized`; the instrumentation table gains the `:unverified` outcome;
  the README gains a Debugging & tooling section + the config rows.

- **On-demand client inspector — `phlex/reactive/inspect` (#168).** A standalone
  JS module (the `confirm.js`/`compute.js` precedent — **zero hot-path cost**, no
  edit to `reactive_controller.js`, loaded only when imported) that scans the live
  DOM and maps every reactive root + bound trigger back to the server
  `Component#action` names. From the browser console:
  `(await import("phlex/reactive/inspect")).report()` prints a `console.table` of
  every reactive root — its `id`, decoded token payload (component class, gid,
  state keys, token version — try/catch base64+JSON decode, degrading to
  `{ opaque: true }` on a Marshal-serialized payload), status attrs, triggers
  (action + event + params + debounce/throttle/confirm), client-only ops,
  computes, the `name`d fields the dispatch would collect, and the
  show/filter/text binding families. Triggers are scoped to the **nearest** root,
  so nested roots aren't double-attributed. The server↔client mapping is
  by-name: `scan()`'s `component` + trigger `action` strings are exactly the
  identifiers `phlex_reactive:actions` and the MCP tools list. Pinned by the
  engine (not preloaded); pure read, never mutates the page.

- **Read-only diagnostic MCP server (#168).** `bin/rails phlex_reactive:mcp`
  starts a stdio [MCP](https://modelcontextprotocol.io) server exposing five
  read-only tools — `phlex_reactive_doctor`, `phlex_reactive_components`,
  `phlex_reactive_actions` (optional `component:` filter), `phlex_reactive_find`
  (fuzzy search + Prism method source), `phlex_reactive_config` (redacted) — so
  Claude Code inside a host app can introspect the live reactive registry when
  debugging. The `mcp` gem is **optional and lazy**: it is NOT a gemspec runtime
  dependency; `Phlex::Reactive::MCP.load!` requires it on demand with a helpful
  message when missing (the pgbus pattern), and the gem-dependent tool tree stays
  out of the Zeitwerk autoloader — a host app without `mcp` boots and eager-loads
  unaffected. Every tool is read-only and non-destructive (no arbitrary-query or
  mutation tool) and reports names/paths/schemas only — never a token, secret, or
  runtime state; `phlex_reactive_config` never emits the verifier or
  `secret_key_base`. Consumer `.mcp.json`:
  `{ "mcpServers": { "phlex-reactive": { "command": "bin/rails", "args": ["phlex_reactive:mcp"] } } }`.
  Known constraint: stdio MCP needs a clean stdout — an initializer that `puts`
  breaks the transport (same caveat as pgbus).

- **verify_authorized runtime guard (#168).** New
  `Phlex::Reactive::Authorization` (fiber-local tracking window, method
  interception, the enforcement decision), `mark_authorized!` instance helper,
  the `skip_verify_authorized` DSL (registry #6, inherits like the other five),
  and `Phlex::Reactive.verify_authorized` / `authorization_methods` config
  (`defined?`-guarded so an explicit override sticks). See the breaking note
  above for the behavior and remedies.

- **Action inventory — `Phlex::Reactive::Inspector` + rake tasks (#168).** A new
  read-only introspection layer that answers "what reactive actions exist in this
  app, where are they defined, and is each authorized?" without grepping.
  `Phlex::Reactive::Inspector.components` discovers every constant-backed reactive
  component from the loaded `Streamable` registry; `.find(query)` fuzzy-matches
  one (exact > prefix > substring > subsequence, on both the demodulized and the
  full name). Each action reports its declared param schema, `file:line`, the full
  `def … end` source (extracted with **Prism**, degrading to `nil` on an
  unreadable/unparseable file — never raising), and a **heuristic** authorization
  status (a Prism scan for a configured authorization method or
  `mark_authorized!` in the body — advisory only, since a helper may authorize
  indirectly). Two shipped rake tasks surface it: `bin/rails
  phlex_reactive:actions` (plain-text table, `FORMAT=json` for tooling) and
  `bin/rails "phlex_reactive:find[query]"` (ranked matches; top match in detail
  with each action's method source). Output is names/paths/schemas only — never
  tokens, secrets, or runtime state (the instrumentation privacy contract
  extended to tooling). `Doctor` now delegates its `constant_backed_component?`
  filter to the Inspector so the endpoint-rebuild predicate lives in one place.

- **Deferred reply segments — `reply.defer` (#165).** An expensive part of a
  reply (a cross-aggregate rollup, a report) no longer stalls the actor's
  interaction: `reply.streams(cheap).defer(SessionTotals.new(workout:))`
  returns the cheap streams immediately and streams the real render to the
  SAME actor when it finishes. Keep-content default (the stale value stays
  visible, marked `data-reactive-defer-pending` + `aria-busy` for CSS
  shimmer); `placeholder: true` / a component swaps a skeleton in;
  `morph: true` morphs the arrival (the mode rides INSIDE the signed token).
  Transactional (the directive rides the post-commit reply — a rollback or a
  denied action leaks nothing), actor-scoped (peers keep `broadcast_*_to`),
  superseding (a newer action for the same target aborts the in-flight
  deferred render — no stale paint), and interactive on arrival (fresh action
  token). Delivery is transport-adaptive (`Phlex::Reactive.defer_transport`,
  default `:auto`): a parallel fetch to the new `POST /reactive/defer`
  endpoint everywhere (purpose-scoped, short-TTL defer token —
  `defer_token_ttl`, default 120s; `reply.defer` tokens are **actor-bound**
  to the requesting session so a leaked one can't be redeemed elsewhere,
  `reactive_lazy` shell tokens are unbound by necessity — they render
  before a session exists — with the TTL + `authorize!` as their bound;
  never interchangeable with action tokens),
  or a **durable pgbus one-shot stream + `DeferredRenderJob`** when pgbus's
  reactive Streams and ActiveJob are present (`defer_job_queue` config; the
  durable since-id replay closes the broadcast-before-subscribe race, and the
  broadcast tears down its own subscription). The push lane's one-shot queue is
  reclaimed by pgbus's age-based orphan-stream sweep (**pgbus ≥ 0.9.10**; run
  the Dispatcher with `streams_orphan_threshold` set); we never eager-drop it
  (that would reopen the delivery race). The one-shot key is sized to the live
  pgbus `queue_prefix` budget, so a non-default prefix can't overflow it; the
  render job broadcasts a cleanup on ANY failure so the actor's pending state
  always resolves. Every capability gap degrades to the fetch lane — the
  Action-Cable-or-pgbus invariant holds. **Profile first:** an app-side N+1
  looks exactly like framework lag; defer is for segments that are genuinely
  expensive after the synchronous path is cheap.

- **Lazy initial mount — `reactive_lazy` (#165).** The same machinery for the
  FIRST render (Livewire `#[Lazy]`): the page ships the component's
  placeholder shell (`deferred_placeholder`, or a built-in pending shell) with
  the defer token on the root; the client fetches the real content on connect
  AND after a Turbo page-refresh morph (so a lazy component survives a
  `turbo:reload`). `reactive_lazy tag: :tr` (etc.) ships a shell element that
  matches a `<tr>`/`<li>` root instead of an invalid `<div>`.
  Reactive-machinery renders (an action's self-replace, broadcasts, the defer
  endpoint/job) stay REAL, so actions never pay two round trips.

- **pgbus capability gates.** `Phlex::Reactive.pgbus?` and `.pgbus_streams?`
  (the documented broadcast-accepts-`:exclude` probe, now actually
  implemented) plus `.defer_push_capable?` for the defer push lane.

- **Client-side option filtering — `reactive_filter` (#163).** The other half
  of #72's combobox: **preload the options, type to narrow — zero round
  trips.** Spread `reactive_filter(input:, option:, group:, empty:)` onto the
  root and the generic controller shows/hides each option on every keystroke by
  a case-folded substring match against its `data-reactive-filter-text`
  haystack (falling back to the option's own text) — no POST, no token, no
  bespoke per-feature Stimulus controller. Optional `group:` collapses a header
  whose every contained option is hidden; optional `empty:` reveals a
  no-matches node at 0 visible. Selectors resolve within the root only (nested
  reactive roots untouched), state seeds at connect and re-applies after a
  morph, and blank selectors raise at render (a dead binding must fail loudly).
  Composes with keyboard nav and per-row selection: a filtered-out option also
  drops out of the Arrow-key path and loses its highlight, so Enter can never
  pick an invisible row — selection itself stays a signed `on(:select)` action.
- **Standalone combobox keyboard nav — `reactive_listnav` (#163).** The same
  Arrow/Enter/Escape wiring `on(…, listnav:)` appends, without the dispatch
  descriptor — for the preload-and-filter input that fires **no** action (an
  `on()` trigger would POST per keystroke). Spread
  `reactive_listnav("[role=option]")` onto the input; Enter still picks by
  clicking the highlighted option's own signed trigger.
- **Cross-root `reactive_show` targets — `reactive_show_targets` (#164).** A
  field can now drive the visibility of declared elements **outside** its
  reactive root — the nav tab, the panel in another tab pane, the sidebar note
  a mode selector governs — the visibility parallel to the #159 cross-root
  text mirror. The component that **owns** the field declares which outside
  ids it governs, spread on the root:
  `mix(reactive_root, reactive_show_targets(:mode, "#advanced-tab" =>
  { equals: "advanced" }, "#basic-note" => { not: "advanced" }))`. Same
  posture as `mirror:`: opt-in and declared, never implicit (a plain
  `reactive_show` stays root-isolated, #15 untouched); targets are **single id
  selectors only** — a class/compound selector raises at declare time AND is
  warn-and-skipped by the client (two-sided default-deny); the predicate is
  the same literal-only `reactive_show` vocabulary; the toggle is `hidden`
  only. The field read stays **owned** — you can only drive outside visibility
  from a field the declaring root owns. A target id not on the page is
  silently skipped (an unrendered tab pane is normal); the cross-root pass
  shares the owned-binding pass's field-read memo (one read per field per
  sync). No map declared → one `getAttribute` and out. **One call per root**:
  Phlex `mix` space-joins duplicate string data values, so a second call's
  JSON would corrupt the attr (the client warns and ignores it) — several
  fields go in one call via the hash form
  (`reactive_show_targets(mode: { … }, kind: { … })`).
- **Value-conditional visibility — `reactive_show` (#161).** The `x-show` /
  `data-show` / `wire:show` case — show/hide an element from a form field's
  **current value** — no longer needs a hand-written `change`-listener Stimulus
  controller. Spread `reactive_show(:mode, not: "off")` onto the element to
  show/hide (also `equals:` and `in: [...]`; `equals: true` reads a checkbox's
  checked state, a radio group reads the checked radio's value) and the generic
  controller toggles the `hidden` attribute on every `input`/`change` —
  client-only, zero round trip, no token. The predicate is a **declared literal
  match**, never an expression (no eval surface); exactly one predicate is
  enforced loudly at render; a missing field or malformed wire attr is
  warn-and-skipped (client-side default-deny). Visibility seeds at connect and
  re-syncs after a `turbo:morph-element`; a `reactive_compute` output write
  dispatches a real `input` event, so derived values drive visibility too.
  Ownership follows the nested-root rules (#15). Roots without a binding pay
  one connect-time probe — no new listeners, byte-identical wire.

- **Cross-root text mirrors + the `text` client op (#159).** A derived value can
  now be painted into a text node **outside** the computing component's reactive
  root — the read-only recap in another tab pane that previously forced a
  bespoke JS listener — with the library's default-deny posture intact:
  - `reactive_compute ..., mirror: { sum_total: "#sum_total" }` declares
    allowlisted cross-root text mirrors. Each compute pass paints every declared
    name into its document-wide **id** target(s) via `textContent`
    (change-guarded, never `innerHTML`, never blanks a name the pass produced no
    value for). The value comes from the reducer result, a just-written output's
    field, or a declared input's identity value — so it works with no reducer at
    all. Non-id selectors raise at declare time AND are warn-and-skipped by the
    client interpreter (two-sided default-deny). No `mirror:` → the wire is
    byte-identical to before.
  - `js.text(to, value, global: false)` — a new op that sets `textContent`
    (stringified; `nil` clears), available to `on_client`, `reply.js`, and
    `broadcast_js_to`. Strictly less powerful than `set_attr`; pair with
    `global: true` for the cross-root paint.
  - `global: true` is now honored on the `reactive:js` stream path: a single op
    can opt out of the reply's target-root scope to document-wide resolution
    (previously it was silently ignored when a `target` was set).

### Changed

- **The client ships as two entries: the default, one file with everything,
  and an opt-in core that imports feature modules on demand (#275). The
  default is unchanged: nothing to do when upgrading.**
  - **`phlex/reactive/reactive_controller` — the default — is still one file
    with the whole client in it.** Same specifier, same imports (Stimulus and
    the three override seams), nothing fetched on demand, every feature
    connected inside `connect()` as before. Existing importmap pins, bundler
    aliases and vendored copies keep working as they are. It contains no
    `import()` at all. It is 24,675 B gzipped, 2,403 B more than the 22,272 B
    it was before the split. The split first left it at 26,132 B; #305 builds
    it with `__SPLIT__` false, so the runtime imports every feature statically
    and calls it directly — no feature table, no loader, no `withFeature` —
    and recovers 1,457 B of that. What remains is how the features are written
    as modules (per-root state records where the controller had private
    fields, exported wrappers, the `core` handle), not the boundary between
    them. The budget test holds a 24,900 B ratchet; getting back to the
    22,700 B target (the pre-split size plus a loader's worth) is #310.
  - **`phlex/reactive/core` — new, opt-in — is the controller without its
    feature modules** (12,467 B gzipped). It imports a feature the first time
    something on the page needs it, by a literal bare-specifier `import()`:
    `phlex/reactive/features/persist` (3,210 B: `reactive_persist` drafts and
    rich-text editors), `…/defer` (2,846 B: `reply.defer`, `reactive_lazy`,
    `reactive_lazy(on:/cache:)`), `…/form` (1,015 B: dirty tracking,
    `warn_unsaved`, the paste-trigger gate), `…/bindings` (5,360 B:
    `reactive_show` and show targets, `reactive_on_complete`,
    `reactive_filter`, `reactive_tags`, nested rows and their JSON mode, the
    conditional `confirm:`), `…/compute` (2,084 B: `reactive_compute`,
    `reactive_text`, the connect-time seed), `…/effects` (1,693 B:
    `reactive_effects` and `dismiss_after`), `…/hints` (1,024 B: `optimistic:`
    and `busy:`) and `…/devtools` (1,589 B: the latency simulator, the
    zero-target warnings, the debug trace). The engine pins the core and every
    feature (`preload: false`) and precompiles them. An app imports it INSTEAD
    of `reactive_controller`, never both; loading both logs `the client was
    loaded twice`. The README's "The split client" section is the opt-in
    guide: what loads when, the trade-off, how to preload a feature, and the
    one prefix alias a bundler needs.
  - **The budget.** The epic's "core under 8 KB" became 10,240 B during the
    work. The honest moves — every feature out, the test seams out of the
    shipped build, the diagnostics into devtools, the conditional confirm and
    its DNF fold into bindings, the compute seam import into compute — leave
    the core at 12,383 B, 2,143 B over. The budget test holds the real size
    (rounded up to 12,500 B) as the ratchet and prints the target; the PR for
    the last phase lists what else could move and what each is worth. The
    epic's criterion is amended to the shipped number.
  - **Only with the split client:** the first root of a page load that needs
    a feature waits for its import (later roots and Turbo visits do not).
    While a draft-keeping root waits, nothing is drafted from the server's
    blanks, what the user changes is drafted when the module arrives (also if
    they leave the page first), a successful submit still forgets the draft,
    `persist_state` / `persist_clear` wait for the restore, and an action
    waits for the restore and posts the restored values — except when the
    module is slower than the feature timeout, fails to load, or the root
    leaves the page first. An `on:` event during a lazy shell's wait loads it
    exactly once afterwards; a `reactive:defer` stream is kept and applied. A
    stream that brings a page's first effect or dismissing flash — or swaps
    in a root that needs a module — waits up to a second for the imports, and
    the streams behind it keep their order; after that they render as they
    are, and the effects module sweeps up the flashes it missed when it
    arrives. A dirty-tracked form counts an edit made before its module
    arrived, but `warn_unsaved` does not prompt for a navigation in that
    window (preload `phlex/reactive/features/form` where that matters). A
    form's bindings and a compute root show the server's rendering until
    their module arrives, then seed from the fields as the user left them;
    both hold the root's requests until then. A trigger with a hint has its
    request wait for the hints module, then the hint applies and the request
    goes out once; a failure after a late apply still reverts it. A
    conditional `confirm:` asks once the bindings module can evaluate it.
    `enableLatencySim` / `disableLatencySim` are exported by
    `phlex/reactive/features/devtools` (the default client still exports them
    itself). `reactive:error` gains `kind: "feature"`, whose detail carries
    `feature`, `error` and a `phase` (one of `"load"`, `"timeout"`,
    `"connect"`, `"detect"`); a feature that failed to load stays failed until
    the page is reloaded.
  - **`controller.featuresReady`** is a promise that resolves once the
    features a root needs have connected. With the default client it is
    always already resolved. It never rejects.
  - A morph that adds a feature's marker to a connected, token-bearing root
    connects the feature (and, on the split client, loads it first).
  - The shipped builds no longer export the controller's `__…ForTest` seams
    (they remain in the source the JS suite imports).
  - `spec/javascript/bundle_budget.test.js` holds a ratchet on the default
    file, the core, each feature and the split total (31,204 B).
  - `rake bench:client` gains a `connect()` bench (2,000 roots), the one
    place a feature module adds work to every root.
  - Verified on Chromium (the browser suite, Puma and Falcon). Not run:
    Firefox or WebKit; a real importmap-rails app with Propshaft digests on
    the default entry (the docs site is one and its suite passes, but its
    network requests were not inspected); the per-root `connect()` bench on
    a quiet machine. A preloaded feature module (`preload: true`,
    `modulepreload`) removes the network wait, not the window: it connects
    in the task after `connect()`, and the first root's request gate applies
    for that moment.

- **`on_client` emits a binding record (#271).** `data-reactive-ops-param` now
  holds `{"on":…,"ops":[…], "window"?, "outside"?, "confirm"?, "confirmWhen"?}`
  instead of the bare `[[op, args]]` list, with every space written as
  `\u0020`. `on_client` no longer writes the element-wide
  `data-reactive-outside-param` / `-window-param` / `-confirm-param` /
  `-confirm-when-param` (`on(...)` still does). A hand-built legacy
  `[[op, args]]` attribute still runs, reading its flags from those params as
  before. **Upgrade note:** apps served by the engine's importmap pin get the
  matching client automatically; an app that bundles its own copy of
  `reactive_controller.js` must rebuild from the shipped source, or its
  `on_client` triggers go dead (the old client parses only arrays).

- **Client build toolchain: bun 1.3.14 → 1.4.0.** `.bun-version`, the root `engines.bun`
  floor, and the docs `packageManager` pin all move together. The shipped
  `*.min.js` / `.map` artifacts (and their vendored twins under
  `spec/dummy/public/vendor`) are rebuilt — the 1.4 minifier picks different
  local identifier names and sorts export lists, so the bytes differ, but the
  code is semantically identical (JS unit, request, and browser suites unchanged).

- **BREAKING: small sharp knives — the last 0.11 API-clarity pass (#186).**
  Four independent edges honed, one contract frozen:
  - **`reactive_filter` speaks fields, not selectors.** `reactive_filter(:q)` names the
    driving FIELD and compiles it to `[name="q"]` (scope-aware, like `reactive_field`
    from #184); `option:` defaults to `[role=option]`. The old
    `reactive_filter(input: "#search", …)` selector form raises a guided error. The
    client wire is byte-identical (it still receives selectors) — this is a server-only
    compile, no client change. `group:`/`empty:` stay opt-in (emit only when passed).
  - **`transition:` takes named legs.** `js.toggle("#x", transition: { during:, from:, to: })`
    replaces the positional `transition: [during, from, to]` array (which raises with the
    caller's values slotted into the named form). Compiles to the same wire array — zero
    client change.
  - **BREAKING: one registry reader — the plural frozen hash IS the fetch-one.** The seven
    singular getters (`reactive_action`, `reactive_action?`, `reactive_collection_def`,
    `reactive_collection?`, `reactive_compute_def`, `reactive_compute?`, and the bare
    `reactive_compute(:name)` GETTER form) are removed — each raises a guided error naming
    the hash form (`reactive_actions[:name]`, `reactive_actions.key?(:name)`,
    `reactive_computes[:name]`, `reactive_collections[:name]`). The resolved registries now
    come back FROZEN — they are the memoized dispatch table, so mutation raises `FrozenError`
    and can never corrupt default-deny. The `reactive_compute :name, inputs:, outputs:`
    SETTER is unchanged.
  - **`reply.append`/`reply.prepend` accept row kwargs (non-breaking).** Extra kwargs
    (`reply.append(item, to: :items, autofocus: true)`) now thread through to the row
    component's initializer (`ItemRow.new(item:, autofocus: true)`). Additive — no-kwarg
    calls are unchanged.
  - **`defer.phlex_reactive` joins the frozen instrumentation contract (non-breaking).**
    The deferred-render endpoint's `ActiveSupport::Notifications` event now has a
    request-spec contract test driving all five outcomes (`ok`/`no_content`/`invalid_token`/
    `not_found`/`unauthorized`), freezing its `{ component:, outcome: }` payload shape (a
    rename fails CI, like `action`/`render`/`broadcast`). Documented in the README
    instrumentation table and the observability section of the performance docs page.

- **BREAKING: one `broadcast_to` — verbs as kwargs, components as payloads (#185).**
  The 11 `broadcast_*_to` / `broadcast_*_to_each` methods collapse into ONE
  `broadcast_to` where the verb is a kwarg and its value is the payload:

  ```ruby
  # before                                          # after
  Item.broadcast_replace_to(@list, :todos,          Item.broadcast_to(@list, :todos,
    model: @todo, morph: true)                        replace: @todo, morph: true)
  Row.broadcast_append_to(@list, target: t,         Row.broadcast_to(@list, append: item, target: t)
    model: item)
  Counter.broadcast_replace_to_each(keys,           Counter.broadcast_to(each: keys, replace: counter)
    model: counter)
  Badge.broadcast_js_to(user, :alerts, ops)         Badge.broadcast_to(user, :alerts, js: ops)
  ```

  A Hash payload is the component's init kwargs verbatim (`update: { room:, author: }`),
  killing the old `**options` collision (a component with an init kwarg named
  `target`/`morph`/`exclude` is broadcastable again). Payloads can be BUILT
  components, and the new module-level `Phlex::Reactive.broadcast_to(@list, :todos,
  update: TodoCount.new(...), target: "todos-count")` broadcasts a NON-Streamable
  component (a count badge) — instrumented — without hand-rolling the raw channel +
  render. Self-targeting verbs (`replace:`/`remove:`) require a Streamable payload
  (its `#id` is the target); container verbs (`update:`/`append:`/`prepend:`) take any
  component. Every removed method raises a guided error printing the `broadcast_to`
  rewrite. `exclude:`/`visible_to:` still thread to pgbus through the capability-gated
  thread-local path — unchanged (verified against pgbus 0.11.0).

- **BREAKING: `to_stream_morph` is removed — morph is a kwarg (#185).**
  Use `to_stream_replace(morph: true)` (byte-identical wire). `reply.morph` /
  `reply.replace(morph: true)` are unchanged.

- **BREAKING: forms & fields — scope everywhere, one dirty declaration, named schemas (#184).**
  - **`reactive_scope` extends to `reactive_field` and the param unwrap:** a scoped
    field emits `name="scope[field]"` and the endpoint peels one scope level, so the
    schema stays flat. A schema nested under the scope key raises a guided
    `ArgumentError` from BOTH the `action` macro and `reactive_scope` (either
    declaration order).
  - **One dirty declaration — `reactive_dirty`:** `reactive_dirty warn_unsaved: true`
    (class-level) and `reactive_dirty only: %i[title]` replace
    `reactive_root(track_dirty:, warn_unsaved:)` + `reactive_field(dirty:)`. The
    removed kwargs raise guided errors; the emitted DOM is unchanged (zero client
    change).
  - **Named param schemas — `Phlex::Reactive.param_schema`:** register a reusable
    schema in an initializer (`param_schema :todo, title: :string, …`) and resolve it
    with `action :save, params: :todo`, or compose with `{ **param_schema(:todo), … }`.
    Frozen after boot (the `param_type` precedent); an unknown name lists the
    registered ones. `params:` still takes a Hash.
  - **One binding helper:** `reactive_input` / `reactive_select` are removed — use
    `input(**reactive_field(…))` / `select(**reactive_field(…)) { … }` /
    `textarea(**reactive_field(…))`. The stubs raise the rewrite.

- **BREAKING: `reactive_compute` is scope-aware, root-bound, and permit-shaped (#183).**
  - **Bind + listen at the root:** `reactive_root(compute: :name)` emits the compute
    descriptors AND the `input->reactive#recompute` delegation, so fields carry
    ZERO per-field wiring. Conditional binding collapses to one expression
    (`reactive_root(compute: (:split unless @order.persisted?))`; `nil` = no binding).
    `reactive_compute_attrs(...)` raises a guided error naming the new form.
  - **Scope-resolved names:** under `reactive_scope :order`, a bare compute input/
    output `cash` resolves as `[name="order[cash]"]` client-side (the same
    convention `reactive_show`/`reactive_field` use); a bracketed literal passes
    through unscoped.
  - **Permit-style inputs:** `inputs: [:qty, title: :string]` — bare symbols default
    to `:number`, a trailing Hash types the exceptions. The old array form
    (`%i[a b]`) and hash form (`{ a: :number }`) are degenerate cases (zero shim,
    byte-identical wire).
  - **Sinks declare themselves:** every reducer result key paints into any matching
    sink — an owned field iff in `outputs:` (the allowlist), any owned
    `reactive_text` node by presence, any declared `mirror:` id. An `outputs:` entry
    that existed only to reach a text node is now redundant (old declarations keep
    working). `reactive_text(:name)` with no explicit initial seeds its first paint
    from `reactive_values` when covered.

- **BREAKING: `reply` is the only door — the `Response` class verbs are removed (#182).**
  `Phlex::Reactive::Response.replace(self)` / `.morph` / `.update` / `.remove` /
  `.redirect` / `.with` / `.streams` (and the collection class methods) are removed
  as public entry points — each raises a guided `ArgumentError` naming the
  `reply.<verb>` rewrite. Actions return `reply.<verb>` (the subject-bound door added
  earlier); the immutable `Response` value object and its instance chain
  (`.flash`/`.stream`/`.also`/`.js`/`.defer`) are unchanged, so the endpoint reads it
  exactly as before. One concept, one entry point.

- **BREAKING: reactive-collection replies read as Ruby — `to:`/`from:` keywords (#182).**
  The collection name moved from a leading Symbol to a keyword, and the `UNSET`
  sentinel that overloaded `reply.remove` is gone (dispatch keys on `from:`'s
  presence):

  | Before (removed) | After |
  |---|---|
  | `reply.append(:items, item)` | `reply.append(item, to: :items)` |
  | `reply.prepend(:items, item)` | `reply.prepend(item, to: :items)` |
  | `reply.remove(:items, id)` | `reply.remove(id, from: :items)` |
  | `reply.remove` (bare) | `reply.remove` — unchanged (removes self) |

  A Symbol in the model position (the old shape) raises a guided rewrite.

- **BREAKING: one flash contract — `flash_component` is a callable (#182).**
  `Phlex::Reactive.flash_component` is now a lambda the app owns, so the gem no
  longer guesses your component's kwargs (the old hardcoded `new(level:, content:)`
  collided with real flash components):

  ```ruby
  # before: Phlex::Reactive.flash_component = MyFlash   (gem calls MyFlash.new(level:, content:))
  # after:
  Phlex::Reactive.flash_component = ->(level, content) { MyFlash.new(level:, message: content) }
  ```

  Assigning a Class raises a guided error printing the one-line lambda. The internal
  flash builders (`flash_stream`/`flash_html`/`default_flash_html`) are now private.

- **BREAKING: `also_update` / `also_replace` collapse into one `.also` (#182).**
  The lying `html:` kwarg (it accepted components too) and the per-companion method
  choice are gone:

  ```ruby
  # before
  reply.replace.also_update("page_heading", html: @account.name)
  reply.replace.also_replace(SummaryCard.new(account: @account), morph: true)
  # after
  reply.replace.also(page_heading: @account.name)                        # target => content
  reply.replace.also(SummaryCard.new(account: @account), morph: true)    # a component at its own id
  ```

  String content is HTML-escaped, component content rendered — the escaping contract
  is verbatim. `also_update`/`also_replace` raise guided rewrites.

- **BREAKING: the `flash_builder` / `reset_flash_builder!` aliases are removed (#182).**
  They were "permanent aliases" for `stream_builder` / `reset_stream_builder!` that
  contradicted the clean-break rule. Each old name now raises a guided `NoMethodError`
  naming the real method.

- **BREAKING: ONE pending-state vocabulary — `busy:` replaces `loading:` / `disable_with:` (#181).**
  A trigger's declarative pending affordance is now a single `on(…, busy:)` kwarg
  that shares `optimistic:`'s key vocabulary and normalizer — the only difference
  is the lifecycle (`busy:` reverts on **settle**, `optimistic:` on **failure**).
  `busy:` takes a **String shorthand** (`busy: "Saving…"` ≡ `{ disable: true, text:
  "Saving…" }`) or a **Hash** with the same keys as `optimistic:`
  (`add_class:`/`remove_class:`/`toggle_class:`/`hide:`/`show:`/`disable:`/`text:`/`to:`).
  The removed `loading:` (with its odd `class:` key), `disable_with:`, and the
  `on(…, listnav:)` kwarg each raise a **guided `ArgumentError`** printing the exact
  rewrite. Combobox keyboard nav is now the standalone `reactive_listnav` (composed
  via `mix`), which defaults its option selector to `[role=option]`. Migration:

  | Before (removed) | After |
  |---|---|
  | `on(:save, disable_with: "Saving…")` | `on(:save, busy: "Saving…")` |
  | `on(:save, loading: { disable: true, class: "opacity-50", text: "Saving…" })` | `on(:save, busy: { disable: true, add_class: "opacity-50", text: "Saving…" })` |
  | `on(:search, event: "input", listnav: "[role=option]")` | `mix(on(:search, event: "input"), reactive_listnav)` |

  The wire attribute is renamed `data-reactive-loading-param` → `data-reactive-busy-param`;
  the client keeps a **read shim** for the old attribute for one minor so an
  in-flight page rendered by the previous gem across a deploy keeps its affordance.

- **BREAKING: `reactive_show` speaks ONE conditions language — `if:`/`if_any:`/`unless:` (#180).**
  The four accreted dialects (the positional-field predicate kwargs
  `equals:`/`not:`/`in:`/`gte:`/`gt:`/`lte:`/`lt:`, the `all:`/`any:` term
  arrays, and the `{ equals: … }` target predicate hashes) are **removed** and
  replaced by a single Ruby-native language: a **Hash is an AND**, an **Array is
  membership**, a **Range is a threshold**, `if_any:` is OR-of-AND (one level of
  disjunction — the distributive-law killer), and `unless:` negates. Each removed
  form raises a **guided `ArgumentError`** printing the exact rewrite. Migration:

  | Before (removed) | After |
  |---|---|
  | `reactive_show(:mode, not: "off")` | `reactive_show(unless: { mode: "off" })` |
  | `reactive_show(:gift, equals: true)` | `reactive_show(if: { gift: true })` |
  | `reactive_show(:size, in: %w[l xl])` | `reactive_show(if: { size: %w[l xl] })` |
  | `reactive_show(:qty, gte: 10)` | `reactive_show(if: { qty: 10.. })` |
  | `reactive_show(:amt, gt: 5000)` | `reactive_show(unless: { amt: ..5000 })` |
  | `reactive_show(all: [{ field: :a, equals: "x" }, …])` | `reactive_show(if: { a: "x", … })` |
  | `reactive_show(any: [{ field: :a, equals: "x" }, …])` | `reactive_show(if_any: [{ a: "x" }, …])` |
  | `reactive_show_targets(:m, "#id" => { equals: "x" })` | `reactive_show_targets(:m, "#id" => "x")` |

  New alongside it: **`reactive_values`** computes each binding's first-paint
  `hidden:` server-side (no per-section mirror method, no flash);
  **`reactive_scope :form`** lets bindings use bare field symbols
  (`[name="form[field]"]` on the client); **`disable: true`** disables a hidden
  section's own controls so a switched-away value never submits. The wire is now
  ONE DNF shape (`data-reactive-show='{"any":[[term,…],…]}'`); the client keeps
  legacy read arms for one minor (deploy overlap), removed in 0.11.

- **`Phlex::Reactive::ClientBindings` — a blessed client-only include (#180).** A
  view that only shows/hides, filters, or computes client-side (no server
  actions, no token) includes this instead of the full `Component`. It does NOT
  pull in `Streamable` (so it never clobbers an app's own `replace`/`to_stream_*`
  concern) or the token machinery — a token-less `reactive_root` with no `#id`
  requirement, invisible to `phlex_reactive:doctor`. The full `Component`
  includes it (one implementation), then layers Streamable + Identity on top.

- **Automatic token refresh — `reply.with` and `reply.streams` converge (#180).**
  The action endpoint now appends a `reactive:token` refresh stream automatically
  whenever a reply does not re-render the component's root, instead of prepending
  a full self-replace that could clobber a live input. Picking `.streams` vs
  `.with` to keep the signed token fresh is no longer a correctness decision — a
  companion-only reply refreshes the token either way.

- **BREAKING: `verify_authorized` is ON by default (#168).** A reactive action
  that completes **without any authorization call now raises**
  `Phlex::Reactive::AuthorizationNotVerified` — **rolling back the transaction**
  (fail-closed, stronger than Pundit's after-the-fact check). This is the
  presence-side complement to `authorization_errors`: a forgotten `authorize!`
  becomes a loud 500 your error tracker sees, not a silent hole. The guard
  detects a call to any `Phlex::Reactive.authorization_methods` name
  (default `%i[authorize! authorize allowed_to?]` — Pundit/CanCanCan/ActionPolicy)
  **or** `mark_authorized!`, made anywhere during the action (a helper the action
  calls counts too). **Three remedies** for each action:
  1. call your authorization method (`authorize! @record, :update?`);
  2. call `mark_authorized!` after a bespoke check the interceptor can't see;
  3. declare `skip_verify_authorized` (whole component) or
     `skip_verify_authorized :action_name` (specific actions) for an
     intentionally public action.
  Turn it off globally with `Phlex::Reactive.verify_authorized = false` (the
  install-generator initializer documents the knob). The `action.phlex_reactive`
  instrumentation event gains a new `:unverified` outcome. A new **advisory**
  doctor check flags mutating actions with no detected authorization call
  (heuristic — a helper may authorize indirectly; never a hard fail).

### Fixed

- **`reply.morph` no longer overwrites the field being typed in** (#338).
  Turbo's stream morph runs Idiomorph without `ignoreActiveValue`, so when a
  debounced save's render carried a different value — normalised by the
  server (`"Hello "` saved as `"Hello"`) or stale because the user kept typing
  during the round trip — the focused field took it, and the next keystrokes
  landed after it (`"Helloworld"`). Present since `reply.morph` (#28), so in
  0.13.4. The client now holds the value of a focused `<input>`/`<textarea>`
  inside a reactive root through any morph (it cancels
  `turbo:before-morph-attribute` for `value` on that field, which Idiomorph
  honours for the attribute and the property) and writes the render's value as
  the field's new default itself, so dirty tracking still re-scans against the
  saved value. Unfocused fields, every other attribute (a root's token
  included), and morphs outside a reactive root are untouched. A field that
  must be rewritten while focused (a formatter) opts out with
  `data-reactive-morph-value`.

- **`reactive_scope` with a flat schema receives its fields from a real browser
  (#337).** The client's default JSON body keeps each field's bracketed name as
  one key (`"todo[title]"`), and the endpoint looked for the scope key (`todo`)
  before expanding those names, so it peeled nothing and the flat schema
  (`params: { title: :string }`) dropped every field. Only the multipart body,
  which Rails expands itself, worked; a request spec posting a nested hash
  passed. The endpoint now expands first and then peels, so both encodings
  give the action the same params, and `verbose_errors` no longer reports
  `todo[title]` as dropped. Bare params posted beside the scoped fields (a
  trigger's `on(:save, note: "x")`, an unscoped file input) now stay next to
  them on both encodings, where the multipart path used to drop them; an
  explicit `on(...)` param wins over a scoped field of the same name, as it
  does on the client. Only declared params still reach the
  action. Present since `reactive_scope` landed in 0.11.0 (#184), through
  0.13.4.

- **A `transition:` on show/hide/toggle no longer ends when a child's
  animation or transition does.** `runTransition` had the settle bugs #296
  fixed in effects: a descendant's bubbling `animationend` consumed its
  `{ once: true }` listener and stripped the `during`/`to` classes early, and
  a CSS transition's own `transitionend` was never listened for. Only the
  element's own end event (or the fallback) settles it now, and settling
  removes both listeners. In a hidden tab the fallback already cleaned up (it
  never waited on a frame), but the late frame then re-added `to` for good;
  cleanup now cancels that frame and clears `from` too. Rapid show/hide on one
  element no longer lets a superseded run's late cleanup strip the new run's
  classes: a new run settles the live one first (its classes, timer,
  listeners and frame). And the fallback is no longer a fixed 350 ms that cut
  longer transitions short: it follows the element's computed
  transition/animation durations (times an animation's iteration count) plus
  delays (+50 ms), with 350 ms as the floor and a 5 s cap.

- **A custom-legs exit effect no longer waits for a background tab to become
  visible (#295).** The legs choreography awaited an animation frame before
  any timeout was armed, so in a hidden tab (no `requestAnimationFrame`) the
  removal, and every stream behind it, stalled. The frame wait now races the
  1 s settle fallback.

- **An effect no longer ends when a child's animation or transition does
  (#296).** `animationend`/`transitionend` bubble, so a descendant finishing
  first cleared the container's effect class (and released an exit's removal)
  early; settling also left the other end listener attached. Only the
  element's own end event settles it now, and settling removes both listeners.

- **A JSON-mode nested row serializes what a real submit would carry
  (#299).** The row object behind `reactive_nested_list(as: :json)` and the
  per-row confirm `%{field}` interpolation now takes only the checked radio
  of a group (it took the last in DOM order), skips a nested reactive root's
  controls, and skips disabled controls (so `reactive_show(disable: true)`
  keeps a hidden field out of the JSON). A radio group with nothing checked,
  like a disabled control, now leaves its key out; a confirm `%{field}` for
  such a key stays literal.

- **A single `<select>` with no `selected` option no longer reads as dirty
  (#297).** The browser selects its first enabled option while that option's
  `defaultSelected` stays false; dirty tracking now compares a one-row single
  select against its reset state (the last `selected` option, else the first
  enabled one — an option inside a disabled `<optgroup>` is not enabled).
- **Two dirty `warn_unsaved` roots prompt once per Turbo visit (#298).** The
  first dirty root to see a `turbo:before-visit` asks; the others skip that
  event, and any dirty root's decline still vetoes the visit.

- **A token an outside morph brings wins over the cached one (#301).** After a
  morph or update reply the controller kept the token it cached from that
  reply, so a later broadcast, page refresh or dormant morph-back that morphed
  the root in place with markup signed for another state was ignored, and the
  next action ran against the old state. The controller now drops its cached
  token whenever `data-reactive-token-value` changes (Stimulus'
  `tokenValueChanged`, which also fires on a reconnect after such a change).

- **A pushed deferred render stays pending until it arrives (#292).** The
  client settled a `via="stream"` defer on any turbo-stream to its target, so
  an unrelated update of that element before the job's broadcast released the
  guard (and the activity count) early. Only the job's removal of
  `reactive-defer-src-<target>` settles it now.

- **A morph inside a loading lazy shell no longer restarts its load (#294).**
  `turbo:morph-element` bubbles, so a morph of any descendant re-probed a
  `reactive_lazy` shell and aborted its in-flight fetch for a new one. Only a
  morph of the shell's root re-probes now.

- **A `hide:`/`show:` hint no longer flips a target that was already in that
  state (#300).** A `busy:` or `optimistic:` `hide:` aimed at an
  already-hidden element revealed it when the request settled (or failed), and
  a `show:` on a visible one hid it. hide/show now undo only what the hint
  changed, like the class ops.

- **Subclasses of a reactive component appear in the actions inventory
  (#302).** A subclass inherits `Phlex::Reactive::Component` instead of
  including it, so Streamable's `included` hook never registered it, and
  `phlex_reactive:actions`, `phlex_reactive:find`, the MCP tools and the doctor
  skipped it. Streamable now registers subclasses from an `inherited` hook. A
  subclass with a constant name is listed with its inherited and own actions
  and any inherited `skip_verify_authorized`; an anonymous subclass is still
  left out. Subclasses also have their memoized view context reset on a Rails
  code reload now.

- **The browser suite no longer wedges under Falcon when two requests
  overlap (#303).** Transactional system tests pin one connection that the
  test and the server share, guarded by a lock keyed on
  `ActiveSupport::IsolatedExecutionState` — a thread-keyed `ThreadMonitor`
  under the default `:thread` isolation. Falcon serves each request as a fiber
  on one thread, so the first page that made two action requests overlap (the
  two-roots hotkey fixture) let both fibers into the pinned connection's
  critical section: a `ThreadError` in `ConnectionPool#checkout`, after which
  every later request blocked and CI sat on the step until the 6-hour kill.
  The dummy app now sets `config.active_support.isolation_level = :fiber` when
  it serves under Falcon, as Rails documents for fiber-per-request servers; a
  spec reproduces the overlap without a browser. Apps that run Falcon need the
  same setting (the testing page says so).

- **A lazy shell connects the feature a morph asks for (#312).** A Turbo morph
  that kept a `reactive_lazy` shell connected (a `cache:` one, or a plain one)
  but turned it into a root needing persist, form, bindings or compute never
  connected that feature, or imported it on the opt-in core: the root's own
  morph listener was installed only on a root with an identity token, which a
  shell does not carry.

- **A refused fragment URL supersedes the in-flight lazy load (#293).** A morph
  that re-showed a lazy shell with a URL the client refuses left the earlier
  load running, and its late arrival painted over the refused shell.

- **A loaded `reactive_lazy` root morphed back into its shell loads again.**
  A plain `reactive_lazy` component only re-probed after a Turbo morph when its
  controller had connected on the shell. Once the real content had replaced it
  (a new element, a new controller), a page-refresh morph that re-showed the
  shell left it pending forever. The morph handler every token-bearing root
  already has now probes a fetch-on-connect shell too (found while wiring
  `cache:` into the same path, #277).

- **`reactive_compute` never saw a checkbox's checked state (#262).**
  `#recompute` resolved each declared name first-wins and read `.value`, which
  for a checkbox is a constant. Measured: a Rails `check_box` pair read `0`
  ticked or not (the hidden companion comes first), a lone `value="1"` box read
  `1` either way, and a box with no value attribute read `0` (`Number("on")` is
  NaN). A radio group read its FIRST radio's value, whichever was checked. The
  reducer ran on the toggle, from values that could not have changed.

  A checkbox now contributes its checked state, coerced by the declared type:
  `1`/`0` as a `:number` (and in the array form), `"true"`/`"false"` as a
  `:string`, and `true`/`false` under the new **`:boolean`** type. It wins over
  its same-named hidden companion, as it already did for `reactive_show`. A radio
  group contributes its checked radio's value. The identity mirror and the
  `mirror:` fallback paint the same reading.

  Outputs were wrong the same way: a result whose name resolved to a checkbox
  pair wrote `.value` on the hidden companion, changing what the UNCHECKED state
  submits and leaving the box alone. An output now sets a checkbox's `checked`
  from the result's truthiness (`""`, `"0"`, `"false"`, `0` and `false` untick)
  and checks the radio of a group that carries the result.

  **If a reducer relied on the old reading**, it changes: a lone checkbox with a
  numeric `value` used to read that number regardless of state and now reads
  `1`/`0` — write the amount in the reducer (`gift ? 25 : 0`). Apps that worked
  around the defect by reading the box from `document` inside the reducer keep
  working and can drop the workaround.

  Cost, same machine, happy-dom (engine-relative): the 30-input calculator
  bench goes from 16.3 to 18.4 µs/iter, allocations flat. That is one `el.type`
  read per declared name, which is what telling a checkbox from a text field
  takes.

- **The dropped-param hints said nothing for a schema with string keys.**
  `ParamSchema.compile` keeps keys as the author wrote them, so
  `params: { "date" => :string }` is valid, but the #16/#21 hints only looked
  up symbol keys. The param was still dropped and logged, just without the hint
  that says where the schema declares it.

- **A checkbox group collapsed to one boolean, and the chosen values never left
  the browser (#258).** `#collectFields` wrote `fields[name] = field.checked` for
  every checkbox, so several boxes sharing a `features[]` name overwrote each
  other and the action received the LAST box's checked state — `{}` under a
  `[:string]` schema, `"false"` under a flat `:string` one, silent either way,
  while a native submission of the same boxes sends
  `features[]=news&features[]=events`. A name ending in `[]` is now collected as
  an array of the chosen values: a ticked box contributes its `value`, an
  unticked one nothing, a `<select multiple>` its selected options. The suffix is
  the only trigger — a group says so rather than being inferred from two controls
  sharing a name.

  **That makes the suffix a migration point.** ANY `[]`-named control now
  contributes to an array, including a single one and including a named rich
  editor or bare contenteditable, which the collector reads in a second pass: a
  lone `<input type="text" name="tags[]">` used to post `"abc"` and now posts
  `["abc"]`. An editor sharing its `[]` name with another control adds its
  value to the group instead of standing down behind it, so the entry count
  changes there too. Beside a radio it still stands down, because a radio keeps
  its single value with or without the suffix. A ready but empty editor
  contributes an empty string, the way an empty text field in the same group
  does. An unticked box still contributes nothing. A hidden input under the
  same name keeps contributing: nothing in the DOM tells a hidden that mirrors
  an editor from one that is a list JS maintains, and a value posted twice is
  visible where a swallowed one is not. Against a flat `params: { tags: :string
  }` the array coerces to the literal `"[\"abc\"]"` — silently, with a 200. A
  control whose name ends in `[]` has to be declared as an array type (`tags:
  [:string]`), or renamed without the suffix if it was never meant as a list.

  Three shapes keep their meaning on purpose: a lone checkbox without `[]` stays
  the documented yes/no boolean, a radio group keeps its single checked value
  with or without the suffix, and a hidden input sharing a name with a checkbox
  is that box's companion. The companion is identified by the shared name, not
  by its value, because Rails renders three of them: `check_box` emits
  `value="0"`, `check_box(..., multiple: true)` the same under a `[]` name, and
  `collection_check_boxes` a blank one — or none at all with
  `unchecked_value: nil`. Reading the second shape by value collected
  `["0","0","0","3"]` for three boxes with the third ticked.

  A form body can't carry an empty array, so a cleared group used to go missing
  whenever the client sent a form body (as soon as a file input holds a file),
  and the action got its keyword default instead of `[]`. Now the client names
  the cleared group in `empty_groups[]`, a field next to `token`, `act` and
  `params`, and the endpoint sets it to `[]`. A request without that field
  behaves as before, and a group that carries values keeps them.

  It applies to params the action declares as an array, by plain name or with
  the component's `reactive_scope` in front, and only at the top level. A group
  declared one level down or inside nested attributes is ignored and keeps its
  keyword default; `verbose_errors` logs it. The endpoint never takes the key it
  writes from the request. It looks the name up in the declaration and writes
  the declared key, so a request can't create a param the action didn't ask for.

  A blank entry (`params[name][]=""`) would have been the other way, but the
  schema reads `[""]` per element type, and for a `[:file]` param behind
  `has_many_attached` that is the difference between "not sent" and "remove the
  attachments".

  `post_reactive_multipart` takes `empty_groups:` so a request spec can send a
  cleared group the way the client does. `ParamSchema#array_param(name)`
  returns the declared key for an array param, or `nil`.

  `reactive_persist` drafts such a group as the list of ticked values and
  restores exactly those boxes; before, the draft held one boolean and the
  restore ticked every box of the group. Whether the server already rendered a
  box ticked — in which case it keeps its say and the draft yields — is decided
  once before the restore walks the controls, because the walk writes `checked`
  as it goes and asking from inside it would read the restore's own work: the
  first box it ticks would make every later box of the group look
  server-rendered, and a draft of two values would come back as one. A
  non-checkbox control sharing the group's name additionally threw inside the
  draft write, which is swallowed — the root then persisted nothing at all,
  silently. On restore, such a control keeps what the server rendered whenever
  the group has two or more contributors: the list records the values, not
  which control each one came from, so replaying it would paste `freeform,news`
  into a text field, an editor, or a contenteditable. A group of ONE
  contributor has no such ambiguity — its single entry can only have come from
  that control — so a plain field whose name merely ends in `[]`, the usual
  shape for a list JS maintains, keeps its draft exactly as it did before
  groups existed. A `<select multiple>` reads a list by matching option values,
  which is only sound when the list is its own: sharing a group with another
  contributor, it too keeps what the server rendered, since a text value that
  happens to equal an option would otherwise select it.

  Drafts written before this release are not discarded, but their group key is
  no longer applied to the controls that read a list: it holds one boolean (or,
  in a mixed group, whichever control wrote last), and applying that kept
  causing damage for as long as the draft lived — by default seven days after
  the upgrade. The damage differed by control. A checkbox group came back fully
  ticked. A `<select multiple>` sharing the group's name lost its rendered
  selection instead, because under `restore: "always"` the select branch skips
  the "the server had a say" check and matches `Set{"true"}` against its
  options, where nothing matches. The next snapshot replaces the key with the
  list. Only that one key changed meaning, which is why `PERSIST_VERSION` stays
  where it is: bumping it would also throw away the drafted prose of every form
  that has no checkbox group at all.

- **`reply.pending` kept its settle handle under
  `enqueue_after_transaction_commit = true` (#254).** The handle was captured in
  `Phlex::Reactive::Settles#serialize`, which reads a thread-local that lives
  only for the duration of `reply.pending`'s enqueue block. Under Rails'
  `ActiveJob::Base.enqueue_after_transaction_commit = true` (the 7.2+
  recommended setting) `job.enqueue` is deferred to
  `ActiveRecord.after_all_transactions_commit`, and the endpoint runs every
  action inside a transaction — so `serialize` always ran AFTER the block had
  exited. The job serialized with no `phlex_reactive_settle` key,
  `reactive_settle` was a no-op, and the row sat shimmering until someone
  reloaded. The handle is now captured when the job INSTANCE is created
  (`perform_later` → `job_or_instantiate` → `new`), which is synchronous inside
  the block whether or not the enqueue itself is deferred; `serialize` prefers
  the captured handle and still falls back to the thread-local. Both the
  `job:`/`args:` sugar (narrowing per record, so failures stay attributable) and
  the block form are covered, and a retry re-enqueue keeps its handle. Jobs
  enqueued outside any `reply.pending` still carry nothing.

- **`rake release` bumps the pin in every tracked lockfile (#247, #253).** Since
  #246 the gem root's `Gemfile.lock` is committed alongside `docs/Gemfile.lock`,
  and both pin `phlex-reactive` by local path — so a version bump that left them
  alone shipped a stale lockfile, and the Release workflow's frozen
  `bundle install` refused it (v0.13.0's first attempt).

  The task now bumps that pin **with a text edit**, not `bundle lock`. #247's
  first cut used `bundle lock --local`, which is a full re-resolve — and a
  re-resolve trips over constraints that have nothing to do with this gem:
  `docs/Gemfile.lock` declares Linux platforms for the Kamal deploy, and
  resolving `thruster` for those against a Mac's installed gems fails ("Could
  not find gems matching 'thruster' valid for all resolution platforms"), which
  aborted v0.13.1's first attempt mid-release with `version.rb` already bumped.
  A re-resolve also silently folds unrelated dependency drift into the release
  commit the moment a Gemfile is out of sync with its lock. The only line a
  version bump changes is the path-gem pin, so the task edits exactly that (the
  `PATH` spec + the `CHECKSUMS` entry) in place — deterministic on any machine,
  no network, no installed gems, the same 2-line diff bundler produced. A
  lockfile that names no pin at all now **aborts** the release rather than
  reporting itself already current — and that check runs in a PREFLIGHT, before
  the task does anything destructive or irreversible: before the `force`
  cleanup that deletes the GitHub release and its tag, and before `version.rb`
  or any lockfile is written. So an abort leaves the release intact and the tree
  clean, rather than a deleted release or a half-bumped tree the clean-tree
  guard would then block on retry.
  pgbus's release task made the same call after the same failure.

- **`Component::Action` renamed `ActionDefinition` — it shadowed a host kit
  component named `Action` under dev autoloading (#233).** The mixin sits in
  every reactive component's ancestry, so its bare `Action` constant satisfied
  Phlex::Kit's LazyLoader `const_get` check with the wrong class: the kit's
  real `Action` component never autoloaded and the call fell through to
  `NoMethodError` — intermittently (any unrelated load of the kit class masks
  it until the next reload) and only under lazy autoloading, so an
  eager-loaded test suite stays green. The rename matches its siblings
  (`ComputeDefinition`, `OnCompleteDefinition`, `CollectionDefinition`) and
  removes the constant entirely — **deliberately no alias**, since any
  `Action` constant in the ancestry re-creates the shadowing. Breaking only
  for code referencing the internal
  `Phlex::Reactive::Component::Action` Data class directly; the `action :name`
  DSL and `reactive_actions` registry are unchanged. A regression spec guards
  the whole component ancestry against `:Action` coming back.

- **Multipart path corrupted/dropped fields with Rails-bracketed names (#231).**
  `#buildFormData` wrapped every collected field/file name verbatim as
  `params[<name>]`, so `blog_post[summary]` went out as the Rack-unparseable
  `params[blog_post[summary]]` — the scalar arrived as `{"]" => value}` (and a
  writer stringified that hash into the record, with a 200), and a `:file` under
  a bracketed name (`blog_post[image]`) never reached its schema key (silent
  drop). It only fired when a file input was populated — the JSON path expands
  the same names server-side — which is why flat-named forms never caught it.
  The client now bracket-expands the field **name** into wire segments
  (`params[blog_post][summary]`, `params[blog_post][image]`, and
  `params[photos][]` for a `multiple` picker named `photos[]`), mirroring the
  server's `bracket_path` exactly, so a multipart body and a JSON body coerce
  identically for the same fields. Flat names are byte-identical to before.

- **Reply-rendered components now generate absolute URLs with the REQUESTING
  host, not the process default (#232).** Actor replies (`reply.replace`,
  `reply.streams(...)`, the implicit replace) render through the memoized
  off-request view context, whose `url_options` were process defaults — so any
  absolute URL helper (`image_tag` on an Active Storage attachment being the
  everyday case) rendered the wrong host on a multi-host app: a broken image
  after every save, healed by the next full page load. The action endpoint now
  threads the request's protocol/host/port into the reply render (the
  `ActiveStorage::SetCurrent` move) via a thread-local the memoized context
  merges per call — the context is never rebuilt, so the render memoization
  win is untouched (allocations byte-identical, throughput flat within noise).
  The defer **pull** endpoint gets the same treatment (it is an actor request).
  **Broadcasts are unchanged by design** — there is no request and subscribers
  can be on different hosts, so a broadcast fired *inside* an action explicitly
  clears the actor's url_options around its render; "URLs in broadcast-rendered
  components must be host-relative" is now documented in the Broadcasting guide.

- **`rake bench` ran the removed `broadcast_replace_to` API and exited 1.**
  `benchmark/micro/broadcast.rb` migrated to the #185 spellings
  (`broadcast_to(*key, replace:)` / `broadcast_to(each:, replace:)`); the
  transport double is unchanged.

- **`reactive_nested_remove(confirm:)` now interpolates `%{field}` on client-added
  rows (#222).** A row added in the browser via `reactive_nested_add` is a
  `cloneNode` of the `<template>`, and the clone path (`#renumberNestedRow` /
  `#seedNestedRow`) never rewrote the confirm attribute — so a per-row confirm
  froze to the template's value-less string on every added row (the exact rows
  the primitive exists for). The client now resolves `%{field}` placeholders in
  the confirm message from **that row's live field values** at click time (keyed
  by the same trailing-bracket inference `as: :json` uses), so
  `confirm: "Delete '%{name}'?"` on the template shows `Delete 'Widget'?` on the
  added row — reflecting a later edit too (resolved on remove, not on clone). An
  unresolved `%{key}` is left as its literal text (debuggable, never a silent
  blank); the placeholder works in the conditional Hash's `message:` as well.
  Server-rendered rows already interpolate server-side, so their finished strings
  are unaffected. **Also (superset of the issue's proposal 3):** `confirmResolver`
  now receives an optional second argument — a context object, always `{ el }`
  (the trigger), plus `{ row, fields }` on a `reactive_nested_remove` — so a
  themed-dialog override can build row-specific messages programmatically. The
  arg is additive: a one-parameter resolver (and `window.confirm`) is unchanged.

- **A draft (unsaved-parent) token can now round-trip real server actions (#208).**
  `Component::Identity` already signed a gid-less `{c, state}` token for an
  unpersisted (or nil) record, but `from_identity` still `fetch`ed the absent
  `gid` — the FIRST action against a draft crashed with an uncaught `KeyError`
  (500). It now rebuilds through the record kwarg's **initialize default**
  (e.g. `def initialize(order: Order.new, …)`), with the declared
  `reactive_state` riding the token as before; a component whose initialize
  REQUIRES the record kwarg raises a guided `Phlex::Reactive::Error` naming the
  fix instead of a bare missing-keyword `ArgumentError`.

- **`have_reactive_value` now reads the field's `.value` property, so it can verify a
  reducer-set disabled/computed field (#204).** The matcher (added in #201) delegated to
  Capybara's `have_field(with:)`, which matches the value **attribute** — but a
  `reactive_compute` reducer paints a computed output by setting its JS `.value`
  **property** (`el.value = …`), and for a **disabled / read-only** output the attribute
  never reflects that. So the matcher read `""` and failed on exactly the fields it was
  built for. It now re-resolves the field by id **or name** each poll and asserts the live
  `.value` property (via `evaluate_script`), covering enabled AND disabled/computed fields
  while keeping the morph-immunity. `have_reactive_text` (textContent) was unaffected.

- **A freshly-rendered `reactive_compute` root now self-seeds its derived fields on connect (#199).**
  Before, a compute root computed nothing until the first user `input` — a fresh render
  (or a server validation-error re-render that replaced the body) left every derived
  output and cross-root `mirror:` node blank until you typed. Apps worked around it by
  dispatching a synthetic seed `input` on connect, but the compute root is a distinct
  Stimulus controller that may connect a frame later, so the seed raced its own wiring —
  the reported symptom being a PARTIAL apply (an early output painted; a later output
  and the mirror stayed blank). Now `connect()` runs ONE full `recompute()` after the
  controller is fully connected, so the whole single-pass write set (batch outputs →
  paint text sinks + cross-root mirrors → dispatch) runs synchronously and every
  declared output, text sink, and mirror paints from a single reducer result — no user
  interaction, no round trip. It re-seeds on `turbo:morph-element` (the show/filter/dirty
  precedent) and is idempotent (change-guarded writes make a re-seed a no-op, so an app
  still dispatching a synthetic input is harmless). The seed is gated on a new
  `data-reactive-compute-seed` marker emitted by `reactive_root(compute:)`; a non-compute
  root pays one attribute read and never seeds. The seed passes no event, so
  `meta.changed` is `null` — the correct "no field edited yet" semantics, so a convergent
  reducer's default branch computes the full settled set.

- **Scoped form fields no longer silently drop their params — the #67 footgun is fixed (#184).**
  Under `reactive_scope`, `reactive_field(:date)` now emits the scoped wire name
  (`name="invoice[date]"`), so the POST arrives bracketed — and the endpoint unwraps
  exactly ONE scope level before schema matching, so a FLAT schema
  (`params: { date: :string }`) matches. Previously a scoped field either POSTed a bare
  name (misaligned with the `reactive_show`/`reactive_compute` resolvers, which already
  query `[name="scope[x]"]`) or forced a hand-written bracketed name + a hand-nested
  schema that Rails' bracket-expansion silently dropped. The client's `meta.changed`
  resolver (`#changedComputeField`) is now scope-aware too, so a scoped compute
  component's reducer still sees the bare declared name.

- **`reactive_compute` output order no longer silently corrupts values (#183).**
  Each output write used to dispatch an `input` event **mid-loop**, re-entering the
  reducer synchronously from a **half-written DOM** — so a wrong `outputs:` order
  could commit wrong values (a real money-corruption class), settling only if the
  reducer was convergent in exactly the declared order. The client now runs the
  reducer **once** from one pre-write input snapshot, writes all changed outputs as
  a **batch**, paints text/mirror sinks from the settled values, then dispatches the
  `input` events — each self-marked so the root skips re-running its own reducer
  while other listeners (chained repaint, dirty tracking, `reactive_show`, sibling
  roots) still fire. Declared output order is no longer semantics. Covered by a JS
  order-independence test (declare outputs in the historically-wrong order — values
  stay correct) and a self-re-entry-suppression test.

- **A pending-state text swap no longer destroys a composite trigger's icon (#181).**
  The former `disable_with:`/`loading:` text swap wrote `trigger.textContent`, which
  **flattens every child node** — a `<button><svg/> Save</button>` lost its icon the
  instant the request enqueued, and it never came back on restore. `busy:`'s swap now
  reads and restores `innerHTML`, so an icon-plus-label trigger round-trips intact.
  Covered by a new composite-trigger browser assertion and a JS child-preservation
  unit test.

- **`exclude:`/`visible_to:` now actually reach pgbus — actor-echo suppression works over SSE (#187).**
  `broadcast_*_to`/`broadcast_*_to_each` passed `exclude:`/`visible_to:` as keyword
  arguments to `Turbo::StreamsChannel.broadcast_*_to`, but turbo-rails swallows
  unknown kwargs into its render locals — so on the pgbus transport the options were
  **silently dropped** and `exclude: reactive_connection_id` never suppressed the
  actor's own broadcast echo. They are now threaded through the thread-locals pgbus
  reads (`Thread.current[:pgbus_broadcast_exclude]`/`_visible_to`), capability-gated
  on `pgbus_streams?` so the Action Cable path is unchanged. Found by the new
  end-to-end pgbus transport suite (below) — the prior unit doubles only proved the
  option was *forwarded to the method*, never that it *reached pgbus*.

### Performance

- **A deferred fragment renders as soon as it is read (#336).** The defer lane
  (a `reply.defer` fetch, a `reactive_lazy` load, a `cache:` fragment) handed
  its reply to `Turbo.renderStreamMessage`, and Turbo applies each
  `<turbo-stream>` one animation frame after its `turbo:before-stream-render`.
  The lane now catches those events and, once every listener has run, calls
  the final `event.detail.render` itself, in order, in the same task; Turbo's
  frame-later call gets a no-op. The event is still Turbo's own, so
  `preventDefault()` cancels a stream and a wrapped `detail.render` (effects,
  dismissing flashes) still runs. A Turbo that dispatches later renders on its
  own, as before. A warm `reactive_lazy(on:, cache:)` open in headless
  Chromium: median time from the trigger to the rows in the DOM 5.9 → 0.8 ms
  (stream event to rows 5.2 → 0.2 ms). Action replies and broadcasts keep
  Turbo's timing. On the opt-in client, a stream held for a module on its way
  wraps a copy of the event's render instead of writing it back, so Turbo's
  later call stays the no-op. The default bundle grows 128 B gzip
  (25,429 → 25,557 B), the defer module 129 B (2,845 → 2,974 B), the split
  core 21 B (13,323 → 13,344 B).

- **The default client is 1,008 B smaller gzipped (#310).**
  `reactive_controller.min.js` goes from 25,933 B to 24,925 B. The feature
  modules keep their per-root state in closures instead of records whose
  property names the minifier cannot rename (form, bindings, persist, defer;
  compute's record gets short names), and hints, devtools and bindings drop
  their per-call context records and wrapper exports. The features are also
  laid out in the bundle so gzip's 32 KB window reaches the runtime code they
  repeat (about 450 B of the total). The split client total goes from
  32,568 B to 32,027 B; the core is unchanged. Behaviour is unchanged. The
  22,700 B target is not met: 2,225 B remain, about 800 B of them from bulk
  selection (#319), which landed after the target was set.
- **A cacheable lazy shell is less than half the size (#306).** A
  `reactive_lazy(on:, cache:)` shell with `reactive_cache_viewer` and
  `reactive_cache_version` gzips to about 290 B (was about 580–670 B). The
  fragment id is the identity encoded once plus a 128-bit MAC (it was the
  verifier's token wrapped in a second Base64); `u` is 22 base64url characters
  and `v` 11. A `cache:` shell no longer carries the identity token: a fragment
  URL the client refuses falls back to a GET of the same id under the fragment
  path it knows (`cache: "no-store"`), not to the `__materialize` POST, and a
  failed defer module is reported by its `reactive:error` (`kind: "feature"`)
  without a POST. Ids minted before this change still verify; their old `u`
  no longer matches, so such a URL renders but is `no-store`. The
  deferred-rendering page now says when deferring pays off.

- The defer machinery adds nothing measurable to the existing hot paths
  (same-machine, same-checkout before/after vs `main`): `to_stream_replace`
  14.4k → 14.2k i/s (within ±3.7% noise), identity token 199.9k → 196.7k i/s
  (state-backed) / 93.7k → 93.5k (record-backed), allocations byte-identical.
  New `benchmark/micro/defer_token.rb`: `sign_defer` ~120k i/s, `verify_defer`
  ~99k i/s, full fetch-lane directive build ~11 µs/segment, 0 retained. Defer
  is a **latency-shape** change, not a throughput one — the A/B spec
  (`spec/requests/deferred_latency_spec.rb`) pins that a 120 ms segment cost
  moves OFF the actor's reply and onto the deferred leg; it never disappears.

## [0.9.0] - 2026-07-04

Consolidates everything since 0.2.6; tags 0.2.7–0.4.8 shipped without changelog
sections, so this section spans the whole run to 0.9.0. The jump from 0.4.8 to
0.9.0 signals the Tier-2 API wave (#79–#120) and the run-up to 1.0, leaving 0.9.x
room for dogfood fixes.

### Upgrading from 0.4.x

- **BREAKING — an unknown param-type symbol now raises at boot, not at click
  time (#109).** A `params:` schema declared with a type the library doesn't know
  (a typo like `:strng`, or a type you meant to register) raises
  `Phlex::Reactive::UnknownParamType` when the component class loads — the schema
  is compiled once at declaration. Fix the typo or register the type. Previously a
  bad type symbol slipped through to the request and failed obscurely per click.
- **Minimum Ruby is now 3.4** (was 3.2). Enabling the `it` block parameter
  requires 3.4, so `required_ruby_version` is `>= 3.4.0`. Stay on the 0.3.x line
  if you need Ruby 3.2/3.3.
- **`optimistic:` / `loading:` / `disable_with:` are now RESERVED `on(...)`
  keywords** (#98, #99), joining `window:` / `once:` / `outside:` / `throttle:`
  from #80. If an action of yours took a free param literally named `optimistic`,
  `loading`, or `disable_with`, rename it — those names now configure the
  client-side hint/loading behavior instead of passing through as an action param.
- **`flash_builder` → `stream_builder` rename (#113) — no action needed.** The
  builder does far more than flashes, so it was renamed;
  `Phlex::Reactive.flash_builder` and `reset_flash_builder!` remain **permanent
  aliases** (no deprecation). Listed only for grep-ability if you referenced the
  old names.
- **The client runtime now ships pre-minified (#148) — zero change for importmap
  consumers.** The engine pins the `.min.js` build (106 KB → 22 KB, ~7.7 KB
  gzipped) with a linked sourcemap, so devtools still shows readable source. If
  you vendor the client file by hand, re-vendor from the minified build (the
  dummy app's `spec/dummy/public/vendor/reactive_controller.js` is that build).

### Security

- **The signed-token version (`v`) now fails closed on a malformed value.**
  `upgrade_token` type-guards `v` before comparing it: a non-integer or negative
  `v` (only producible with the signing key, or by operator error — `v` lives
  inside the signed blob) now returns `nil` → `400` through the endpoint's
  `|| raise(InvalidToken)`, instead of a 500 on the `v > TOKEN_VERSION`
  comparison or silently treating a negative `v` as a legacy passthrough. The
  fail-closed-on-rollback contract (a `v` newer than this code understands → 400)
  is unchanged.
- **The raw-array `js([...])` / `broadcast_js_to([...])` escape hatch now
  re-applies the attribute-name allowlist server-side.** The `JS` builder rejects
  event-handler (`on*`), URL-bearing, and `style` attribute names at build time;
  the raw `[[op, args], …]` form skipped that Ruby-side check and relied on the
  client interpreter alone. `Phlex::Reactive::JS.assert_ops_allowed!` restores
  full server-side parity (defense in depth — the client still enforces it too),
  so a hand-built ops array can't emit an `onclick`/`href`/`style` attr op.

### Changed

- **One inheritance-aware registry behind the Component DSL; `component.rb` split
  into cohesive concerns (#115).** All five class-level registries
  (`reactive_actions`, `reactive_state_keys`, `reactive_collections`,
  `reactive_computes`, `reactive_record_key`) now resolve through
  `Phlex::Reactive::Component::Registry` with ONE semantic:
  resolve-through-superclass at read time, memoized per class against a
  generation counter bumped on any registry write. **The one visible behavior
  change** (previously divergent): a parent class declaring an action/state
  key/collection/compute AFTER a subclass had been read is now visible to that
  subclass — pre-#115 the four collection registries snapshot-dup'd the parent
  on first access (the late declaration was silently invisible), while
  `reactive_record_key` walked live; the hot-path identity memos could go stale
  split-brain against the live key. All covered by the new registry-inheritance
  contract suite. Zero public API change: every reader keeps its exact
  signature, `reactive_compute_def(name)` is added as the reader form matching
  `reactive_collection_def` (the `reactive_compute(name)` getter stays a
  permanent alias), and the token hot path is measured byte-identical
  (unchanged i/s within noise; identical allocations). `component.rb` is now an
  aggregator over `component/{registry,dsl,identity,helpers}.rb` — pure code
  motion, constant paths unchanged.

### Performance

- **Ship a minified client runtime — `reactive_controller.js` 106 KB → 22 KB
  (−79%; ~7.7 KB gzipped).** The authored client modules are comment-dense on
  purpose (the source is the documentation, and the JS suite imports it), so the
  gem no longer ships that source to browsers. `rake build:js` (bun) produces a
  minified twin of each module — `reactive_controller.min.js`,
  `confirm.min.js`, `compute.min.js` — each with a linked sourcemap that
  embeds the original source, so devtools still shows the readable code. The
  engine now pins and precompiles the `.min.js` (plus its `.map`); the bare
  specifiers are unchanged, so **no consumer edit is required** — importmap apps
  transparently load the small file. The confirm/compute override seams stay
  separately pinned (not bundled in), so `import { setConfirmResolver } from
  "phlex/reactive/confirm"` still works. The bun minifier output is
  deterministic (byte-identical across bun patch releases), so the artifacts are
  committed and shipped in the gem — consumers need no bun — and CI (`rake
  build:js_check`) rebuilds and fails on drift. The system suite now runs the
  vendored minified build in a real browser under both Puma and Falcon, so the
  code that ships is the code that is proven. Measured on bun 1.3.14.
- **Multi-key broadcast fan-out is ~9.5× faster (#119).** Measured, transport
  doubled out, K=10 stream keys: a hand loop over `broadcast_replace_to` →
  `broadcast_replace_to_each` moves 2.88k i/s (347 μs) → 27.3k i/s (37 μs)
  (**9.5×**, and within ~4% of a single 1-key broadcast — K renders + K HMACs
  collapse to 1 + 1), allocations 1250 obj / 186 KB → 151 obj / 22 KB (**−88%**
  objects, 0 retained). Same-machine before/after on the new
  `benchmark/micro/broadcast.rb`; numbers on the performance docs page.
- **`#extractToken` per-id regex memoization (#118).** The client's
  `#extractToken` (`reactive_controller.js`) compiled its two self-matching
  `RegExp` objects — the `reactive:token` matcher and the self replace/update
  matcher — on **every** response, even though the root's `id` is page-stable.
  They are now memoized on the instance keyed on `this.element.id`, rebuilt only
  when the id changes (a re-render that re-identifies the root must scan for the
  new target, never a stale one — covered by a new id-change bun test). The regex
  **patterns are byte-identical**; only their allocation moved, so token
  self-matching semantics are unchanged (the #44/#46/#47 pins stay green).
  **Measured, not assumed** (`rake bench:client`, bun 1.3 / M2 Max): before/after
  is within run-to-run noise (~4.4 µs on a 2 KB body, ~9–11 µs on a 500 KB 200-row
  collection, both sides), because `#extractToken` is already **~0.25% of the
  `DOMParser` ceiling** (~4 ms on that 500 KB body) — removing two allocations per
  call sits below the timing floor of the dispatch-driven bench. It is a
  correctness/cleanliness win on a hot path, **not** a throughput change; per the
  issue's decision rule, recorded as "measured — not worth further optimization"
  and closed.

### Added

- **`broadcast_*_to_each` — render-once, multi-key broadcast fan-out (#119).**
  `broadcast_*_to` concatenates its `*streamables` into ONE stream key, so
  pushing the same component to K DIFFERENT keys (a per-tenant loop — "the list
  page stream AND the dashboard stream") with a hand-written loop was K builds +
  K renders + K identity HMACs for BYTE-IDENTICAL HTML. Every verb now has an
  `_each` sibling — `broadcast_replace_to_each` / `_update_` / `_append_` /
  `_prepend_` / `_remove_` — taking an enumerable of stream keys (each a
  `[record, :symbol]` pair or a bare string): it renders the component **once**
  and loops only the cheap channel call. Transport opts (`exclude:` /
  `visible_to:`) and `morph:` forward **per key** exactly as the single-key verbs
  do, so the pgbus path suppresses the actor's echo on every stream and the
  Action Cable path is unchanged (the no-opts call passes no unknown keyword —
  the pgbus-optionality invariant holds; the old-pgbus-shape double guards the
  `ArgumentError` regression). Per-VIEWER `visible_to:` content (different HTML
  per viewer) stays the irreducible render-per-call case. Pure composition of the
  existing private helpers; no change to any single-key method.
- **`benchmark/micro/broadcast.rb` — the missing broadcast bench (#119).** The
  broadcast render path was a named hot path (`.claude/rules/performance.md`)
  with no bench. It doubles the transport out and measures the server-side
  build + render + HMAC cost at 1 key, a hand K-key loop, and `_to_each` over K
  keys — auto-discovered by `rake bench:micro`. It also benched `model_param_name`
  (the audit's measure-first candidate: 815k i/s, 8 obj/call — immaterial next to
  the ~37 μs build, so **measured and left alone**, no memoization).
- **`benchmark/micro/verify.rb` — isolate token verify/sign cost; the
  digest/serializer question is now measured and closed (#120).** `verify` runs
  before anything else on every reactive request (a garbage-token flood pays it),
  and `sign` runs once per rendered component (N× for an N-row collection) — yet
  neither had ever been measured in isolation (`token.rb` covers sign-side
  *assembly*, not the HMAC), and the default digest/serializer was never compared.
  The new bench (auto-discovered by `rake bench:micro`, no harness change) reports
  four verify cost classes — **valid** state/record (~136k/147k i/s, 20 obj), a
  **tampered** token that pays the full constant-time HMAC compare (~203k i/s,
  ~6× slower than garbage), and a **garbage** flood that bails at format parsing
  (~1.2M i/s, 4 obj) — plus `sign` ×1 (~155k i/s, 12 obj) and the **collection
  cost** `sign` ×100 (~1.6k i/s, 1200 obj, linear). It also compares the app
  default (SHA1, json+marshal) against SHA256 and a strict JSON serializer for
  both verify and sign: **every variant falls within measurement noise**, so
  phlex-reactive **ships no runtime change and no opt-in recipe** — the setter
  (`Phlex::Reactive.verifier = …`) is documented as the escape hatch if your own
  profile ever shows verify hot, but the data says it will not. Verification
  semantics, purpose scoping, and default-deny are untouched — this issue
  *measures*. Numbers and the "measured, closed" verdict are on the performance
  page. Pure tooling + docs; no production-code change.

- **Client dispatch micro-bench harness — `rake bench:client` (#116).** The client
  hot path (`app/javascript/.../reactive_controller.js`) was named a hot path in
  `.claude/rules/performance.md` but had **no bench of any kind** — every claim
  about `#extractToken` / `#collectFields` / `recompute` cost was a guess the
  perf prime directive forbids, and it blocked the client-perf issues that need a
  before/after. `benchmark/client/` now holds bun-runnable
  [mitata](https://github.com/evanwashere/mitata) benches that drive those three
  paths through the controller's **public surface only** (`dispatch()` /
  `recompute()`) — **no `__bench` exports, nothing under `app/javascript/`
  changes**, so the vendored-client re-sync rule is never tripped. `rake
  bench:client` shells to `bun run benchmark/client/index.bench.js`, writes
  `tmp/benchmarks/client.txt` alongside `micro.txt`, and **fails the task on a
  crashed bench** (mitata runs with `throw: true`, matching the `bench:micro`
  contract). New dev-only dependencies: **mitata + happy-dom** (a JS DOM engine
  for the `collectFields`/`recompute` fixtures). Baselines are documented on the
  performance page with honest framing: the happy-dom numbers are
  **engine-relative** (valid for same-machine before/after deltas, not an
  absolute browser cost), while the regex-only `#extractToken` numbers are
  **engine-faithful** under bun/JSC. Pure tooling — no production-code change.

- **`morph:` on the update verbs (#113).** The `update` family now takes the same
  `morph:` flag `replace` already had, closing the verb-matrix asymmetry: Turbo 8
  supports `method="morph"` on `action="update"`, so an inner-HTML update can morph
  in place instead of swapping. This matters most for a **cross-tab
  `broadcast_update_to`** into a component a peer is editing — a plain update tore
  down their focus/caret; `morph: true` patches the inner HTML in place and keeps
  it. Threaded through every update surface:
  - `Streamable.update(model, morph: true)` (class builder) and
    `#to_stream_update(morph: true)` (instance primitive) — emit
    `method="morph"`.
  - `broadcast_update_to(*streamables, morph: true)` — carries the attr through
    `attributes:` (the broadcast path has no `method:` kwarg), so it works on
    **both** Action Cable and pgbus; the pgbus-absent fallback is unchanged.
  - `Response.update(component, morph: true)` and `Reply#update(morph: true)` —
    `reply.update(morph: true)`.

  **Default `false` everywhere → byte-identical to today** (no `method=` attribute),
  so existing components are unaffected. No new dependency — Idiomorph ships with
  `turbo-rails >= 2.0`.

- **Component-aware `around_action` seam (#112).** Register a wrapper with
  `Phlex::Reactive.around_action { |ctx, &action| … }` and it folds into the
  endpoint **between** `with_connection_id` and the action's transaction — so it
  sees the resolved component instance, the declared action name, and the
  **coerced** params (a frozen `Phlex::Reactive::ActionContext`), and a rejection
  never opens a transaction. This is the seam for audit logging, component-aware
  rate limiting, and assertions; the base controller (`base_controller_name`)
  stays the seam for HTTP-layer concerns (auth, CSRF, coarse per-IP throttling)
  that don't need the resolved action. Contract: **each wrapper MUST return
  `action.call`'s value** — the endpoint type-checks the action's return for a
  `Phlex::Reactive::Response`, so a wrapper that returns its logger's result
  silently downgrades every reply to the implicit self-replace. A wrapper raising
  a registered `authorization_errors` error renders as 403; an unregistered raise
  is a 500. Wrappers nest in registration order (last-registered outermost). The
  empty stack (the default) adds only one `Array#empty?` check to the hot path;
  `Phlex::Reactive.reset_around_actions!` resets it for tests. See the README
  "Two seams" section and the security page.

- **Versioned identity-token payload + upgrader chain (#111).** Every signed
  token now carries a `"v"` key (`Phlex::Reactive::TOKEN_VERSION`, currently `1`),
  and `Phlex::Reactive.verify` runs the payload through an upgrader chain before
  your component rebuilds from it. This is infrastructure for the NEXT breaking
  shape change (a rename, per-token expiry, a nonce): instead of every open page
  breaking at deploy — an old-shape token verifies fine, then blows up later in
  `from_identity` — the old payload upgrades transparently. Contract:
  - A token minted **before** versioning existed carries no `"v"`; it is read as
    version 0 (today's shape) and passes through byte-identical — introducing
    versioning **invalidated nothing in flight**.
  - When you change the shape, bump `TOKEN_VERSION` and register
    **`Phlex::Reactive.register_token_upgrader(old_version) { |payload| … }`**;
    upgraders run oldest → current.
  - A token from a **newer** version than the running code (a rolled-back deploy)
    **fails closed** — `verify` returns `nil`, so the endpoint answers 400, the
    same path as a tampered token. Never fail-open.

  `from_identity` ignores the extra `"v"` key, so existing components are
  unaffected. Perf: the one added key costs +3 objects / +480 bytes per
  `reactive_token` (a single `Hash#merge`); HMAC signing dominates and is
  unchanged, so throughput is within measurement noise.

- **Public `Phlex::Reactive::TestHelpers` + a no-HTTP `run_reactive` action
  driver (#110).** The gem now ships the test surface it used to keep private.
  Mix it in (`config.include Phlex::Reactive::TestHelpers`) for:
  - **`run_reactive(component, :act, **params)`** — the no-HTTP unit driver. It
    runs the action through the SAME security contract the endpoint enforces —
    **default-deny** (an undeclared action raises
    `Phlex::Reactive::TestHelpers::UndeclaredReactiveAction`), the **signed
    identity round-trip** (a record-backed component's row is re-found; a deleted
    record raises `ActiveRecord::RecordNotFound`, the endpoint's 404), **schema
    coercion** (#109), and the same **transaction wrapper** — with no HTTP, and
    returns a `Result`. A registered authorization error RAISES (the endpoint
    maps it to 403). So a unit test can no longer pass on a component that would
    fail a real click.
  - **`Result`** — wraps the action's return: `replace?` / `remove?` /
    `redirect?` / `redirect_url` / `streams` / `response`, plus `component` (the
    instance rebuilt from identity — the one the action ran against). A legacy
    action returning an arbitrary value reads as an implicit replace.
  - **`reactive_token_for(component_or_class, payload = {})`** — mint a token the
    way a component does (class form via the public `Phlex::Reactive.sign`;
    instance form wraps the private `reactive_token`). No more
    `component.send(:reactive_token)`.
  - **`post_reactive_action` / `post_reactive_multipart`** — POST a signed token
    to **`Phlex::Reactive.action_path`** (never a hardcoded `/reactive/actions`,
    so a remounted path is honored) exactly as the client encodes it.
  - **Matchers** `have_reactive_replace`, `have_reactive_remove`,
    `have_reactive_token_for` (RSpec; loaded only when RSpec is present, so a
    Minitest app asserts on `Result` predicates directly). The token matcher pins
    the #44/#46 refresh regression class for adopters.

  The gem's own request suite now runs THROUGH the public module (dogfooding),
  and the component-generator spec template + the testing docs teach the public
  API — every `send(:reactive_token)` instruction is gone.

- **`Phlex::Reactive::ParamSchema` — declaration-time validation + app-registerable
  param types (#109).** The ~200 lines of param coercion moved out of
  `ActionsController` into a standalone `Phlex::Reactive::ParamSchema`, **compiled
  once** when you declare an action (`ParamSchema.compile(params)`) instead of
  interpreted on every request. Two adopter-facing wins:
  - **Typos fail loud, at boot.** A schema naming an unknown type symbol
    (`params: { count: :interger }`) now raises
    **`Phlex::Reactive::UnknownParamType`** (an `ArgumentError` subclass) at class
    load — validated recursively through nested-hash and array-of-hash element
    types — instead of silently coercing the value to a `String` at click time.
  - **New built-in types + custom registration.** `:date`/`:datetime` (ISO8601,
    dropped on a parse failure) and `:decimal` (`BigDecimal`, dropped on a
    non-numeric value) join the built-ins, so a date/decimal param no longer needs
    `:string` + hand-parsing. Register your own with
    **`Phlex::Reactive.param_type(:money) { |v| … }`** in an initializer — return
    `Phlex::Reactive::ParamSchema::DROP` to reject a value (the keyword default
    then applies, keeping the drop-don't-fabricate contract). The registry is
    frozen after boot, so registration is initializer-only.

  Behavior is otherwise **byte-for-byte identical**: every existing built-in keeps
  its exact semantics (`"abc".to_i → 0`, not a drop; the `:file` duck-type drop;
  the array/hash drop rules; the `#16`/`#21`/`#24`/`#39` bracket-expansion and
  deep-merge matrix), and the `verbose_errors` dropped-param collector (`#82`/`#87`)
  threads through unchanged — a `nil` collector is still the zero-cost production
  path. Coercion is now unit-tested directly (`spec/phlex/reactive/param_schema_spec.rb`)
  in addition to the request-spec integration cover. Bench (`rake bench:one[coerce_params]`),
  same machine: ~35.5k → ~36.0k i/s, 207 → 202 obj/call (the memoized `Boolean`
  type replaces a per-call instantiation), 0 retained — unchanged within noise.

- **Client debug mode (devtools-lite) — `console.group` every dispatch (#108).**
  The `LogSubscriber` (#107) is the *server* lens; this is the *client* one. Set
  `Phlex::Reactive.debug = true` (default off; the initializer template suggests
  `Rails.env.development?`) and `reactive_attrs`/`reactive_root` stamp
  `data-reactive-debug="true"` on the root — the string `"true"`, not a
  boolean-true attr, which Phlex renders valueless and the client would read as
  falsy. The generic controller then `console.group`s **every dispatch** with the
  action, the explicit param **names** + collected sibling-field **names** (never
  their values — they may be sensitive), the request encoding (`json`/`multipart`),
  the HTTP status, the response's stream actions + targets (parsed from the body
  the controller **already read** — no re-fetch), whether a token refresh arrived
  (a boolean — **never the token value**), and the round-trip ms:
  `▼ reactive #todo_42 rename → 200 (48ms)`. This finally surfaces the
  *successful-but-wrong* path (the #30/#44/#46/#50 token-threading series: which
  streams arrived? did a refresh come?), which `console.error` + the #79 lifecycle
  events never covered. **Zero cost when off** — one attribute check per dispatch,
  no string building — measured on the render/token micro benches: **0 extra
  allocations** per render and no throughput change. See the Client debug mode
  section of the README.

- **`ActiveSupport::Notifications` on the hot paths + an opt-in `LogSubscriber`
  (#107).** The gem now emits three events under the `phlex_reactive` namespace,
  so an APM (AppSignal, Datadog, Skylight) sees reactive traffic at the
  **component level** — which component/action a slow request was, render time,
  and broadcast fan-out — where before it saw nothing:
  - `action.phlex_reactive` — one per request; payload `component`, `action`,
    `outcome` (`ok`/`denied_undeclared`/`invalid_token`/`not_found`/`unauthorized`).
  - `render.phlex_reactive` — per render; payload `component`, `bytesize`.
  - `broadcast.phlex_reactive` — per `broadcast_*_to` (fires on Action Cable
    **and** pgbus); payload `component`, `stream_action`, `streamables` count.

  Payloads carry **names, the outcome, and sizes only** — never the token,
  params, or state, so an event can't leak a secret; an `invalid_token` event has
  no trusted component name (the token didn't verify) and omits it. Statuses and
  the endpoint flow are unchanged — the instrument only wraps the existing paths.
  An unsubscribed `instrument` is cheap (a few objects per call, **zero
  retained** — measured on the render micro bench) so the hot paths carry it
  unconditionally. Flip on `Phlex::Reactive.log_events = true` (default off) to
  get one compact debug line per event: `[reactive] Counter#increment ok (3.1ms)`.
  See the Observability section of the README and the performance docs page.

- **`bin/rails phlex_reactive:doctor` — validate the whole install (#106).** Five
  closed issues (#3 boot/eager-load, #26 route shadowing, #42 lost request, #48
  unregistered controller, #57 importmap 404) were pure integration papercuts
  that only surfaced **after** something already broke. The doctor turns "nothing
  happens, why?" into an actionable checklist you run before or after setup. It
  prints `✓/✗/?` with a fix for each failure and checks: the action route
  resolves (reuses the boot route-shadow guard), the `reactive` controller is
  registered in a Stimulus entrypoint (importmap **or** esbuild/bun **or** a
  layout), `csrf_meta_tags` is referenced (**advisory `?`** — never a hard fail,
  so a Phlex-only layout isn't false-flagged), the identity verifier round-trips,
  `base_controller_name` constantizes, every declared `action :name` has a public
  method (mirrors the endpoint's `public_send`), and every component resolves a
  stable `#id` (a state-backed class with no `#id` is flagged; a record-backed
  class on the #81 default is fine). It is **read-only** — no client surface, no
  component instantiation, default-deny untouched — and exits non-zero on a hard
  failure so CI or a setup script can gate on it.
- **Install generator hardening (#106).** The generator now also detects
  `app/javascript/application.js` (esbuild/bun/webpack) as a Stimulus entrypoint,
  not just the importmap-style `controllers/index.js`, and its post-install output
  ends by telling you to run `bin/rails phlex_reactive:doctor` to verify.

### Performance

- **Nested-root fast path for the client field walks (#117).** `#collectFields`,
  `recompute`, and `#listnavOptions` computed field ownership (the issue #15
  "is this element mine, not a nested reactive root's?" check) with a per-element
  `el.closest('[data-controller~="reactive"]')` walk on every matched field —
  `recompute`'s `#ownedField` did a **fresh** `querySelectorAll('[name="…"]')` +
  `closest()` filter **per declared input AND per output on every keystroke**
  (~60 DOM queries on a 30-field calculator). A new `#ownershipFilter()` hoists
  the decision to **once per op**: with no nested reactive root (the common case)
  it returns a constant-true predicate and the per-field `closest()` walk is
  skipped entirely; when a nested root is present it falls back to the exact
  `#ownsField` closest() check, so issue #15 scoping is byte-identical. `recompute`
  additionally resolves its inputs and outputs through a per-call, **first-wins**
  `byName` memo (`if (owns(el)) break` on the first owned match — last-wins would
  change radio-group / Rails hidden+checkbox behavior). Measured same-machine
  before/after (bun + happy-dom, engine-relative): **recompute ~31 µs → ~23 µs per
  keystroke (~25%)** on the 30-input calculator, 0 retained bytes/call;
  `#collectFields` (once per dispatch, dominated by the dispatch overhead) stays
  within noise. A **method/keystroke-level** win, not a request-level one. Field
  ownership is unchanged for every component; the issue #15 nested-root bun tests
  pass untouched. New coverage: `spec/javascript/reactive_recompute_ownership.test.js`
  proves first-wins resolution for duplicate owned names and nested-root rejection.

### Changed

- **Structured `Phlex::Reactive::Stream` value object — the endpoint stops
  regex-sniffing its own generated turbo-stream HTML (#114).** The action endpoint
  used to reverse-engineer stream *semantics* out of *markup*: it substring-scanned
  every stream for `data-reactive-token-value` and regexed the opening
  `<turbo-stream>` tag's `action="…"` against a self-render allowlist to decide
  whether a stream already refreshed the component's signed token. The gem was
  parsing strings it had just built, and every new stream shape needed a new patch
  to the heuristics. Now every `to_stream_*` instance primitive and every
  `Streamable` class builder (`replace`/`update`/`append`/`prepend`/`remove`)
  returns a `Phlex::Reactive::Stream` — an `ActiveSupport::SafeBuffer` subclass
  that IS an html_safe String (so it drops into `render turbo_stream:`, ERB/Phlex
  interpolation, and Turbo test-helper substring asserts unchanged) but also
  carries `rx_action` / `rx_target` / `rx_renders_root?` set **structurally at
  construction** plus `rx_carries_token?` computed **once from ground truth** (a
  build-time scan of the actual bytes, never inferred from the builder kind — the
  cosmos#1939 guard). The endpoint reads those fields instead of regexing markup;
  `renders_root: false` on `append`/`prepend` encodes the #44 lesson (a child row's
  own token in an append `<template>` can never count as the container's refresh)
  in the *type*, not a regex. Raw strings (`reply.with(…)`, interpolated or
  `gsub`'d streams) keep the pre-#114 regex path as a permanent fallback, gated on
  `stream.is_a?(Stream)`. **The wire format is byte-identical** — same
  token-refresh decisions (#30/#44/#46/#50 pins all green), different mechanism.
  This is an architecture/correctness win, not a speedup: `rake bench:request`
  before/after moves within measurement noise (allocations +1 obj/req state-backed,
  +5 obj/req record-backed; throughput swings inside the ±15–28% error bars).

- **`Phlex::Reactive.flash_builder` → `stream_builder` (and `reset_flash_builder!`
  → `reset_stream_builder!`) (#113).** The memoized `Turbo::Streams::TagBuilder`
  is used well beyond flashes — `reactive_collection` row removal, count-companion
  updates, `also_update` — so the `flash_` name misled. Renamed to `stream_builder`
  / `reset_stream_builder!`. **`flash_builder` and `reset_flash_builder!` stay as
  permanent aliases** (no deprecation warnings), so the engine's reload hook and
  any app code keep working unchanged. Purely a rename — behavior is identical.

- **BREAKING (declaration-time): an unknown param type symbol now raises (#109).**
  Before, a schema naming a type the coercer didn't recognize (a typo like
  `params: { count: :interger }`, or a type never registered) fell through to a
  silent `String` coercion. Now `Component.action` compiles the schema through
  `Phlex::Reactive::ParamSchema.compile` and raises
  **`Phlex::Reactive::UnknownParamType`** (an `ArgumentError` subclass) at class
  load. The fix is to correct the typo or register the type
  (`Phlex::Reactive.param_type(:name) { |v| … }` in an initializer). This only
  affects schemas that were *already* silently mis-coercing; a valid schema is
  unchanged.

- **`on(:typo)` fails at render, not click (#105).** A misspelled or forgotten
  action used to render fine and only surface as an unexplained **403 on click**
  (the endpoint's default-deny). Now, when **`Phlex::Reactive.verbose_errors`** is
  on (the default in development and test via `Rails.env.local?`), **`on(:name)`
  raises `Phlex::Reactive::Error`** at **render** time if `:name` isn't declared
  on that component — the message lists the declared actions, the same loud-
  failure courtesy `reactive_compute_attrs` already gives an undeclared compute.
  You catch the typo the moment you load the page instead of hunting a mystery
  403.
  - **Production is unchanged.** With `verbose_errors` off (the production
    default) `on()` keeps today's permissive emit, so a stale page after a deploy
    that removed an action **never 500s on render**.
  - **Cross-component dispatch still works.** A component that declares **no
    actions of its own** — a child row rendering a trigger for its container's
    action and sending the container's token (e.g. a notification row → the list's
    `:dismiss`) — is skipped: it can't self-validate against a registry it doesn't
    own. `on_client` triggers are never checked (they aren't declared actions).
  - **Not the security boundary.** This is a dev-time aid; the server's
    default-deny stays the enforcement. The check is one flag-gated hash lookup
    with **zero added allocations** on the `on()`/render/token hot paths (measured:
    `on(:increment)` and `to_stream_replace` allocate byte-identically before and
    after; the prod path short-circuits on the flag before the lookup).

### Added

- **`reactive_text` mirrors + typed compute inputs (#104).** Mirror a form field
  into a **text node** — a live preview heading, a character counter,
  `"Hello, {name}"` — with **no round trip and no bespoke Stimulus controller**.
  Datastar's `data-text` / Alpine's `x-text`, but declared on the component.
  - **`reactive_text(:name, initial)`** renders `span(data: { reactive_text:
    name }) { initial }` — the **text sibling of `reactive_field`**. The client
    writes it via **`textContent`** (XSS-safe by construction, never `innerHTML`).
    It carries **no `name`**, so `#collectFields` never sweeps it into the POSTed
    params.
  - **Typed compute inputs.** `reactive_compute :x, inputs: { title: :string,
    qty: :number }, outputs:` types each input: a `:number` is coerced through
    `Number` (blank/NaN → 0), a `:string` reaches the reducer **raw** — so a live
    text preview reads real text, not `NaN`. The **array form** (`inputs: %i[a
    b]`) stays all-numeric and **byte-identical on the wire** (a JSON array); the
    hash form emits a JSON object of name→type.
  - **Output resolution.** A compute output whose name matches an owned form
    field writes that field's `.value` (the existing change-guarded `input`
    dispatch). An output with **no** matching field writes every owned
    `[data-reactive-text="<name>"]` node via `textContent` — change-guarded too,
    but **no** input dispatch (a text node has no listener contract).
  - **Reducer-less identity mirrors.** A separate always-run pass syncs each
    declared **input**'s raw value into its own `reactive_text(:same_name)` node
    on every keystroke — so `reactive_text(:title)` is a live field echo with **no
    registered reducer at all**.
  - **Seed the server render.** `view_template` must seed each mirror with the
    same derived value the reducer would, or a later morph repaints stale text —
    the same reconcile contract the new-vs-persisted split already documents.

- **Dirty-field tracking + unsaved-changes guard (#103).** Show "unsaved
  changes", enable **Save** only when something changed, or warn before navigating
  away — Livewire's `wire:dirty` — **without shipping any client state**. The
  browser already holds the last server-rendered value with zero extra bytes:
  `input.defaultValue` / `defaultChecked` / `option.defaultSelected` **are** the
  attributes from the last render, so **dirty = current ≠ default**, read straight
  from the DOM.
  - **`reactive_root(track_dirty: true)`** wires every input under the root to a
    full re-scan on change; **`reactive_field(:title, dirty: true)`** opts a single
    field in. On each change the client re-scans **every owned field in one pass**
    (the ownership guard excludes nested reactive roots) and marks each changed
    field `data-reactive-dirty="true"` and the root `data-reactive-dirty="<count>"`
    (**absent at zero**). The full pass — not a per-field toggle — is required for
    radio groups: the deselected radio fires no event, so only re-scanning
    everything keeps its flag honest. File inputs and `contenteditable` editors
    (no `default*` baseline) are out of scope in v1.
  - **CSS vocabulary, zero Ruby.** `[data-reactive-dirty] .unsaved-badge { … }`
    reveals a badge; `[data-reactive-dirty]` on a field outlines just the changed
    control — the same pure-CSS pattern as `[data-reactive-busy]`.
  - **Baselines reset on the server re-render.** A plain replace re-connects and
    re-scans in `connect()`; an in-place morph keeps the element connected and
    fires no Stimulus lifecycle, so a `turbo:morph-element` listener re-scans after
    the morph writes fresh `default*` attributes — a `reply.morph` save clears the
    markers with no reload. (`reactive:applied` fires *before* the DOM mutation, so
    it is **not** a valid reset hook and is deliberately not used.)
  - **`warn_unsaved: true`** arms a navigate-away guard gated on the **live** dirty
    count — `beforeunload` and `turbo:before-visit`; a clean form never blocks.
    Documented caveats: browsers show their own generic `beforeunload` copy, and
    `turbo:before-visit` does not fire on restoration (Back/Forward) visits.
  - Both `reactive_root` kwargs are **consumed before the `mix`** (otherwise an
    unconsumed kwarg would render as a literal HTML attribute); `track_dirty` and
    `dirty:` **token-join** their `input->reactive#trackDirty` descriptor onto any
    existing `data-action` (they don't clobber it), so combining with your own
    `data:`/`on(...)` still needs `mix(...)`.

- **Latency simulator dev aid — `PhlexReactive.enableLatencySim(ms)` /
  `disableLatencySim()` (#102).** On localhost the click→morph round trip is
  ~5 ms, so the pending/loading/optimistic affordances added in #98/#99/#100
  (`aria-busy`, `disable_with:`, `busy_on`, optimistic hints) flash by too fast to
  see while developing or demoing them — the reason LiveView ships
  `liveSocket.enableLatencySim(ms)`. Two named exports from the client controller
  (the `setConfirmResolver` precedent) persist a per-action delay to
  `sessionStorage` under `"phlex-reactive:latency"`; `#perform` reads it live
  right before the `fetch` — after the busy window has already opened at enqueue —
  and awaits it, so the affordances become observable. The delay is session-scoped
  (clears when the tab closes, so you can't leave it on across sessions), read
  fresh per request (toggling takes effect on the next action with no reload), and
  a one-time console banner reminds you while it's active.
  - **Console handle, dev-gated.** importmap module exports are unreachable from
    the DevTools console, so the bootstrap attaches
    `window.PhlexReactive = { enableLatencySim, disableLatencySim }` — but **only**
    when the app authored `<meta name="phlex-reactive-env" content="development">`.
    The meta is app-authored (the engine can't inject into the host layout); the
    install generator's initializer ships the commented snippet, and the README
    documents it. Without the meta there is **no global handle** and `#perform`
    short-circuits on the `null` `sessionStorage` read — **zero production
    surface**. This finally lets a system spec observe `aria-busy` in a real
    browser (previously impossible on a ~5 ms trip), under both Puma and Falcon.

- **Request timeout + offline handling — `reactive:error` kinds `timeout` and
  `offline` (#101).** A server that never responded used to wedge a component's
  request queue *forever* — each action chains on the previous one, so one hung
  `fetch` froze every future action and the `finally` that clears `aria-busy` /
  the loading state never ran. Going offline just fail-fast-looped each click as
  `kind: "network"`. Two mechanisms close this:
  - **Timeout.** The fetch is bounded by `AbortSignal.timeout(ms)` — default
    **30 s**, configurable via a page-authored `<meta name="phlex-reactive-timeout">`
    (same pattern as the action-path meta; no server setting). On abort it fires
    `reactive:error` `kind: "timeout"` (retriable) and the queue advances, so the
    component recovers. `AbortSignal.timeout()` rejects with a `TimeoutError`
    `DOMException` (NOT `AbortError`), correctly distinguished from a genuine
    network `TypeError` in the fetch catch.
  - **Offline.** A gate at the **network boundary** (`#perform`, send time — so a
    request that enqueued while online but reaches the wire after a drop is still
    caught) short-circuits when `navigator.onLine === false`: it fires
    `reactive:error` `kind: "offline"` (retriable) and never sends, so the edit is
    not half-sent. `data-reactive-offline` is mirrored onto `<html>` (kept in sync
    by the `online`/`offline` events) as a pure-CSS hook, zero app JS.
  - **Explicit non-goal:** no automatic replay. A timed-out POST may have
    succeeded server-side, so even manual `retry()` can double-apply a
    non-idempotent action — make retryable actions idempotent or gate retry UI.
- **User-visible failure surface — render error bodies, `error_flash`,
  `dismiss_after:` (#100).** A failing action used to show the user *nothing*:
  the client read a non-OK body only for the console and discarded it, the
  endpoint's rescue paths could log but not display anything, a network failure
  had no server to render, and flashes never cleaned themselves up. Four pieces
  close the gap, all opt-in and status-preserving:
  - **Client renders non-OK turbo-stream bodies.** When `!response.ok` but the
    Content-Type is a turbo-stream, the body is now applied (an `error_flash`, or
    a plain controller's `status: :unprocessable_entity` validation reply, is
    SHOWN). The root gets `data-reactive-error="<kind>"` (styleable in pure CSS),
    cleared on the next success. Token safety is preserved: a 400 body never
    refreshes the held identity token (`#extractToken` no-ops unless a stream
    re-renders this element's id).
  - **`Phlex::Reactive.error_flash`** (default `nil`) — a `->(kind) { "message" }`
    lambda. When set, every rescue path (400/403/404) renders a turbo-stream flash
    into `flash_target` at the **same status** it returns today. Composes with
    `verbose_errors`: the flash wins the response body, the diagnostic still logs.
    A lambda that raises degrades gracefully (falls back to the bare/diagnostic
    body — never a 500).
  - **Offline fallback** — a server-rendered `<template data-reactive-error-flash>`
    the client clones into the flash region on a `network` failure (trusted
    markup, cloned verbatim — no client templating).
  - **`dismiss_after:` on `reply.flash`** — `reply.replace.flash(:error, msg,
    dismiss_after: 4000)` self-removes the flash after the timeout via a
    **document-level** handler (so it self-cleans broadcast-delivered flashes too).
    Wraps string content; a verbatim Phlex component owns its own lifecycle.
- **Declarative loading states — `loading:` / `disable_with:` on `on(...)` +
  `busy_on(:action)` (#99).** Between the click and the morph the UI was fully
  live and unchanged: no per-trigger feedback, buttons stayed enabled, and a
  rapid double-click enqueued a full duplicate POST (the queue serializes tokens,
  it does not dedupe). This adds Livewire's `wire:loading` + `phx-disable-with`
  without a Stimulus controller. `disable_with: "Saving…"` disables the trigger
  and swaps its text while pending — and because a disabled button fires no
  further clicks, a double-click now enqueues exactly **one** POST (the disable
  is the dedup). `loading: { disable:, class:, text:, to: }` is the full form:
  a loading class on the trigger or a `to:` target, plus disable + text. Both
  apply at **enqueue** (covering the queue wait, not just the fetch) and revert
  on settle — **guarded** so a disconnected trigger is skipped and a
  server-rendered new label is never clobbered; the disable/text swap deliberately
  do NOT apply during a `debounce:` quiet period, so a debounced `input` is not
  disabled mid-typing. Independently, **every** round trip now carries an
  always-on busy vocabulary for the whole enqueue→settle window — no Ruby needed:
  `data-reactive-busy="<action>"` on the trigger and root (a **space-separated
  set** on the root so concurrent actions don't clobber), `aria-busy` on the root
  (via a **pending counter**, cleared only when the last request settles), and
  `busy_on(:action)` to scope `data-reactive-busy` onto a spinner only while that
  action is in flight. Style it with pure CSS (`[data-reactive-busy] .spinner { … }`).
  The trigger is now captured from `event.currentTarget` (not `event.target`), so
  a `<button><span>` click disables/relabels the button, not the inner span.
  Emitted as `data-reactive-loading-param` (JSON) via the guarded-append pattern,
  so the bare-`on()` hot path stays byte-identical. **`loading:` and
  `disable_with:` are now RESERVED keyword names on `on(...)`** — like
  `debounce:`/`confirm:`/`throttle:`/`optimistic:`, they can no longer be used as
  free action params.
- **`optimistic:` on `on(...)` — declared, reversible visual hints (#98).**
  Reactive interactions no longer wait a full round trip for their first visual
  change — and a checkbox no longer fails to flip at all (the client's
  unconditional `preventDefault` used to suppress the native flip until the
  morph). `optimistic:` applies a small, always-reversible, **cosmetic**
  vocabulary the instant the trigger fires and **reverts** it if the action
  fails — Livewire's "flip it client-side, let the morph correct". Supported
  hints: `toggle_class:`/`add_class:`/`remove_class:` (on the trigger, or a `to:`
  selector scoped to the root), `checked: :keep` (a click-bound checkbox/radio
  skips `preventDefault` so it flips natively now), and `hide: true`. Hints are
  visual only (never data, never client state), applied **once per flushed
  enqueue** (a debounced trigger can't flap per keystroke), and reverted from
  every failure branch (redirected/http/content-type/network + client apply),
  guarded by `isConnected`. On **success there is no cleanup**: a root re-render
  overwrites the hint with server truth, while a reply that does not re-render
  the root (`reply.remove`, streams-only) leaves it standing — that's the
  `hide: true` + `reply.remove` instant-delete recipe. Emitted as
  `data-reactive-optimistic-param` (JSON) following the guarded-append pattern of
  `debounce:`/`confirm:`/`throttle:`, so the bare-`on()` hot path stays
  byte-identical. **`optimistic:` is now a RESERVED keyword name on `on(...)`** —
  like `debounce:`/`confirm:`/`throttle:`/`listnav:`, it can no longer be used as
  a free action param.
- **`on_client(event, ops)` + the `js` op builder — client-side DOM commands
  with ZERO round trips (#95).** Purely-visual interactions (tabs, dropdowns,
  accordions, class toggles) no longer cost a signed server round trip or a
  hand-written Stimulus controller. `js` is an immutable, chainable builder of
  declared DOM operations — `show`/`hide`/`toggle` (the `hidden` attribute) and
  `add_class`/`remove_class`/`toggle_class` — and `on_client(:click, js.…)`
  binds them to a DOM event the ONE generic controller applies locally via a
  new `runOps` action: **no token, no params, no fetch, ever** (the system spec
  wraps `window.fetch` with a counter and asserts zero). The op vocabulary is a
  fixed whitelist mirrored client-side: an unknown op name warns and is skipped
  while the rest of the chain still applies (client-side default-deny —
  `Object.hasOwn`-guarded so inherited Object members can't masquerade as ops),
  and malformed ops JSON degrades to a no-op. Targets are CSS selectors
  resolved WITHIN the component's root — nested reactive roots are never
  touched (the issue-#15 ownership rule) — with `:root` for the root element
  itself and a per-op `global: true` document escape. `window:`/`once:`/
  `outside:` compose exactly like `on(...)`'s #80 modifiers (outside-click
  closes a dropdown; window-bound triggers never `preventDefault`). Builder
  validation is loud at render time (a non-selector target or an empty class
  list raises; `on_client` rejects a non-`Phlex::Reactive::JS` or empty chain)
  rather than silent in the browser. Client ops are EPHEMERAL UI by design: any
  server re-render resets them — the LiveView JS-commands caveat, documented in
  the README — so state that must survive a re-render stays a signed `action`.
  Same-machine `rake bench` before/after: the token/render/coerce hot paths are
  untouched (state-backed token 201k → within noise; allocations byte-identical
  at 11/47 per token, 113 per render) — `on_client` is a new, separate path.
- **`js` client ops: allowlisted attribute ops, focus, dispatch, and animated
  transitions (#96).** The client-only vocabulary from #95 grows to cover the
  interactions apps otherwise fall back to hand-written Stimulus for. New builder
  verbs: `set_attr(to, name, value)` / `remove_attr(to, name)` /
  `toggle_attr(to, name)` for attribute state (the value rides as a string, so a
  boolean flag is a real `"true"`, never a valueless attribute); `focus(to)` and
  `focus_first(to)` (the first focusable descendant of the match — the opened-menu
  → first-menuitem case); and `dispatch(name, to: nil, detail: {})`, a **bubbling
  `CustomEvent`** other components/controllers can react to (raw
  `element.dispatchEvent` — the shared controller SHADOWS Stimulus's `this.dispatch`
  helper). `show`/`hide`/`toggle` gain a `transition: [during, from, to]` keyword:
  the class lists are applied around the visibility flip and cleaned up on
  `animationend`, with a `setTimeout` fallback so a non-animated element never
  leaves them stuck and never hangs the chain (later ops run immediately —
  cleanup is fire-and-forget). The **attribute-name allowlist is the
  security-critical part, enforced on BOTH sides (two-sided default-deny)**: at
  build time in `js.rb` (an offending name raises `ArgumentError`) and again in the
  client interpreter (a forged/hand-built op is `console.warn`-ed and skipped, so
  it can't bypass the Ruby guard). Refused, case-insensitively: event handlers
  (`/\Aon/i` → XSS), the URL-bearing set (`href`, `src`, `srcdoc`, `action`,
  `formaction`, `xlink:href` → a `javascript:` navigation surface), and `style`
  (CSS injection). The intended surface — class ops plus `hidden`, `disabled`,
  `open`, `selected`, `aria-*`, `data-*` — is documented in the README. Covered by
  Ruby specs (each verb's JSON shape; the allowlist raises for every refused name,
  case-insensitively), bun tests (attr ops apply; the interpret-time allowlist
  warns + skips a forged op; focus lands; `dispatch` emits a bubbling event with
  detail; the transition swaps `from`→`to` on the next frame and cleans up on both
  `animationend` and the timeout fallback), and a system spec that opens a drawer
  with a real fade, sets `aria-expanded`, and focuses the first control under Puma
  AND Falcon. Refs #96.
- **`reply.js(...)` + `broadcast_js_to` — server-pushed DOM ops over a
  `reactive:js` stream action (#97).** The server can now tell the client to do
  something other than swap HTML — focus the next field after a save, dispatch an
  app event to a toast host, add an unread badge in every viewer's tab — WITHOUT
  re-rendering to make it happen. `Response#js(ops)` (surfaced on the reply facade
  as `reply.<verb>.js(ops)`) chains a `reactive:js` op stream onto ANY reply via
  the immutable `stream()` plumbing, and `Streamable.broadcast_js_to(*streamables,
  ops, exclude:, visible_to:, target:)` pushes the SAME ops to every subscriber of
  a stream over `Turbo::StreamsChannel` (Action Cable AND pgbus — transport opts
  pass through `broadcast_transport_opts` like every other broadcast). `ops` is a
  `js` chain (or a raw `[[op, args]]` array), interpreted by the SAME frozen
  `CLIENT_OPS` whitelist as `on_client` through a THIRD custom stream action
  (`registerReactiveJs`, a sibling of `reactive:visit`/`reactive:token`): an
  unknown op warns + is skipped (client-side default-deny). **The ordering contract
  is correctness-critical**: the op stream is emitted AFTER all render streams, so
  a `focus("[name=next]")` op sees the post-render/post-morph DOM (Turbo applies
  streams in document order) — a system spec proves focus lands on a freshly
  morphed field under Puma AND Falcon. **The broadcast builder REJECTS focus-class
  ops** (`focus`/`focus_first` → `ArgumentError`): broadcasting focus would steal
  it in every subscriber's tab, so focus is an actor-reply concern only. The ops
  attribute is HTML-escaped exactly like `to_stream_token` (a raw interpolation
  would be an injection vector), and `reactive:js` is NOT a self-render — it never
  trips `#extractToken` or `carries_token_for?`, so the reply's token refresh is
  untouched (pinned by a bun test and a request spec). Covered by Ruby specs
  (immutable chaining; ops-last ordering; escaping; the broadcast focus rejection;
  transport-opt pass-through with the pgbus-absent path unchanged), bun tests (the
  handler applies ops via the shared interpreter; `target` root scoping; token
  safety), a request spec (both streams in order with the token intact), and the
  focus system spec. Refs #97.

- **`on(...)` event modifiers — `window:`, `once:`, `outside:`, `throttle:`
  (#80).** Four trigger patterns that previously forced a hand-written Stimulus
  controller are now declarable on `on(...)`. `outside: true` fires the action
  only for events whose target is OUTSIDE the component's root — the
  close-a-dropdown-on-outside-click pattern; an event inside the root is a
  complete client-side no-op (bailing before `preventDefault` and before the
  `reactive:before-dispatch` lifecycle event). It implies `window: true`, which
  binds the trigger via Stimulus's native `@window` descriptor for page-level
  events (`scroll`/`resize`). Window-bound triggers are NEVER
  `preventDefault`-ed — a mounted dropdown must not kill native link clicks
  elsewhere on the page — and skip the forced `type="button"`; the client
  decides this from `data-reactive-window-param` (emitted as an explicit
  `"true"` string — Phlex renders a boolean `true` attribute VALUELESS, which
  Stimulus's param reader sees as `""`, falsy). `once: true` appends Stimulus's
  `:once` action option (fire at most once, then unbind). `throttle:`
  (milliseconds) rate-limits LEADING-EDGE — the first event fires immediately,
  further events are dropped until the window elapses — the mirror of
  `debounce:` (trailing-edge); passing both raises `ArgumentError`. Suppression
  timers are keyed on action + target (window scroll events all share
  `event.target === document`, so two window-bound triggers on one component
  must not collide) and torn down on `disconnect()`. The bare `on(:x)` emission
  is pinned byte-identical by spec — the four names become RESERVED `on(...)`
  kwargs, no longer usable as free action params.

- **Single include + a default `#id` for record-backed components (#81).**
  `include Phlex::Reactive::Component` now pulls in
  `Phlex::Reactive::Streamable` automatically (ActiveSupport::Concern's
  dependency mechanism includes Streamable into the base FIRST — exactly the
  manual order the old two-include ceremony established), so one include is
  enough; the legacy explicit double include remains a harmless no-op. And a
  record-backed component (`reactive_record :todo`) gets `#id` for free:
  `dom_id(record)` via the render-context-free `Streamable#dom_id` — the id
  virtually every such component wrote by hand. An explicit `def id` always
  wins (normal method lookup). Deliberately NO class-name default for
  state-backed components — they're frequently multi-instance, so a class-name
  id would silently collide; they (and bare Streamable classes) keep the loud
  `NotImplementedError`, now with a message that says how to fix it. Caveat:
  two different component classes rendering the SAME record on one page
  collide on the default — give one a prefixed id
  (`def id = dom_id(@todo, "rich")`). The component generator emits the new
  short form. Same-machine `rake bench` before/after: allocations on the
  render/token hot paths are byte-identical (192 obj per `to_stream_replace`,
  100 per `render_component`, 47 per record-backed token, retained 0) and
  throughput is unchanged within run-to-run noise — the default costs one
  `respond_to?` + two memoized reads, and only for components that didn't
  define `#id`.

- **`reactive_compute` reducers are told which field changed — one reducer can
  express a multi-way/mutual rebalance (#75).** A compute reducer now receives a
  second argument, `meta = { changed }`: the name of the declared input the
  triggering `input` event edited, or `null` (a direct `recompute()` call, or a
  target this root doesn't own / didn't declare as an input — nested reactive
  roots stay excluded per #15). That's exactly what the mutual-rebalance shape
  ("three fields that must always sum to a total") needs — given the same value
  snapshot, the reducer branches on WHICH field is the free/derived one:

  ```js
  setComputeReducer("three_way_split", ({ field_a, field_b, field_c, total }, { changed }) => {
    if (changed === "field_c") return { field_a: total - field_c - field_b }
    return { field_c: total - field_a - field_b }
  })
  ```

  Fully backward compatible: a one-argument reducer just ignores `meta` — no
  Ruby DSL change, no markup change. One contract to know: because an output
  write dispatches a real change-guarded `input` event (#76), `recompute`
  re-enters with `changed` = the OUTPUT field's name (when it's also a declared
  input), so a branching reducer must be **convergent** — the re-entrant pass
  must compute the values already in the DOM so the change guard settles the
  chain (the example above does: deriving `field_a` back from the just-written
  `field_c` reproduces its current value; no write, no event, settled in one
  bounce). Documented in `compute.js`'s header and the `reactive_compute` docs;
  covered by bun unit tests including the issue's three-way rebalance verbatim
  with a bounded reducer-call count.

- **`Phlex::Reactive.verbose_errors` — diagnostic endpoint error bodies +
  dropped-param logging (#82).** An endpoint failure used to be a bare
  `head 400/403/404` and a silently-dropped param left no trace — debugging
  "nothing happens" meant reading the gem source. Now every failure is
  warn-logged as `[phlex-reactive] …` in EVERY environment, and with
  `verbose_errors` on (default `Rails.env.local?` — development AND test; off
  in production) the response also carries a plain-text diagnostic body the
  client already prints via `console.error`: a tampered/stale token (400,
  distinguishing signature-invalid from a token class that no longer resolves
  from a class that isn't reactive — `InvalidToken` now carries a `diagnostic`),
  an undeclared action (403, listing the declared actions), a registered
  authorization error (403, naming the error class and the action), and a
  missing record (404, naming the GlobalID). Param coercion additionally logs
  every dropped key with its full bracketed path and reason
  (`undeclared` / `uncoercible`), hinting when a flat name looks like the
  bracketed twin of a declared nested key (the #16/#21 confusion). Statuses
  never change with the flag, the client needs no changes, and the production
  coercion path does zero extra work (nil collector, early-return guards) —
  `rake bench:one[coerce_params]` before/after is unchanged within noise

- **Client lifecycle CustomEvents — `reactive:before-dispatch` /
  `reactive:applied` / `reactive:error` with `retry()` (#79).** The generic
  controller now dispatches three bubbling, composed events around every action
  round trip, so an app can toast an error, veto a dispatch, instrument latency,
  or build retry UI without forking the one controller.
  `reactive:before-dispatch` is cancelable and fires once per user gesture —
  post-`preventDefault`, post-`confirm:`, PRE-debounce — with
  `{ action, params, element }`; `event.preventDefault()` skips the round trip
  entirely (nothing is scheduled, debounced or not). `reactive:applied` fires
  with `{ action, params, html }` after the fresh token was captured and the
  streams were handed to `Turbo.renderStreamMessage` (Turbo applies them
  asynchronously — listen to Turbo's own events for post-morph timing).
  `reactive:error` fires in every failure branch with
  `{ action, params, kind, status?, body?, retry? }` where `kind` is one of
  `redirected | http | content-type | network` (all retriable) or `apply` —
  the fetch itself succeeded and the server already completed the mutation,
  but something AFTER it threw INSIDE THE CONTROLLER (a malformed response, a
  Turbo render error — NOT a throwing `reactive:applied` listener, whose
  exception `dispatchEvent` never propagates back per the DOM spec, so it
  can't reach this catch); `apply` carries NO `retry` at all, since retrying
  would re-POST an action that already succeeded. `retry()`
  (when present) re-enters the request queue — re-reading the freshest signed
  token and re-collecting the fields at send time, refiring no second
  before-dispatch — and no-ops with a `console.warn` once the component left
  the DOM. Events go out via raw
  `dispatchEvent` (Stimulus's `this.dispatch` helper is shadowed by the
  controller's own `dispatch` action method) on the root element, falling back
  to `document` when a plain replace detached it; the existing `console.error`
  logging is unchanged. Composes with plain Stimulus listening —
  `data-action="reactive:error->toast#show"` on an ancestor. Covered by unit
  (JS) and real-browser system specs; README "Failure UX & lifecycle events"
  and the security docs page document the contract.

- **Combobox keyboard navigation — `on(:search, …, listnav: "[role=option]")` (#72).**
  A search/combobox trigger can now declare client-side list navigation: Arrow
  Up/Down move a highlight among the option elements IN-BROWSER (no round trip),
  Enter picks the highlighted option by clicking its own `on(:select)` trigger
  (so the selection stays a normal signed reactive action), and Escape clears —
  all without a bespoke Stimulus controller. `listnav:` appends Stimulus's native
  keyboard filters (`keydown.down/up/enter/esc->reactive#listnav*`) to the input's
  `data-action` and marks the option selector; the generic controller's `listnav*`
  handlers own the ephemeral highlight (a `data-reactive-highlighted` attribute,
  never shipped as trusted state), mirroring `#recompute`. Only the highlight is
  client-side — selection is still a default-deny, signed action. No new client
  module (the handlers live in the existing controller); covered by unit (JS),
  request, and real-browser system specs green under Puma AND Falcon.

- **Keyboard triggers on `on(...)` via `event:` — Enter-to-submit /
  Escape-to-cancel with no client JavaScript.** `event:` is interpolated straight
  into the Stimulus action descriptor, so **Stimulus's native keyboard filters
  just work**: `on(:add, event: "keydown.enter")` emits
  `keydown.enter->reactive#dispatch` and the action fires only on Enter, not on
  every keypress. `event: "keydown.esc"` gives Escape-to-cancel. No new option to
  learn (it's Stimulus's own filter syntax), no client change, no vendored-client
  re-sync — and, deliberately, **no reserved `key:` keyword**, so `key` stays a
  normal action-param name (`on(:switch, key: "pgbus")` keeps passing `key`
  through as a param — no backward-incompatibility). Because a keyboard trigger
  isn't a click, it does not get the `type="button"` a click trigger does. One
  action per element still holds — bind Enter-save and Escape-cancel to separate
  elements. README documents it under "Keyboard triggers".
- **`reactive_compute` — client-side data bindings (no round trip).** A component
  can now declare a client-side computation that recomputes derived fields
  IN-BROWSER on `input`, with NO server round trip — the "instant" half of a
  new/unpersisted-record UX that previously required a hand-written Stimulus
  controller (e.g. an order calculator that rebalances a payment split as you
  type). Declare the binding in Ruby and register the matching reducer once in JS:

  ```ruby
  reactive_compute :payment_split,
    inputs:  %i[allowance cash leasing total],   # fields the reducer reads
    outputs: %i[allowance cash leasing]          # fields it writes (no POST)
  # in the view: div(**mix(reactive_root, reactive_compute_attrs(:payment_split)))
  # on the edited field: data-action="input->reactive#recompute"
  ```

  ```js
  import { setComputeReducer } from "phlex/reactive/compute"
  setComputeReducer("payment_split", ({ allowance, cash, leasing, total }) => ({
    allowance, leasing, cash: total - allowance - leasing,
  }))
  ```

  The generic controller runs the named reducer on `input`, writes only the
  declared outputs (leaving the edited field + caret alone), and — for each
  output whose value actually changed — dispatches a bubbling `input` event on
  the field so a chained summary repaints, matching the server's `set_value` +
  `dispatch("input")` contract (see #76). A missing/unregistered reducer is a
  no-op (a page never breaks because a binding wasn't wired up). When the same
  component ALSO carries `on(...)` (a persisted record, or a draft you sync), that
  debounced POST still fires and the server reply reconciles — so `reactive_compute`
  is the optimistic client paint, the server round trip is the source of truth.
  One math contract, two execution sites. New client module
  `phlex/reactive/compute` (auto-pinned by the engine like `confirm`).

- **Draft (unpersisted-record) tokens — `reactive_record` no longer crashes on a
  `new_record?`.** A record-backed component may now render an UNSAVED record (an
  order the user is building before it's saved). `reactive_token` omits the `gid`
  when the record isn't persisted (`to_gid` would raise `MissingModelIdError`) and
  relies on the declared `reactive_state` as the draft seed, so the token still
  signs cleanly and the client controller mounts. The draft is driven client-side
  (`reactive_compute`) until it's saved; once persisted, a re-render signs the
  `gid` as before. Combined with `reactive_compute`, this is the "persisted → server,
  new → in-browser" split as a first-class capability instead of a hand-rolled one.

- **Overridable / async confirm resolver — reuse your themed dialog (#55).**
  Follow-up to #52. The `confirm:` gate was hardcoded to the synchronous,
  browser-native `window.confirm`, so a reactive trigger was the one interaction
  a Hotwire app couldn't theme — every confirmable reactive action showed the
  unstyled native chrome instead of the app's `Turbo.config.forms.confirm`
  dialog. The client now resolves the confirmation through an overridable hook
  (`confirmResolver`, set via `setConfirmResolver` from `phlex/reactive/confirm`),
  defaulting to `window.confirm`. An app reuses its styled dialog in one line:
  `setConfirmResolver((m) => window.Turbo.config.forms.confirm(m))`. The resolver
  may be **async** — `dispatch` `preventDefault`s up front (preserving the #11
  submit-trigger guarantee), then `await`s the resolver and enqueues only on a
  truthy result; a falsy resolve or a rejection cancels the action and never
  leaks an unhandled rejection. Unset, behavior is byte-for-byte identical to
  0.4.5 (sync native confirm, no dependency); the `confirm:` markup/`on(...)` API
  is unchanged. README documents the one-line opt-in.

- **`reactive_root` helper — the whole reactive root in one spread (#48).**
  `reactive_attrs` doesn't emit `id:`, so an app could put `id:` on a *child*
  element and leave the controller root's `id` empty — which silently re-opened
  the #46 add-once-only bug (the client falls back to the first token in the
  response, the next action POSTs a foreign token, and the endpoint 403s).
  `div(**reactive_root)` emits the component `id` **and** `reactive_attrs` on one
  element, so the id can't land on the wrong node; `reactive_root(class:, data:)`
  deep-merges via `mix`, and an explicit `id:` override still wins. `reactive_attrs`
  is unchanged — existing `div(id:, **reactive_attrs)` components keep working. The
  generic Stimulus controller now also `console.warn`s on `connect()` when a
  reactive root has an empty `id`, so the failure surfaces on page load (a one-line
  hint) instead of on the second click. README/docs promote `div(**reactive_root)`.

- **File / multipart params in a reactive action (#34).** An action can now accept
  an uploaded file: declare `params: { file: :file }` (or `[:file]` for multiple).
  When the reactive root holds a populated `<input type="file">`, the client sends
  the action as multipart `FormData` instead of JSON — `token` + `act` + scalar
  params as fields, the file(s) appended — and the endpoint coerces `:file` to the
  `ActionDispatch::Http::UploadedFile`, passed through untouched. A non-file value
  sent to a `:file` param is dropped (the keyword default applies), consistent with
  the #16 coercion rules — and for a `[:file]` array, a non-file *element* (a
  forged/mixed payload) is rejected from the array too, so the internal coercion
  sentinel never leaks to the action. A `<input type="file" multiple>` keeps its
  array shape (`params[name][]`) even when the user picks exactly one file, so a
  `[:file]` schema still coerces it. Token threading and the re-render/morph are
  identical; only the request encoding changes when a file is present — so
  attaching a document/receipt/image stays a reactive action instead of dropping
  out to a bespoke controller + upload Stimulus controller. Covered end-to-end:
  server coercion (request specs), the FormData wire shape (bun unit tests), and a
  real browser upload under Puma + Falcon (system spec).

### Documentation

- **Corrected the broadcast render-cost mental model — "N subscribers = N
  renders" was wrong (#78).** A `broadcast_*_to` call renders the component
  ONCE and passes the finished `html:` to `Turbo::StreamsChannel`, so every
  subscriber of that stream shares one payload (the per-subscriber cost is
  transport-side). The render cost is per CALL — broadcasting one change to K
  different stream keys is K builds + K renders + K token signings of
  byte-identical HTML — and per-viewer rendering (`visible_to:`-style content)
  is the irreducible render-per-viewer case. Fixed in the performance docs
  page, the render micro-bench comment, and CLAUDE.md; also repointed stale
  `docs/performance.md` references to the docs app's performance page
  (`docs/app/views/docs/pages/performance.rb`). No behavior changed.

- **The auto-collected-params contract, spelled out (#64, #65, #66, #67).** Four
  gaps surfaced from building one model-scoped form (numeric fields that rebalance
  live). No behavior changed — the README now documents what the code already
  does:
  - **#67** — a **flat** param schema silently drops **bracketed** field names.
    Because the endpoint expands `invoice[date]` to `{ "invoice" => { … } }`
    *before* matching the schema, a flat `{ date: … }` matches nothing and the
    action gets keyword defaults with no error. The "Model-scoped form fields"
    section now warns to nest the schema under the model key to match the names.
  - **#65** — auto-collected sibling fields are read **at dispatch time**, not
    from a pre-event snapshot: a `change`/`input` trigger sees its own new value
    and every peer's current DOM value. Documented in a new "Auto-collected
    sibling fields — the read contract" subsection.
  - **#66** — reactive collection **includes `disabled` fields**, deliberately
    unlike a native `<form>` submit, so a read-only computed field (a synced
    `total`) reaches the action. Documented as intentional, with the `readonly`
    vs `disabled` guidance for form-submit parity.
  - **#64** — a `reactive_record` action can use the record for **identity +
    authorization only** and compute over live, unsaved params, returning
    `reply.streams(...)` to stream a partial update with **no persist and no
    broadcast**. Documented as a first-class "record-authorized, transient-state
    action" pattern in the `reply` section.

  The demo app (`docs/`) gains a **live payment-split rebalancer** example — three
  amounts that always sum to a total, editing one rebalances the peers — that
  makes #64–#67 browsable (model-scoped bracketed params, a disabled computed
  field the action still reads, siblings collected at dispatch, transient compute
  with no persist/broadcast). The **todo** and **inline-edit** examples gain
  Enter-to-add / Enter-to-save / Escape-to-cancel via the new `key:` filter,
  covered by request specs and a real-browser (Playwright) Enter-keypress test.
  Combobox keyboard navigation is tracked separately (#72) for the
  minimal-client-seam work.

### Changed

- **Linter: Standard → RuboCop.** The gem now lints with RuboCop (all new cops
  enabled, `NewCops: enable`) instead of StandardRB, so the suite teaches and
  enforces newer Ruby idioms that Standard leaves alone — chiefly the Ruby 3.4
  `it` implicit single block parameter (`map { it.foo }`) via
  `Style/ItBlockParameter: always`. The whole tree was autocorrected; the
  lib/app changes were the `|x| x.foo` → `it.foo` rename plus hash-brace
  spacing — behavior is unchanged and all specs are green. The gemspec and
  Rakefile are excluded from `Style/ItBlockParameter` (their `do |spec| … end`
  config blocks read better named); a nested Phlex content block and a scope
  lambda carry inline disables where blanket `it` would collapse two parameters
  or break a `where(room:)` kwarg shorthand; and blocks that fed a
  keyword-argument shorthand (`Component.new(todo:)`) were rewritten to an
  explicit `Component.new(todo: it)` so the `it` rename can't silently change
  the keyword. Component-
  aware relaxations (line length, `Lint/MissingSuper`, unused action params)
  are scoped to `spec/dummy/app/components/**`. `bundle exec standardrb` is now
  `bundle exec rubocop`; `rake`'s default runs `spec + rubocop`.
- **Added `rubocop-capybara` and `rubocop-thread_safety`.** Capybara lints the
  browser specs (clean today — the suite already uses waiting matchers).
  thread_safety stays on as a tripwire for unsafe shared mutable state on the
  request/broadcast path; its `ClassInstanceVariable` /
  `ClassAndModuleAttributes` cops are scoped off only in the three files whose
  flagged class-level state is deliberate and audited — module-level config
  (`lib/phlex/reactive.rb`, set once at boot), class-definition-time DSL
  registries (`component.rb`), and the per-thread view-context cache's integer
  generation counter (`streamable.rb`). An adversarial audit confirmed none are
  request-path hazards; the lazy `||=` config defaults are idempotent. (A
  follow-up may warm `verifier`/`renderer` at boot to remove even the
  benign-by-idempotency first-call race — out of scope for this lint change.)

### Removed

- **Dropped the `standard` development dependency** in favor of `rubocop`,
  `rubocop-capybara`, `rubocop-performance`, `rubocop-rake`, `rubocop-rspec`,
  and `rubocop-thread_safety`.

### BREAKING

- **Minimum Ruby is now 3.4** (was 3.2). Enabling the `it` block parameter
  requires Ruby 3.4, so `required_ruby_version` is `>= 3.4.0` and the CI matrix
  drops 3.2 and 3.3. Stay on phlex-reactive 0.3.x if you need Ruby 3.2/3.3.

### Fixed

- **`reactive_compute` output writes never fired real `input` events — chained
  repaints were dead in production (#76).** The controller's `recompute()` wrote
  each output with a bare `field.value = …` under a comment claiming the write
  fires the field's `input` listeners. Only the bun-test fake's custom `value`
  setter did that — real browsers never fire `input` on a programmatic `.value`
  write — so anything listening on a computed field (a chained summary repaint,
  a second compute) silently never ran outside the test suite. The controller now
  dispatches a real bubbling `new Event("input")` after each output write, and
  the write is **change-guarded**: a field is written (and the event dispatched)
  ONLY when the reducer's value differs from the field's current value
  (String-compared). The guard is load-bearing, not an optimization — the shipped
  `payment_split` example declares overlapping inputs/outputs, so an
  unconditional dispatch would re-enter `input->reactive#recompute` forever;
  with the guard, chains settle deterministically (the re-entrant pass writes
  nothing and stops). The bun-test fake now matches real DOM (no auto-fire on
  `.value` assignment; listeners run only through the controller's explicit
  `dispatchEvent`), with unit coverage for the unchanged-write no-op, the
  single bubbling dispatch, loop termination on the payment_split shape, and a
  chained listener firing via the dispatched event — plus a real-browser system
  assertion that a derived field repaints after typing. The misleading comments
  in `reactive_controller.js` and `compute.js` now describe the real contract.

- **`reply.flash` discarded its level — `:error` and `:notice` emitted
  byte-identical streams (#77).** `Response.flash_stream` declared the level as
  `_level` and never used it, so an app could not style errors red without
  abandoning the flash helper — while the public API and every README example
  pass a level. String flash content is now wrapped in
  `<div class="reactive-flash reactive-flash--{level}"
  data-reactive-flash-level="{level}">…</div>`, so the level reaches the wire as
  a style hook (class) and a script/test hook (data attribute); the level is
  HTML-escaped before landing in either attribute. **This intentionally changes
  the wire output for string flashes** (previously the bare string was appended
  with no wrapper) — restyle against `.reactive-flash--{level}` if you targeted
  the raw text node. The string itself keeps the exact pre-existing injection
  contract, now applied inside the wrapper: a plain String is HTML-escaped, an
  `html_safe` String passes verbatim. Phlex **component** content still renders
  VERBATIM — byte-identical to before, no wrapper (the caller owns the markup;
  a spec pins it). New config `Phlex::Reactive.flash_component = MyFlash`
  (default nil) renders string flashes through your own component instead of
  the default wrapper — instantiated `MyFlash.new(level:, content:)` and
  rendered through the existing render path; component content bypasses it.

- **`reactive_controller.js` used a relative `./confirm.js` import that 404'd under
  importmap-rails + Propshaft — taking down every Stimulus controller on the page (#57).**
  The #55 confirm resolver added `import { confirmResolver } from "./confirm.js"` to the
  client controller. Under importmap + Propshaft the controller is served at its
  **digested** URL, and a relative sibling import is left untouched (Propshaft's JS
  compiler rewrites only `RAILS_ASSET_URL(...)`, and the import map resolves **only**
  bare specifiers, never relative-resolved URLs). So the browser resolved `./confirm.js`
  against the digested controller URL and requested an **undigested**
  `/assets/phlex/reactive/confirm.js` → **404**. The throwing import meant
  `reactive_controller.js` never evaluated, and in an app that eagerly registers it the
  whole controllers entrypoint died — **every** Stimulus controller on the page stopped,
  with no obvious link to phlex-reactive. The fix imports the **bare** specifier the
  engine already pins (`phlex/reactive/confirm`), which resolves to the digested asset
  through the import map and mirrors how the gem already expects apps to import the
  module (`import { setConfirmResolver } from "phlex/reactive/confirm"`). Bundlers
  (esbuild/webpack/bun) resolve the bare specifier the same way they already resolve
  `phlex/reactive/reactive_controller`; the gem's bun JS suite resolves it via a new
  `tsconfig.json` `paths` alias. Covered by a bun unit test (the bare import resolves,
  and the source no longer carries the relative form). 0.4.5 was unaffected (inline
  `window.confirm`, no relative import).

- **Client mirror of #44: collections of *reactive* rows were STILL add-once-only in
  the browser — `#extractToken` read the FIRST token in the response, not this
  controller's own (#46).** The server fix in 0.4.2 (#44) made the `add` response
  correct — the container's fresh `reactive:token` stream is present — but the
  client still broke. After each action the reactive controller stores the
  response's fresh token for its NEXT dispatch; `#extractToken` did
  `html.match(/data-reactive-token-value="([^"]+)"/)` — the FIRST match in the whole
  body. On a collection of reactive rows the response is, in body order: the
  appended/prepended ROW (carrying its OWN token, since a reactive row is itself a
  `data-controller="reactive"` root) FIRST, then the container's `reactive:token`
  refresh LAST. So the list controller stored the ROW's token; its second dispatch
  sent a row token → failed verification → the second add silently did nothing. The
  fix reads the token that RE-RENDERS this controller's own element id — preferring
  the dedicated `reactive:token` stream targeting `this.element.id`, then a self
  `replace`/`update` of it — and otherwise keeps the existing token (never adopting
  a child row's or a sibling component's token). This is the exact client analogue
  of the #44 server rule: a stream "carries the token for C" only when it re-renders
  C itself, never when it inserts children into C. A request-level test can't catch
  this (the server response is already correct); covered by a bun unit test on the
  token selection AND a real two-click browser test (a collection of reactive rows →
  three rows after three adds) under Puma + Falcon. Refs cosmos#1939, #44, #30.

- **Collections of *reactive* rows were still add-once-only — a prepended/appended
  row's OWN token suppressed the container's token refresh (#44).** When an action
  appended/prepended a *reactive* child row into a container whose `#id` equals the
  append target (the most common collection shape — rows go directly into the
  container element), that single `append`/`prepend` stream carried BOTH
  `target="<container>"` and the row's own `data-reactive-token-value` (embedded in
  the `<template>`). `carries_token_for?` matched
  `include?("data-reactive-token-value") && include?(target)` in that one string →
  both true → it concluded the container's token was already fresh and **skipped**
  the container's `reactive:token` refresh. So the container (which owns the
  add/remove trigger) never rolled its token forward, and the second dispatch was
  rejected with the stale token — the list silently stopped after the first add.
  This hit both the hand-rolled `reply.streams(Row.prepend(...), …)` form **and**
  the `reactive_collection` / `reply.append`/`reply.prepend` helper, since they
  share the gate. Fixed by tightening `carries_token_for?`: a stream "carries the
  token for C" only when its action RE-RENDERS C itself (`replace`/`update`/
  `reactive:token` at C's target) — `append`/`prepend` (which insert *children*
  into C) never count, because a reactive child's token is not the container's. The
  idempotency the gate provided is preserved (a caller's own self-replace still
  suppresses the duplicate token) and the #30 sibling case still refreshes
  correctly. Covered at the request level: a reactive row appended twice in a row
  (the second using the token the first rolled forward) now succeeds, and each
  response carries a `reactive:token` stream targeting the container with a
  non-empty token. Refs cosmos#1939, #35, #30.

- **0.4.0 regression: re-renders lost the `request`, crashing `form_authenticity_token`
  and other request-dependent helpers (#42).** The 0.4.0 render-path perf rework
  built the cached off-request view context from a bare
  `ActionController::Base.new.view_context`, whose controller has `request == nil`.
  Any reactive component whose `view_template` calls `form_authenticity_token`,
  `protect_against_forgery?`, or a host-aware URL helper (all of which read
  `request.env`) then raised `NoMethodError: undefined method 'env' for nil` on
  **every** re-render — through the action endpoint AND on broadcasts — so any app
  with a reactive component rendering a Rails CSRF form could not adopt 0.4.0. Fixed
  by building the cached view context through a request-bound controller
  (`Phlex::Reactive.request_bound_view_context`), replicating exactly what
  `ActionController::Renderer#render` does to set up its mock request: an
  `ActionDispatch::Request` whose host is derived from the routes'
  `default_url_options`. The 0.4.0 `render_in` speedup is kept — the request is set
  up once when the per-thread context is built (not per render), and steady-state
  render throughput/allocations are unchanged (retained-per-render stays 0). Covered
  at the request level (a reactive `save` re-rendering a CSRF form returns 200, not
  500), the broadcast level (the form component broadcasts without crashing), and the
  unit level (a request is present on the cached context; host-aware `*_url` helpers
  resolve when the renderer carries routes).

- **Multipart path silently dropped an explicit nested-hash / array param (#39).**
  When an action declared a `:file` param alongside an explicit nested (hash/array)
  param, the nested param was dropped on the multipart path while the JSON path
  handled it correctly — the two encodings were asymmetric. The client's
  `#buildFormData` `JSON.stringify`'d a non-scalar param into one
  `params[key]='<json>'` field, which the server received as an un-decodable
  `String` leaf and dropped (nested hash → `{}`, array → key removed). Fixed
  client-side: `#buildFormData` now bracket-expands a nested object/array into
  `params[key][sub]` / `params[key][index][...]` fields (arrays use numeric
  indices) — the same Rails-form shape the server's `expand_bracket_keys` /
  `array_values` already parse, so a JSON body and a multipart body now coerce
  identically. The server is unchanged. One intentional divergence: an empty
  array/object as a whole param can't be carried by `FormData`, so the multipart
  path omits the key (the action's keyword default applies) rather than sending an
  explicit-clear `[]`/`{}`. Covered end-to-end: the bracketed multipart shape
  coerces correctly (request specs), a `:file` alongside a nested param both
  survive (request spec), and the FormData wire shape (bun unit tests).

- **`to_stream_token` emitted an EMPTY token, making non-self-rendering replies
  add-once-only (cosmos#1939).** `Streamable#to_stream_token` guarded on
  `respond_to?(:reactive_token)`, but `Component#reactive_token` is **private**, so
  the guard was false for every component and the refresh stream carried
  `data-reactive-token-value=""`. Any reply that opts out of the full-self replace
  but relies on the token-only refresh — `reply.streams` (#30) and the new
  `reply.append`/`reply.remove` (#35) — therefore rolled an empty token forward:
  the first action worked, then the next dispatch from that root was rejected (the
  stale/empty token fails verification) with no error. Fixed by checking private
  methods (`respond_to?(:reactive_token, true)`); a bare Streamable (genuinely no
  token) still skips correctly. The `reactive_collection` builders also now bind the
  **container** as the `token_component`, so an add/remove rolls the list root's
  token forward (the load-bearing part for repeated add/remove). Regression tests
  assert the token is non-empty AND re-verifies, and that a second add using the
  first reply's token succeeds.

### Changed

- **The browser suite now runs under two real servers — Puma and Falcon.** The
  `system` CI job runs as a matrix (`CAPYBARA_SERVER=puma` and `=falcon`), and a
  new `rake spec:system_servers` task runs both locally, so a reactive round trip
  is proven transport-agnostic across a sync (Puma, thread-pool) and an async
  (Falcon, fiber-per-request) server. `webrick` is **removed** as a test server
  (it isn't a real server) — `falcon` (with `protocol-rack`) replaces it as the
  alternative, registered via `Capybara.register_server(:falcon)`. No production
  dependency change; this is test infrastructure only.

- **CI now tests against Ruby 4.0** (added to the test matrix in `main.yml` and
  the pre-release matrix in `release.yml`, alongside 3.2/3.3/3.4; the lint and
  browser-system jobs also run on 4.0 now). Ruby 4.0 shipped December 2025 and is
  the current stable line. The gem requires no code changes for 4.0 — its
  dependencies and the patterns it uses (ObjectSpace::WeakMap, Data.define,
  Thread-locals, the MessageVerifier path) are stable across 3.4 → 4.0, and it
  directly requires none of the gems 4.0 moved from default to bundled.
  `required_ruby_version` stays `>= 3.2.0` (no upper bound, already permits 4.0).
  Verified empirically: the full unit/request/generator suite is green on Ruby
  4.0.5 with zero deprecation or unbundled-gem warnings.

### Added

- **`reactive_collection` — add/remove-row lists in one declaration (issue #35).**
  An add/remove-row list (line items, tags, comments, a notifications list) is one
  of the most common reactive surfaces, and every one re-implements the same
  orchestration by hand: append the row to the right container, remove it on
  delete, keep a count badge in sync, and swap an empty-state in/out as the list
  crosses 0↔1. `reactive_collection :items, item:, container:, count:, empty:,
  size:` declares that contract **once** on the container component, so each action
  is a single call: `reply.append(:items, model)` (row + count + empty-state
  clear), `reply.prepend(:items, model)`, and `reply.remove(:items, model_or_id)`
  (row + count + empty-state restore). The size badge and empty-state toggle are
  driven by the declared `size:` resolver, **re-counted server-side after the
  mutation** — so they're correct-by-construction (no off-by-one, no client-held
  count, consistent between the first render and the deltas). `count:`/`empty:`/
  `size:` are optional (omit them and only the row stream is emitted), and the new
  builders compose with `.flash`/`.stream` like any other reply. Reply governs the
  actor's HTTP response only; a cross-tab live list still broadcasts the row with
  `broadcast_append_to(..., exclude: reactive_connection_id)`. New
  `Phlex::Reactive::Component::CollectionDefinition`,
  `reactive_collection`/`reactive_collection_def`/`reactive_collection?` macros,
  and `Response.collection_append`/`collection_prepend`/`collection_remove` behind
  the `reply.*` surface.

- **`reply.streams` — partial update with a token-only refresh (issue #30).**
  `reply.streams(Totals.update(@item))` emits **exactly** the streams you pass —
  no forced full-self replace — so an action can re-render only part of a
  component (one total cell, one sub-region) while the rest of the DOM, including
  a sibling `<input>` the user is mid-typing in, is left untouched. The signed
  identity token still rolls forward: the endpoint appends a tiny
  `<turbo-stream action="reactive:token">` (new `Streamable#to_stream_token`) that
  carries the fresh `data-reactive-token-value` and is applied by an inert client
  action — a pure attribute write on the root, so the focused field + caret
  survive. This unblocks spreadsheet-like per-field grid editing that the old
  "every reply re-renders the whole component" behavior made unusable (you had to
  reach for `data-turbo-permanent`). `Response.streams(self, *)` is the underlying
  builder; `reply.streams(*)` is the bound form. Backed by a new `render_self:
  false` + `token_component` path in the endpoint — the legacy full-self-replace
  refresh (`reply.replace` / `reply.with`) is unchanged.

- **`reply` — the action-reply builder.** Control an action's reply with
  `reply.replace` / `reply.morph` / `reply.update` / `reply.remove` /
  `reply.redirect(url)` / `reply.with(*)`, chaining `.flash` / `.stream` /
  `.also_update` / `.also_replace` as before. `reply` is a subject-bound facade on
  the component, so the two warts of the old form disappear: no `self` to thread
  (`reply.morph`, not `Response.morph(self)`) and no constant to qualify — a
  namespaced component no longer needs a per-file `Response = …` alias, because
  `reply` is a method resolved on the component, not a lexical constant. It
  returns the same immutable value object the endpoint reads, so the return-value
  contract, immutability, and chaining are unchanged. `Phlex::Reactive::Response`
  remains fully functional but is now an internal detail — `reply` is the
  documented surface.

- **Morph response — focus-preserving re-render (issue #28).**
  `reply.morph` (and the opt-in `reply.replace(morph: true)`)
  re-renders a component in place via Turbo 8's bundled Idiomorph
  (`<turbo-stream action="replace" method="morph">`) instead of an outerHTML
  swap. The focused `<input>` and its caret survive the save, making per-field
  reactive editing — a "spreadsheet" grid where a debounced save fires while the
  user is still typing/tabbing — actually viable. Backed by the new
  `Streamable#to_stream_morph` primitive and a `morph:` flag on the
  `.replace` / `.broadcast_replace_to` class builders and `#also_replace`
  (live cross-tab updates can morph too). The default everywhere stays the plain
  replace (no `method="morph"` attribute), so existing components are unchanged.
  No new dependency — Idiomorph ships with `turbo-rails >= 2.0`.
- **Input/select param-binding helpers (issue #23).** `reactive_input(:value,
  …)` and `reactive_select(:status, …) { … }` render a form control already bound
  to an action param — no hand-written `name: "value"` magic string to forget
  (which silently leaves the action with no params). `reactive_field(:param,
  **attrs)` returns just the attribute hash to spread onto any control; an
  explicit `name:` still wins as an escape hatch. The trigger stays on the
  button, so focusing the field doesn't dispatch and collapse edit mode.
- **`accepts_nested_attributes_for` helper (issue #24).** `nested_update!(:address,
  address)` maps a declared nested param straight onto `<assoc>_attributes` and
  carries the existing associated record's id, so `update_only:` matches it in
  place instead of building a second `has_one` — replacing the per-editor
  `*_attributes` + id-preservation boilerplate that was easy to get subtly wrong.
  `nested_attributes(:address, address)` returns the id-merged hash without
  updating, for combining with other attributes.
- **`Response#also_update` / `#also_replace` (issue #25).** Re-render a companion
  element alongside self without dropping to raw `turbo_stream_builder`:
  `Response.replace(self).also_update("page_heading", html: @record.name)` adds an
  update stream for an arbitrary DOM id (`html` is a string or a Phlex component,
  rendered through the configured renderer), and `.also_replace(other_component)`
  re-renders another Streamable component targeting its own `#id`. Both are
  immutable and additive, so the self-replace still refreshes the signed token.
- **Boot-time integration guards (issue #26).** Two silent first-run failures now
  surface a clear warning. A host catch-all route (`match "*path", …`) that
  shadows the engine's appended `POST /reactive/actions` (every reactive POST
  404s) is detected at boot via a route-recognition check
  (`Phlex::Reactive.action_route_ok?`), logging how to exempt the path. And when
  `data-controller="reactive"` elements are on the page but no controller
  connected — the `lazyLoadControllersFrom` case where the gem's controller was
  never registered — the client runtime logs a console warning naming the fix.
  The README gains an "Integration troubleshooting" section covering both.
- **Nested & array param types (issue #16).** Action param schemas can now
  declare arrays and nested hashes, not just scalars: wrap a type in an array
  (`bank_account_ids: [:integer]`) for an array param, or wrap a hash schema in
  an array (`invoice_items_attributes: [{ id: :integer, quantity: :float,
  _destroy: :boolean }]`) for Rails-style nested attributes. Coercion recurses
  per field, drops undeclared nested keys (no mass assignment), and accepts an
  array as either a JSON array or a Rails index hash (`{ "0" => …, "1" => … }`).
  A malformed (present-but-non-array) value for an array param is dropped — not
  coerced to `[]` — so a bad payload can't read as an explicit "clear all" on an
  `update!(declared_array:)`; a real empty array still passes through as `[]`.
  A reactive form can now mirror a normal nested-attributes update in one action
  instead of being forced into a per-row component architecture.
- **Debounce option on `on(...)` (issue #17).** A trigger can declare
  `on(:update, event: "input", debounce: 300)` (milliseconds) to coalesce rapid
  events — typically keystrokes — into a SINGLE action round trip fired after the
  quiet period, instead of one POST per keystroke. A `blur` flushes a pending
  dispatch so the last edit is never dropped, `preventDefault` still fires
  synchronously (a debounced `submit` won't navigate), and the debounced round
  trip still goes through the per-component queue so token threading holds.
  Omitting `debounce:` keeps the immediate-dispatch default.

### Performance

- **Re-render is ~2× faster with ~half the allocations.** `render_component` now
  renders through phlex-rails' lightweight `#render_in` against a memoized
  off-request view context, instead of `ActionController.renderer.render` (which
  dragged in ActionView's `TemplateRenderer`/`LookupContext`/log subscriber).
  Measured same-machine before/after: `render_component` 6.99k→14.1k i/s (212→99
  obj/call); `to_stream_replace` 4.60k→8.00k i/s (331→191 obj/call). HTML is
  byte-identical and the full Rails helper set (`dom_id`/`url_for`/`t`/CSRF) still
  works. The biggest win is on the **broadcast** path (N subscribers = N renders,
  no HTTP to amortize against); at the full-request level the Rails stack + DB
  dominate, so request throughput is roughly unchanged.

- **View context, Turbo `TagBuilder`, and flash builder are memoized** per
  component class (the comment used to claim this; now it's true). Keyed on the
  configured renderer's identity so swapping `Phlex::Reactive.renderer` rebuilds,
  and reset on Rails code reload (`config.to_prepare`) so a reloaded controller
  is never served stale.

- **Smaller per-render allocations on the token path.** `reactive_token`
  precomputes its ivar symbols + state string-keys per class (14→11 obj/call,
  state-backed), and `on(:action)` skips re-serializing an empty params hash
  (6→5 obj/call). The bracket-key regex in param coercion is hoisted to a frozen
  constant.

- **Client: the page-stable action path is resolved once per controller** instead
  of a `querySelector` per dispatch. CSRF token and pgbus connection id stay live
  (they can rotate).

- **Benchmark harness + CI report.** `rake bench` (micro: render/token/coerce) and
  `rake bench:request` (end-to-end via derailed) measure the hot paths; a CI
  `bench` job runs them on every PR and uploads the report as an artifact
  (run-and-report, not a hard gate). See `docs/performance.md` and the `/perf`
  command.

### Fixed

- **Model-scoped form fields feed a nested param (issue #21).** A Rails
  `Form(model: @invoice)` posts flat bracketed keys (`invoice[date]`,
  `invoice[status]`) because the client keeps each input's `name` verbatim. The
  server did exact-key matching, so a nested schema (`params: { invoice: { date:
  :string } }`) looked for the literal key `"invoice"`, never found it, and
  dropped the whole param. Param normalization now expands bracket notation
  before coercion — `invoice[date]` nests under `invoice`, and
  `items_attributes[0][qty]` becomes the Rails index-hash form the array coercer
  already understands. A nested schema matches a normal Rails form with zero
  field renaming, which is what makes the issue #16 nested-param types useful for
  real forms. Pre-nested objects, plain scalars, and non-string values (a
  checkbox boolean) pass through unchanged.
- **Nested reactive roots no longer leak fields (issue #15).** When a reactive
  component is rendered inside another (both are `data-controller="reactive"`
  roots), an action on the outer root previously swept *every* descendant named
  input — including the nested roots' inputs — into its own params. Field
  collection now stops at nested reactive roots: an action collects only the
  inputs whose nearest `[data-controller~="reactive"]` ancestor is its own root.
  Outer flat fields and per-row reactive editing compose cleanly, with no
  name-disjointness workarounds.

## [0.2.6] - 2026-06-25

### Added

- **Action response control via `Phlex::Reactive::Response`.** An action MAY now
  return a `Response` to govern the actor's HTTP reply, instead of only the
  implicit single re-render. Returning anything else keeps the legacy default
  (re-render the component in place), so existing actions are unaffected.
  - `Response.replace(self)` / `.update(self)` — explicit re-render.
  - `Response.replace(self).flash(:error, msg_or_component)` — surface a
    validation error / notice (the `#1` driver). `.flash` is additive on a
    self-replace, so the component's signed token always refreshes. Flash
    content is supplied explicitly (the render context is off-request — there is
    no Rails `flash`); pass a string or a Phlex component. Target container is
    `Phlex::Reactive.flash_target` (default `flash`).
  - `Response.remove(self)` — drop the element (e.g. a moderation queue). New
    instance helper `Streamable#to_stream_remove` backs it.
  - `Response.redirect(url)` — client-side `Turbo.visit` for when the current
    URL is dead (e.g. a slug rename). Rides a 200 turbo-stream carrying a
    `reactive:visit` custom action (registered in the client), **not** an HTTP
    3xx (which the client bails on). Pass a `*_url`.
  - `Response.with(*streams)` / `#stream(*more)` — multi-stream (replace self +
    a sibling component).
- The endpoint guarantees the component's own replace is present (token refresh)
  for non-remove/redirect responses, and never double-prepends when the action
  already included a self-targeted stream.

## [0.2.5] - 2026-06-25

### Fixed

- **Form submit navigated instead of running the reactive action.** A component
  wired with `on(:save, event: "submit")` on a real `<form>` let the browser
  submit natively (full POST to the form's `action`), because
  `dispatch()` deferred `event.preventDefault()` into the request-queue microtask
  — too late, since `preventDefault()` only works synchronously within the event
  dispatch. For `click` triggers there's no default to miss, so it was invisible;
  for `submit` the form navigated (e.g. `POST /` → routing error). `dispatch()`
  now calls `preventDefault()` synchronously (and captures the action/params up
  front, so the deferred work never re-reads a reset event object). Guarded by a
  bun unit test (`spec/javascript/reactive_controller.test.js`) that asserts the
  synchronous call and fails on the pre-fix deferred code. Closes #11.

## [0.2.4] - 2026-06-25

### Fixed

- **Reactive save silently dropped rich-text / custom-editor fields.** The
  client's field auto-collection (`#collectFields`) queried only
  `input[name], select[name], textarea[name]`, so a named rich-text editor
  (`lexxy-editor`, `trix-editor`) or any `[contenteditable]` was skipped — a
  reactive `save` posted an empty value and silently wiped the field, with no
  error. `#collectFields` now also reads named custom editors and contenteditable
  elements (by `name` *attribute*, since a plain element has no `name` IDL
  property), reading the serialized `.value` else the contenteditable text. It
  only fills a name the standard controls left absent or empty, so a hidden input
  a rich editor mirrors into (e.g. Trix) still wins when populated. The vendored
  client copy the system suite runs (`spec/dummy/public/vendor/...`) is now kept
  byte-identical to source by a guard spec, so the browser tests never validate
  stale client code again. Closes #8.

### Documentation

- Documented the combined record + state identity (the `{c, gid, s}` token
  shape): the README, `docs/architecture.md`, and `docs/security.md` no longer
  frame `reactive_record` and `reactive_state` as mutually exclusive. (#9)

## [0.2.3] - 2026-06-24

### Fixed

- **Record-backed components silently lost `reactive_state` every action.** When
  a component declared BOTH `reactive_record` and `reactive_state`, the state
  branch was dead: `reactive_token` signed only the record GID and
  `from_identity` rebuilt with only the record — so the listed instance vars
  (e.g. `attribute`, `editing`) reset to their `initialize` defaults on every
  action. This broke the documented `inline_edit` example (clicking "edit"
  couldn't stay in edit mode; `save` wrote the wrong/blank column) and quietly
  voided the docs' promise that `@attribute` is signed/tamper-proof.
  `reactive_token` now signs the record GID AND the declared state into one
  `MessageVerifier` payload, and `from_identity` restores both — record + state
  are composable, and the state stays tamper-proof. Record-only (`{c, gid}`) and
  state-only (`{c, s}`) token shapes are unchanged; a signed `false` survives the
  round trip (only a genuinely absent value falls back to the `initialize`
  default). No API changes. Closes #6.

## [0.2.2] - 2026-06-24

### Fixed

- **Record-backed component built with a different init keyword by the action
  endpoint vs the broadcast path.** The click path (`Component.from_identity`)
  builds with `reactive_record_key` (the `reactive_record :name`), but the
  broadcast path (`Streamable.build` → `model_param_name`) built with the
  demodulized, underscored class name. They only agreed when the class name
  happened to equal the record name — otherwise one path worked and the other
  raised `ArgumentError: missing keyword`. The README's own `Todos::Item`
  (`reactive_record :todo`, `Item` ≠ `todo`) hit this on broadcast.
  `model_param_name` now prefers `reactive_record_key` when set, so a single
  `initialize(<record>:)` satisfies both clicks and broadcasts. `Streamable`-only
  components (no `reactive_record`) keep the demodulized-class-name default, and
  an explicit `def self.model_param_name` override still wins. No API changes.
  Closes #4.

## [0.2.1] - 2026-06-24

### Fixed

- **Zeitwerk eager-load crash in host apps.** A host app with
  `config.eager_load = true` (the production default) runs
  `Zeitwerk::Loader.eager_load_all`, which walked this gem's loader and raised
  `Zeitwerk::NameError` on two files that don't follow Zeitwerk's
  file→constant rule: `version.rb` (defines `VERSION`, not `Version`) and the
  Rails generators under `lib/generators` (whose path/constant scheme is
  intentionally non-Zeitwerk). The loader now requires `version.rb` up front and
  ignores it, and ignores `lib/generators` (Rails loads generators itself), so
  the gem eager-loads cleanly. Added a regression spec that calls
  `eager_load_all`. No API changes.

## [0.2.0] - 2026-06-24

### Added

- **Actor-echo suppression.** `broadcast_*_to` now accepts `exclude:` (and
  `visible_to:`), forwarded to the stream transport. Pass
  `exclude: reactive_connection_id` from an action so the actor doesn't receive
  the echo of its own broadcast — making `append`/`prepend` and optimistic UI
  safe. The client sends its SSE connection id as `X-Pgbus-Connection`; the
  endpoint exposes it via `Phlex::Reactive.current_connection_id` /
  `reactive_connection_id`. Honored by pgbus; ignored (harmless) on Action Cable.

### Requires

- **pgbus >= 0.9.4** when using `exclude:`/`visible_to:` — it ships the
  `exclude:`/`visible_to:`/`event:` forwarding through Turbo's broadcast
  helpers. phlex-reactive still works on Action Cable without pgbus; the
  `exclude:` argument is simply ignored there.

## [0.1.0] - 2026-06-20

### Added

- `Phlex::Reactive::Streamable` — class methods (`replace`, `update`, `append`,
  `prepend`, `remove`) and broadcast methods (`broadcast_replace_to`, ...) that
  render a Phlex component as an auto-targeted Turbo Stream by its stable `id`.
- `Phlex::Reactive::Component` — declare client-invokable `action`s with a param
  schema; `reactive_record` (record-backed, GlobalID identity) and
  `reactive_state` (record-less, signed state); `reactive_attrs` and `on(...)`
  view helpers.
- `Phlex::Reactive::ActionsController` — one signed-identity endpoint behind all
  reactive components; default-deny actions, schema-coerced params,
  transactional action execution.
- Generic `reactive` Stimulus controller — per-component request serialization,
  synchronous token threading, auto field collection; no per-feature controllers.
- Rails engine — mounts the action endpoint, registers and auto-pins the client
  runtime for importmap apps.
- **Generators.** `rails g phlex:reactive:install` registers the `reactive`
  Stimulus controller (eagerly) and writes a config initializer.
  `rails g phlex:reactive:component Name [actions] [--record name | --state vars]`
  scaffolds a reactive component (and an RSpec spec when the app uses RSpec),
  state-backed by default or record-backed with `--record`.

[Unreleased]: https://github.com/mhenrixon/phlex-reactive/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/mhenrixon/phlex-reactive/compare/v1.0.0.rc1...v1.0.0
[1.0.0.rc1]: https://github.com/mhenrixon/phlex-reactive/compare/v0.19.5...v1.0.0.rc1
[0.19.5]: https://github.com/mhenrixon/phlex-reactive/compare/v0.19.4...v0.19.5
[0.19.4]: https://github.com/mhenrixon/phlex-reactive/compare/v0.19.3...v0.19.4
[0.19.3]: https://github.com/mhenrixon/phlex-reactive/compare/v0.19.2...v0.19.3
[0.19.2]: https://github.com/mhenrixon/phlex-reactive/compare/v0.19.1...v0.19.2
[0.19.1]: https://github.com/mhenrixon/phlex-reactive/compare/v0.19.0...v0.19.1
[0.19.0]: https://github.com/mhenrixon/phlex-reactive/compare/v0.18.0...v0.19.0
[0.18.0]: https://github.com/mhenrixon/phlex-reactive/compare/v0.17.0...v0.18.0
[0.17.0]: https://github.com/mhenrixon/phlex-reactive/compare/v0.16.14...v0.17.0
[0.16.14]: https://github.com/mhenrixon/phlex-reactive/compare/v0.16.13...v0.16.14
[0.16.13]: https://github.com/mhenrixon/phlex-reactive/compare/v0.16.12...v0.16.13
[0.16.12]: https://github.com/mhenrixon/phlex-reactive/compare/v0.16.11...v0.16.12
[0.16.11]: https://github.com/mhenrixon/phlex-reactive/compare/v0.16.10...v0.16.11
[0.16.10]: https://github.com/mhenrixon/phlex-reactive/compare/v0.16.9...v0.16.10
[0.16.9]: https://github.com/mhenrixon/phlex-reactive/compare/v0.16.8...v0.16.9
[0.16.8]: https://github.com/mhenrixon/phlex-reactive/compare/v0.16.7...v0.16.8
[0.16.7]: https://github.com/mhenrixon/phlex-reactive/compare/v0.16.6...v0.16.7
[0.16.6]: https://github.com/mhenrixon/phlex-reactive/compare/v0.16.5...v0.16.6
[0.16.5]: https://github.com/mhenrixon/phlex-reactive/compare/v0.16.4...v0.16.5
[0.16.4]: https://github.com/mhenrixon/phlex-reactive/compare/v0.16.3...v0.16.4
[0.16.3]: https://github.com/mhenrixon/phlex-reactive/compare/v0.16.2...v0.16.3
[0.16.2]: https://github.com/mhenrixon/phlex-reactive/compare/v0.16.1...v0.16.2
[0.16.1]: https://github.com/mhenrixon/phlex-reactive/compare/v0.16.0...v0.16.1
[0.16.0]: https://github.com/mhenrixon/phlex-reactive/compare/v0.15.5...v0.16.0
[0.15.5]: https://github.com/mhenrixon/phlex-reactive/compare/v0.15.4...v0.15.5
[0.15.4]: https://github.com/mhenrixon/phlex-reactive/compare/v0.15.3...v0.15.4
[0.15.3]: https://github.com/mhenrixon/phlex-reactive/compare/v0.15.2...v0.15.3
[0.15.2]: https://github.com/mhenrixon/phlex-reactive/compare/v0.15.1...v0.15.2
[0.15.1]: https://github.com/mhenrixon/phlex-reactive/compare/v0.15.0...v0.15.1
[0.15.0]: https://github.com/mhenrixon/phlex-reactive/compare/v0.14.4...v0.15.0
[0.14.4]: https://github.com/mhenrixon/phlex-reactive/compare/v0.14.3...v0.14.4
[0.14.3]: https://github.com/mhenrixon/phlex-reactive/compare/v0.14.2...v0.14.3
[0.14.2]: https://github.com/mhenrixon/phlex-reactive/compare/v0.14.1...v0.14.2
[0.14.1]: https://github.com/mhenrixon/phlex-reactive/compare/v0.14.0...v0.14.1
[0.14.0]: https://github.com/mhenrixon/phlex-reactive/compare/v0.9.0...v0.14.0
[0.9.0]: https://github.com/mhenrixon/phlex-reactive/compare/v0.2.6...v0.9.0
[0.2.6]: https://github.com/mhenrixon/phlex-reactive/compare/v0.2.5...v0.2.6
[0.2.5]: https://github.com/mhenrixon/phlex-reactive/compare/v0.2.4...v0.2.5
[0.2.4]: https://github.com/mhenrixon/phlex-reactive/compare/v0.2.3...v0.2.4
[0.2.3]: https://github.com/mhenrixon/phlex-reactive/compare/v0.2.2...v0.2.3
[0.2.2]: https://github.com/mhenrixon/phlex-reactive/compare/v0.2.1...v0.2.2
[0.2.1]: https://github.com/mhenrixon/phlex-reactive/compare/v0.2.0...v0.2.1
[0.2.0]: https://github.com/mhenrixon/phlex-reactive/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/mhenrixon/phlex-reactive/releases/tag/v0.1.0
