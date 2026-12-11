# frozen_string_literal: true

module Views
  module Docs
    module Pages
      # The reference home for the `on(...)` API — declaration, the param schema,
      # event triggers, timing modifiers, and the page-level modifiers from #80.
      # The param-types table mirrors the README (:355–385) so there is one source
      # of truth for the names and semantics.
      class ActionsEvents < DocsUI::Page
        title 'Actions & events'
        eyebrow 'Guide'
        description 'Bind DOM events to default-deny reactive Phlex actions in Rails: declare on(...) handlers, coerce input via a param schema, add keyboard and timing modifiers'

        def lead
          'How a DOM event becomes a server action: `action` declares what the ' \
            'client may invoke, `on(...)` wires an element to it, a param schema ' \
            'coerces the input, and event/timing modifiers cover the page-level ' \
            'patterns that would otherwise need a hand-written Stimulus controller.'
        end

        def content
          declaring
          param_schema
          custom_types
          transaction_opt_out
          keyboard
          timing
          await_settled
          modifiers
          shortcuts
          keep_default
          reserved
          client_only
        end

        private

        def declaring
          DocsUI::Section('Declaring an action, binding an event') do
            md <<~MD
              A reactive action is a two-step contract. `action :name` on the class
              declares the method the client may invoke — **default-deny**, so a
              public method with no `action` line is unreachable. `on(:name)` on an
              element wires a DOM event to that action: it emits the signed
              `data-reactive-*` attributes the one generic Stimulus controller reads.

              ```ruby
              class Counter < ApplicationComponent
                include Phlex::Reactive::Component

                reactive_record :counter
                action :increment            # declared → invokable
                action :decrement

                def increment = @counter.increment!(:value)
                def decrement = @counter.decrement!(:value)

                def view_template
                  div(**reactive_root) do
                    button(**on(:decrement)) { "−" }
                    span { @counter.value }
                    button(**on(:increment)) { "+" }
                  end
                end
              end
              ```

              `on(:action, event: "click")` defaults to a click and adds
              `type="button"` (so a bare button inside a `<form>` can't submit it).
              The event flows **client → endpoint → action → re-render**: the click
              POSTs the signed token, the endpoint verifies it and runs the declared
              method, and the component re-renders into its own `#id`. No routes, no
              partial, no hand-picked Turbo target.
            MD

            DocsUI::Callout(:note, title: 'Combining on(...) with other attributes') do
              md <<~MD
                `on(...)` returns a `data:` hash. Merging it with another `data:`/
                `class:` with a bare `**` **clobbers** the `data-action` the
                descriptor rides on. Use Phlex's `mix` to deep-merge:

                ```ruby
                button(**mix(on(:increment), class: "btn", data: { testid: "inc" })) { "+" }
                ```
              MD
            end
          end
        end

        def param_schema
          DocsUI::Section('Passing input — the param schema') do
            md <<~MD
              An action that takes input declares its params. Only declared keys
              reach the method, each **coerced to its declared type**; anything not
              in the schema is dropped before your method runs (no raw mass
              assignment). The schema is **compiled once at declaration** — a typo'd
              type symbol raises `Phlex::Reactive::UnknownParamType` at class load,
              not silently at click time.

              ```ruby
              action :rename, params: { title: :string }
              def rename(title:)
                authorize! @todo, :update?      # the signature is not authorization
                @todo.update!(title:)
              end
              ```

              | Type | Coercion | Dropped when |
              |---|---|---|
              | `:string` | the default; used raw | — |
              | `:integer` | `to_i`: blank and `"abc"` are `0`, `"12abc"` is `12` | never |
              | `:float` | `to_f`: blank and `"abc"` are `0.0`, `"12abc"` is `12.0` | never |
              | `:strict_integer` | `Integer(value, 10)` | blank, non-numeric, a fraction |
              | `:strict_float` | decimal notation → `Float` | blank, non-numeric, hex, out of range |
              | `:boolean` | truthy string → `true`/`false` | — |
              | `:date` | ISO8601 → `Date` | won't parse |
              | `:datetime` | ISO8601 → `Time` | won't parse |
              | `:decimal` | `BigDecimal(value)` | non-numeric |
              | `:file` | `ActionDispatch::Http::UploadedFile`, untouched | a non-file value |

              **Drop, don't fabricate.** A value that won't coerce is dropped, so the
              method receives its keyword default. Give every declared param a
              default (`def rename(title: nil)`) so a dropped value has somewhere
              to land.

              **`:integer` and `:float` are the exception: they never drop.** `to_i`
              and `to_f` read a cleared number field as `0` and `"12abc"` as `12`,
              so an action can't tell a blank field from a typed `0`. When `0` means
              something (a quantity, a cap, a price), declare the strict type:

              ```ruby
              action :save, params: { quantity: :strict_integer, weight: :strict_float }
              def save(quantity: nil, weight: nil)   # nil when blank or unparsable; a typed 0 stays 0
                authorize! @widget, :update?
                @widget.update!(quantity:, weight:)
              end
              ```

              `:strict_integer` reads base 10 only, so `"0x10"` drops and `"010"` is
              `10`. A fraction drops even when it is whole, so a JSON `1.0` is
              dropped too. `:strict_float` drops hex and a string too large or too
              small for a Float (`"1e400"`, `"1e-400"`). Both accept a JSON number
              as well as a string, and both ignore surrounding whitespace. The one
              limit: a bare `1e-400` in a JSON body is already `0.0` when the parser
              hands it over, so it arrives as zero. A form field's value is a
              string, so it drops as usual.

              Nested and array params compose. A `params: { invoice: { date: :string } }`
              matches bracketed field names (`invoice[date]`) after the endpoint
              expands the brackets — so the schema must mirror the field **names**,
              not the conceptual params. A flat `{ date: :string }` against
              `invoice[date]` inputs matches nothing and the value is silently
              dropped.

              **Checkbox groups.** Controls sharing a name that ends in `[]` are
              collected as an **array of the chosen values**: a ticked box
              contributes its `value`, an unticked one nothing, a `<select
              multiple>` its selected options. Declare it as an array type.

              ```ruby
              action :save, params: { features: [:string] }
              # <input type="checkbox" name="features[]" value="news">
              ```

              Nothing ticked is an **empty array**, not a missing key, so an action
              can tell a cleared group from one that never rendered. That holds
              over a form body too, which the client uses as soon as a file input
              holds a file: an empty array can't be written there, so the client
              names the cleared group in `empty_groups[]` and the endpoint sets it
              to `[]`. This works for params declared as an array at the top
              level, by their plain name or with the component's
              `reactive_scope`. A group declared one level down keeps its keyword
              default. The README has the details.

              Three shapes keep their own meaning: a lone checkbox without `[]`
              stays the yes/no boolean, a radio group keeps its single checked
              value with or without `[]`, and a hidden input sharing a name with a
              checkbox is that box's **companion** — Rails' `check_box` emits one
              carrying the `unchecked_value`, `"0"` by default — and contributes
              nothing. A hidden input *without* a same-named checkbox is an
              ordinary value, the usual shape for a list JS maintains.
            MD

            DocsUI::Callout(:tip, title: 'Files & multipart') do
              md <<~MD
                Declare `:file` (or `[:file]` for multiple) to accept an upload in a
                reactive action. When the root holds a populated `<input type="file">`,
                the client sends the action as multipart `FormData` instead of JSON —
                same bracket-expanded field shape, so both bodies coerce identically.
                See the [uploads example](/docs/example-uploads) for the full
                walkthrough.
              MD
            end
          end
        end

        def custom_types
          DocsUI::Section('Custom param types (Phlex::Reactive.param_type)') do
            md <<~'MD'
              Register your own type in an initializer. The block receives the raw
              client value and returns the coerced value, or
              `Phlex::Reactive::ParamSchema::DROP` to reject it (the keyword default
              then applies — the same drop-don't-fabricate contract as `:date` or
              `:strict_integer`).

              ```ruby
              # config/initializers/phlex_reactive.rb
              Phlex::Reactive.param_type(:money) do |value|
                if /\A\d+(\.\d{1,2})?\z/.match?(value.to_s)
                  BigDecimal(value)
                else
                  Phlex::Reactive::ParamSchema::DROP
                end
              end

              # then, in any component:
              action :charge, params: { amount: :money }
              def charge(amount:) = @invoice.charge!(amount)   # a BigDecimal, or unset
              ```

              A schema referencing a registered type is validated at declaration like
              any built-in.
            MD

            DocsUI::Callout(:warning, title: 'Register during boot only') do
              md <<~MD
                The type registry is **frozen after initialization**. A runtime
                `param_type` call raises — register every custom type from an
                initializer, never lazily from a component.
              MD
            end
          end
        end

        def transaction_opt_out
          DocsUI::Section('Running without the endpoint transaction — transaction: false') do
            md <<~MD
              The endpoint runs every action inside a database transaction, so a
              broadcast or enqueue deferred to commit never fires for a rolled-back
              change. An action that waits on something slow that is not the
              database, such as a call to a remote HTTP API, would hold that
              transaction (and its connection) open for the whole wait. Declare
              that one action `transaction: false`:

              ```ruby
              action :refresh, transaction: false
              action :rename, params: { title: :string }               # unchanged: in a transaction
              action :sync, params: { force: :boolean }, transaction: false

              def refresh
                authorize! @widget, :update?        # before any side effect
                data = RemoteService.fetch(@widget) # no transaction open while it waits
                @widget.update!(synced_at: Time.current, data:)
              end
              ```

              `transaction:` defaults to `true`, takes only `true` or `false`
              (anything else raises `ArgumentError` at class load), and a subclass
              inherits it with the action. Every other action, on the same component
              and on the same page, keeps the transaction.

              What changes for that action:

              - **No endpoint transaction.** Only the endpoint's own wrapper is
                skipped (and an overridden `transaction_wrapper` is not called for
                it). A transaction opened further out, by a transactional test or an
                `around_action` wrapper, is not affected. The action may open its own,
                shorter transactions around its writes.
              - **The endpoint rolls nothing back.** `verify_authorized` still raises
                `AuthorizationNotVerified` after an action that never authorized, and
                the request still fails with no reply, but the writes it already made
                stay (unless a transaction opened outside the endpoint rolls them back). An error the action raises likewise rolls back only what its own
                transactions cover. **Authorize before any side effect.**
              - **Commit-deferred work fires at the action's own commit**, or at once
                when it has none open. "Never fires for a rolled-back change" is then
                the action's job: wrap the write and its broadcast or enqueue in one
                `ActiveRecord::Base.transaction`.

              `Phlex::Reactive.around_action` wrappers, `reply.defer` and
              `reply.pending` behave as for any action, and `run_reactive` in the test
              helpers skips the transaction for the same actions the endpoint does.
              The text inventory (`phlex_reactive:actions`) marks them
              `(no endpoint transaction)`, and `FORMAT=json` and the MCP tools report
              `transaction: false` for them.
            MD
          end
        end

        def keyboard
          DocsUI::Section('Keyboard triggers (event:)') do
            md <<~MD
              `event:` is interpolated straight into the Stimulus action descriptor,
              so any Stimulus event string works — including its native **keyboard
              filters**. Pass `event: "keydown.enter"` to fire only on Enter,
              `event: "keydown.esc"` for Escape — the classic "Enter adds the row",
              "Escape cancels the edit" interactions, with no `event.key` check of
              your own.

              ```ruby
              # Enter in the composer adds the todo (same action as the Add button).
              input(**mix(on(:add, event: "keydown.enter"), name: "title", placeholder: "New todo…"))

              # Inline editor: Enter saves; a separate control cancels on Escape.
              input(**mix(on(:save, event: "keydown.enter"), name: "title", value: @todo.title))
              button(**on(:cancel, event: "keydown.esc")) { "Cancel" }
              ```

              The filter tokens are Stimulus's own (`enter`, `esc`, `space`, `up`,
              `down`, a bare letter, …), plus `delete` and `backspace` (#491), which
              Stimulus's default key map lacks: the helper renders the bare event and
              the client matches the filter, so `on(:pop, event: "keydown.backspace")`
              or `on_client("keydown.backspace", ops, prevent: false)` on an input
              runs on Backspace only, and every other key reaches the field. Such a
              binding cannot take `once:`. A keyboard trigger isn't a click, so it gets
              **no** forced `type="button"`. Folding the key into `event:` keeps `key`
              free as an ordinary action-param name.

              A list row drawn as one link should answer **Space** as well as
              Enter. Space does not follow a link natively, so bind it to the
              `js.click` client op (#471): `HTMLElement#click()` on the link, the
              browser's own activation, so Turbo Drive makes the visit with the
              link's own `data-turbo-*` attributes. The binding prevents the
              keydown's default, so the page does not scroll. A held Space repeats
              its `keydown`, and each repeat clicks again.

              ```ruby
              a(**mix(on_client("keydown.space", js.click), href: item_path(item))) { item.name }
              ```
            MD

            DocsUI::Callout(:note, title: 'One action per element') do
              md <<~MD
                Each trigger element carries a **single** reactive action, so you
                can't put `on(:save, event: "keydown.enter")` and
                `on(:cancel, event: "keydown.esc")` on the same input — the second
                overwrites the first. Bind each key trigger to its own element.
              MD
            end
          end
        end

        def timing
          DocsUI::Section('Timing — debounce: and throttle:') do
            md <<~MD
              Two mutually-exclusive rate limiters shape how rapid events reach the
              server. Passing both raises `ArgumentError`.

              - **`debounce: 300` (trailing-edge)** coalesces rapid events into one
                round trip fired after the quiet period — live-as-you-type without a
                POST per keystroke. A blur flushes a pending dispatch so the last
                edit is never dropped.
              - **`throttle: 250` (leading-edge)** fires the first event immediately,
                then drops further events until the window elapses — for a hot
                trigger like `scroll` or `mousemove`.

              ```ruby
              # Recompute a total live as the user types, without hammering the endpoint.
              input(**mix(on(:update, event: "input", debounce: 300), name: "quantity", value: @item.quantity))
              ```
            MD
          end
        end

        def await_settled
          DocsUI::Section('Wait for pending saves — await_settled:') do
            md <<~MD
              A "Continue" beside debounced autosave fields races the last save: the
              click can reach the server before the edit is stored, and a submit that
              skips the blur (Enter in the field, a button that takes no focus,
              `requestSubmit()`) leaves the save in its timer (issue #475). Mark the
              click, and it waits:

              ```ruby
              # A form or a link, in any Phlex view (include
              # Phlex::Reactive::AwaitSettled where the view is not a component):
              form(action: advance_list_path(list), method: "post", **reactive_await_settled) do
                button(type: "submit", name: "step", value: "next") { "Continue" }
              end
              a(href: next_step_path, **reactive_await_settled) { "Next" }

              # A reactive trigger on another root:
              button(**on(:advance, await_settled: true)) { "Continue" }
              ```

              - A marked submit or plain click made while a debounce is pending or a
                request is in flight is **held**: every pending debounce on the page
                is sent at once, and once the last reply is applied the submit is
                replayed with `requestSubmit(submitter)` (its `name`/`value` and
                Turbo's handling kept) or the link is clicked again.
              - When the save's reply re-rendered the form or link (a plain replace of
                a root around it), the replay follows it only to its one exact
                stand-in: same tag, still marked, same `action`/`method` or `href`,
                by its id or under its nearest ancestor with an id; the button by its
                `name`, `value`, `formaction` and `formmethod`. Not certain: no replay
                (so held forms repeated per row with one `action` each need an id).
              - No replay either after a failure in that wait (the failing root keeps
                its `data-reactive-error`; the next click is judged afresh), a page
                change (a Turbo visit or render), a newer held click, or a wait past
                twice the request timeout. With nothing pending, the click is untouched.
              - The held element carries `data-reactive-awaiting`, and a second click
                meanwhile is swallowed.
              - A modified or middle click, or a link with `download` or a `target` other than `_self`, is
                never held; Turbo never prefetches a marked link.
              - `await_settled:` is refused with `debounce:`/`throttle:`.

              The client exports the pieces — `reactiveDebounceCount()` (with
              `<html data-reactive-debouncing>`), `flushReactiveDebounces()` and
              `await reactiveSettled({ timeout })` — from the entry the app imports
              (`phlex/reactive/reactive_controller`, or `phlex/reactive/core`). A pending debounce is counted
              apart from the activity count: `reactive:idle` still means no request
              in flight.
            MD
          end
        end

        def modifiers
          DocsUI::Section('Page-level modifiers — window:, outside:, once:') do
            md <<~MD
              Three modifiers (issue #80) cover the page-level trigger patterns that
              otherwise need a hand-written Stimulus controller:

              - **`window: true`** binds the trigger to the window (Stimulus's native
                `@window`) for page-level events like `scroll`/`resize`. A
                window-bound trigger is **never `preventDefault`-ed** — a mounted
                dropdown must not kill link clicks elsewhere — and skips the forced
                `type="button"`. An element-bound trigger is prevented unless it says
                `prevent: false` ([below](#keep-the-native-default-prevent-false)).
              - **`outside: true`** fires the action only for events whose target is
                **outside** this component's root — the close-a-dropdown-on-outside-click
                pattern. An event inside the root is a complete client-side no-op.
                Implies `window: true`.
              - **`once: true`** fires at most once, then unbinds (Stimulus's
                `:once`).

              ```ruby
              # A dropdown that closes itself on any click outside — no Stimulus controller.
              div(**mix(reactive_root, on(:close_menu, outside: true))) do
                button(**on(:toggle_menu)) { "Menu" }
                ul { menu_items } if @open
              end

              # Throttled page-scroll tracking.
              div(**mix(reactive_root, on(:track, event: "scroll", window: true, throttle: 500)))
              ```
            MD
          end
        end

        def shortcuts
          DocsUI::Section('Page-level shortcuts — shortcut:') do
            md <<~MD
              Undo, redo, save and a command palette bind with one keyword on
              `on(...)` or `on_client(:keydown, …)` (issue #357):

              ```ruby
              div(**mix(reactive_root, on_client(:keydown, js.toggle("#palette"), shortcut: "mod+k"))) do
                span(**on(:undo, shortcut: "mod+z"))         # one reactive action per element
                span(**on(:redo, shortcut: "mod+shift+z"))
                textarea(name: "notes")
              end
              ```

              A shortcut is a window `keydown` binding with four rules a plain
              `event: "keydown.meta+z", window: true` does not have:

              - **`mod` is ⌘ on Apple platforms and Ctrl elsewhere.** The helper
                renders a meta twin and a ctrl twin; the client runs the one for its
                platform and the other does nothing, so Ctrl+Z on a Mac stays the
                browser's. A chord without `mod` (`"esc"`, `"alt+n"`) renders one
                descriptor.
              - **Typing is left alone.** With focus in an `input`, `textarea`,
                `select` or anything `contenteditable` (including
                `reactive_editable`), the shortcut does nothing and the browser's own
                handling (text undo) runs. Opt in with the Hash form:
                `shortcut: { keys: "esc", in_editable: true }`.
              - **A key something else handled is left to it.** When a handler
                inside the page already called `preventDefault` on the keydown —
                Escape cancelling a [drag](/docs/draggable-regions), an
                element-bound `on`/`on_client` binding on `keydown.esc`, your own
                listener — the shortcut does nothing (issue #429). Another
                shortcut's `preventDefault` does not count: two shortcuts on one
                chord both run. To run regardless, use the Hash form:
                `shortcut: { keys: "esc", handled: true }`. One exception: while a
                root with a shortcut on that chord has not connected yet,
                `phlex/reactive/early` prevents the key for it first, so a drag's
                Escape then still runs the shortcuts on it.
              - **The chord is prevented**, synchronously and before any `confirm:`
                dialog, so `mod+s` does not also open the save dialog — including a
                chord pressed before the controller connects, with
                `phlex/reactive/early`. Other window bindings are still never
                prevented.

              `shortcut:` decides the event and the window binding: with `event:`,
              `window:` or `outside:` it raises `ArgumentError`. The key must be in
              Stimulus's default key map (a letter, a digit, `enter`, `tab`, `esc`,
              `space`, the arrows, `home`, `end`, `page_up`, `page_down`) or be
              `delete` or `backspace`; an unknown key raises `ArgumentError`. On
              `on_client`, the event must be bare `keydown` (`:keydown` or `"keydown"`).

              `delete` and `backspace` are matched by the library, not Stimulus,
              whose default key map lacks them: such a shortcut binds a bare
              `keydown@window` (no key filter, no meta/ctrl twin) and the client
              matches the chord, so it works even on an app with a custom Stimulus
              schema. The rules above all hold — Delete typed in a search box stays
              the field's. `once:` raises on these two keys: a bare binding would
              be spent by the first key pressed of any kind.

              ```ruby
              span(**on(:remove_selected, shortcut: "delete"))   # remove the selected row
              span(**on_client(:keydown, js.hide("#preview"), shortcut: "mod+backspace"))
              ```

              **Key sequences** (#491): two or three space-separated strokes, each a
              chord by the rules above, run when pressed in order, each within
              `within:` ms of the one before (default 1000).

              ```ruby
              div(**mix(reactive_root, on_client(:keydown, js.click("#items"), shortcut: "g i"))) do
                a(id: "items", href: "/items") { "Items" }
                span(**on(:settings, shortcut: { keys: "g s", within: 1500 }))
              end
              ```

              Every stroke follows the rules above: a sequence does not start,
              continue or fire while typing in a field (unless `in_editable: true`),
              focus entering a field starts it over, and a stroke another handler
              prevented starts it over (unless
              `handled: true`). Only the completing stroke is prevented, so a
              single-key shortcut on `g` still fires and does not cancel `g i`,
              and the browser keeps a prefix chord it claims: start a sequence with
              a plain letter. A lone modifier and a held key's repeats do not
              count; another key starts over (`g g i` fires `g i`). One log of
              strokes serves the whole page; it starts over after a completed
              sequence (of `g i` and `g i x`, only `g i` can fire), on a Turbo
              render and on window blur. Strokes pressed before the root connects
              do not count and on their own do not wake a dormant root. A fourth stroke,
              `within:` on a single chord and `once:` raise.
            MD
          end
        end

        def keep_default
          DocsUI::Section('Keep the native default — prevent: false') do
            md <<~MD
              An element-bound trigger (`on` or `on_client`) calls `preventDefault()`
              before its ops or action run, so a bare button inside a `<form>` cannot
              submit it. (Once the controller is connected, a binding whose key
              filter, `detail:`, `except_submitter:` or spent `once:` skips the event leaves it alone;
              before that, `phlex/reactive/early` prevents every firing that matches a
              descriptor, except a `within:` or `except_submitter:` miss, which it neither
              prevents nor queues.) Some listeners only observe an event and need the browser to
              carry on: a drop zone built from a native `<input type="file">` stretched
              over an area gets the dropped file only when nothing cancelled the
              `drop`. `prevent: false` (#433) skips the `preventDefault` for that
              trigger, and its ops or action still run:

              ```ruby
              div(id: "zone", class: "relative", **reactive_mix(
                on_client(:dragenter, js.add_class("#zone", "is-over")),
                on_client(:dragleave, js.remove_class("#zone", "is-over")),
                on_client(:drop, js.remove_class("#zone", "is-over"), prevent: false) # keeps the drop
              )) do
                input(type: "file", name: "file", class: "absolute inset-0 opacity-0")
                plain "Drop a file here"
              end

              div(**on(:track, event: "drop", prevent: false))  # the same keyword on a server trigger
              ```

              - The default, `prevent: true`, renders no attribute: existing markup is
                byte-identical.
              - It belongs to its own binding: a sibling `on_client` on another event
                (the `dragenter` above) is still prevented, and so is the event when
                another binding on the same element and event does not opt out.
              - A `window:` or `outside:` trigger never prevents, so `prevent: false`
                changes nothing there; with `shortcut:` (a chord the page claims) it
                raises `ArgumentError`. Anything but `true`/`false` raises too.
              - A click trigger keeps its forced `type="button"`; a button that should
                submit its form natively says so with `mix(on(...), type!: "submit")`.
              - With `confirm:`, this trigger does not cancel the native default,
                whatever the dialog answers: the dialog gates only its ops or action.
              - `phlex/reactive/early` follows the same rule before the controller
                connects.
            MD
          end
        end

        def reserved
          DocsUI::Section('Reserved keyword names') do
            md <<~MD
              These keywords on `on(...)` are **reserved** — they configure the
              trigger and are no longer usable as free action-param names. Everything
              **not** on this list flows through as an action param (so
              `on(:switch, key: "pgbus")` still passes `key` as a param):

              | Keyword | Purpose |
              |---|---|
              | `event:` | the DOM event / Stimulus keyboard filter (`"click"`, `"keydown.enter"`, …) |
              | `debounce:` | trailing-edge coalescing (ms) |
              | `throttle:` | leading-edge rate limit (ms) |
              | `window:` | bind to the window |
              | `outside:` | fire only outside the root (implies `window:`) |
              | `once:` | fire at most once |
              | `prevent:` | `false` keeps an element-bound trigger's native default (#433) |
              | `await_settled:` | `true` waits for the page's pending debounced saves before enqueuing (#475) |
              | `shortcut:` | a page-level keyboard chord (`"mod+z"`): platform `mod`, skips typing and a key already handled, prevented |
              | `confirm:` | gate behind a confirmation dialog — a String (always), or a Hash (conditional, #179) |
              | `optimistic:` | reversible cosmetic hint applied before the round trip |
              | `busy:` | declarative pending state on the trigger |

              A misspelled action surfaces early: with `Phlex::Reactive.verbose_errors`
              on (the default in development and test), `on(:typo)` **raises at render
              time** listing the declared actions, instead of an opaque 403 on click.
              Production keeps the permissive emit so a stale page after a deploy that
              removed an action never 500s on render.

              Combobox keyboard navigation is no longer an `on(...)` keyword — it's
              the standalone `reactive_listnav` helper, composed via `mix`, e.g.
              `mix(on(:search, event: "input"), reactive_listnav)`.

              `reactive_listnav(focus: true)` (#271) is the **roving-focus** variant
              for a `role="menu"` container: Arrow Down/Up move real focus among the
              `[role=menuitem]` items (wrapping), Home/End jump to the first/last.
              Enter/Space stay the focused item's native activation, and Escape is
              yours to bind with `on_client("keydown.esc", …)` on the same element:

              ```ruby
              ul(role: "menu", **mix(reactive_listnav(focus: true),
                                     on_client("keydown.esc", js.hide("#menu").focus("#trigger"))))
              ```

              `reactive_listnav(highlight: :first)` (#492) keeps the **first visible
              option highlighted** whenever none is (at connect, after a filter pass,
              a `reactive_show` pass (#501), a morph or a stream), so "type, Enter" opens the top match. A changed
              query puts the highlight back on the first option. Home/End move it while
              the query is empty (`ctrl` always), `meta`/`ctrl`+Enter clicks the option
              with that modifier held, Escape is left to you, and the highlight is
              announced with `aria-selected` and `aria-activedescendant`:

              ```ruby
              input(name: "q", role: "combobox", **reactive_listnav(highlight: :first))
              ```

              In both modes an option under a `hidden` ancestor is skipped.

              A list that re-opens (a `<dialog>`) should start on its first option. Clearing
              the query is not enough when it was already empty: `set_value` then fires no
              `input`, so nothing re-syncs. `js.listnav_reset` (#501) starts over with the
              query as it is: the first navigable option takes the highlight and its ARIA,
              and the list scrolls back to the top. The example clears a query that may not
              be empty, then resets:

              ```ruby
              js.show_modal("#picker").set_value("[name=q]", "").listnav_reset("[name=q]")
              ```

              **Conditional confirm (#179).** `confirm:` also takes a Hash to warn
              *only when the field values look suspect* — soft-validation before submit,
              evaluated client-side over the same collected fields, no bespoke handler:

              ```ruby
              # Declarative — reuses reactive_show's conditions language (scalar = equals,
              # Range = threshold, Array = membership). Prompts only when it MATCHES.
              on(:save, confirm: { when: { total: 0 }, message: "Total is 0 — continue?" })
              on(:save, confirm: { when: { qty: 100.. }, message: "Large order — sure?" })

              # Named predicate — for multi-field logic. Register a pure function at boot
              # (the setComputeReducer twin); it runs over the collected fields.
              #   setConfirmPredicate("end_before_start", ({ starts_at, ends_at }) => ends_at < starts_at)
              on(:save, confirm: { predicate: "end_before_start", message: "End precedes start — continue?" })
              ```

              The Hash form works on `on_client(...)` too. It is **soft-validation UX, not
              authorization** — a user can bypass any client predicate and the action still
              hits the endpoint's real `authorize!` / default-deny. Never let a predicate
              stand in for a server-side check.
            MD
          end
        end

        def client_only
          DocsUI::Section('on_client — the same modifiers, zero round trips') do
            md <<~MD
              `on_client(:event, ops)` binds a DOM event to a chain of declared DOM
              operations the controller applies **locally** — no token, no params, no
              POST, ever. It's the zero-round-trip sibling of `on(...)`, for purely
              presentational state (tabs, a dropdown, an accordion).

              ```ruby
              div(**mix(reactive_root, on_client(:click, js.hide("#menu"), outside: true))) do
                button(**on_client(:click, js.show("#menu"))) { "Menu" }
                div(id: "menu", hidden: true) { menu_items }
              end
              ```

              `window:`, `once:`, and `outside:` compose **exactly** as they do on
              `on(...)`: the menu above closes on any outside click, and the
              window-bound trigger never `preventDefault`s (an element-bound one does,
              unless it says `prevent: false`). Reach for `on_client` when
              the interaction is presentational; reach for a signed `action` (a token and
              a POST) only when the server must **decide** or **persist** something.
              See the [client-only ops example](/docs/example-client-ops) for the live
              version.

              The vocabulary includes `submit` (#226): `on_client(:change,
              js.submit("form"))` on a select is the one-line autosubmit filter —
              `requestSubmit()` fires a real submit event, so a native/Turbo form
              navigates normally and an `on(:save, event: "submit")` interception
              turns it into a signed action instead. Actor-only like focus: refused
              in broadcasts.

              **Several bindings on one element (#271).** Each `on_client` call carries
              its own descriptor, flags and `confirm:`, so two calls compose through
              `reactive_mix` — the root below closes the menu on an outside click **and** on
              Escape, and the outside guard of the first never gates the second:

              ```ruby
              div(**reactive_mix(reactive_root,
                                 on_client(:click, js.hide("#menu", expanded: "#trigger"), outside: true),
                                 on_client("keydown.esc", js.hide("#menu", expanded: "#trigger").focus("#trigger"))))
              ```

              **Two click bindings on one button (#494).** `on(:action)` and
              `on_client(:click, …)` each force `type="button"`, and Phlex's `mix`
              joins two strings with a space, so two of them, or one plus an explicit
              `type: "button"`, render `type="button button"`: not a button type, so
              inside a `<form>` the button submits it. `reactive_mix` combines
              binding hashes the way `mix` does but keeps one `type`:

              ```ruby
              button(**reactive_mix(on(:bump), on_client(:click, js.toggle("#panel")))) { "Bump" }
              # type="button" data-action="click->reactive#dispatch click->reactive#runOps"
              ```

              Only the top-level `type` changes; `class`, `data-action` and the binding
              records still join, and a `type!:` override wins. Two different values (an
              `on_client(:click)` and a caller's `type: "checkbox"`) raise under
              `Phlex::Reactive.verbose_errors`; with it off the last value wins. One
              element takes one `on(...)`: two raise `ArgumentError`, since the element
              carries a single action param. Use `reactive_mix` wherever two binding
              hashes meet on one element, or a click binding meets another `type`.

              **Gate on the event (#346, #504).** `detail: { success: true }` runs the
              ops only when `event.detail.success` is strictly `true`, so a bulk form
              clears its selection after a successful submit and keeps it after a
              failed one. `except_submitter:` takes a CSS selector and skips a submit
              whose button matches it, so a second button with its own `formaction`
              (a preview of the same fields) keeps the selection too:

              ```ruby
              form(**on_client("turbo:submit-end", js.check_group("ids[]", false),
                               detail: { success: true }, except_submitter: "[formaction]"))
              ```

              The submitter is Turbo's `event.detail.formSubmission.submitter` or a
              native submit's `event.submitter`; a submit without one never matches.
              Either miss is a complete no-op: no `confirm:`, no `preventDefault`.

              And `paste_into` (#228): `on_client(:click,
              js.paste_into("[name=code]"))` reads the clipboard into a field on the
              user's gesture and feeds it through the normal `input` pipeline — the
              explicit paste affordance for a field whose real input is visually
              hidden (an OTP cell UI). Author the trigger `hidden` and the controller
              reveals it only where the clipboard API exists. Actor-only too.
            MD
          end
        end
      end
    end
  end
end
