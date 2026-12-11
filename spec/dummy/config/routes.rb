# frozen_string_literal: true

Rails.application.routes.draw do
  mount Turbo::Engine => "/turbo" if defined?(Turbo::Engine)

  # Issue #187: under TRANSPORT=pgbus the dummy mounts pgbus so its SSE stream
  # endpoint (/pgbus/streams) is live and turbo_stream_from routes over it.
  mount Pgbus::Engine => "/pgbus" if ENV["TRANSPORT"] == "pgbus" && defined?(Pgbus::Engine)

  # Rails' health check: what the report-only kino-smoke job (issue #364) GETs first.
  get "up" => "rails/health#show", as: :rails_health_check

  # Example pages exercised by system specs.
  get "counter" => "demos#counter"
  get "early_triggers" => "demos#early_triggers" # issue #273: lazily loaded controller
  get "dormant" => "demos#dormant" # issue #274: a dormant root, controller loaded on first use
  get "hinted" => "demos#hinted" # issue #275: a hinted trigger under the lazy layout, dormant on request
  get "hotkey_pair" => "demos#hotkey_pair" # issue #303: two roots sharing a window-bound hotkey
  get "shortcuts" => "demos#shortcuts" # issue #357: shortcut: on on()/on_client()
  get "shortcut_sequences/:page" => "demos#shortcut_sequences" # issue #491: key sequences through Turbo
  get "dormant_lazy" => "demos#dormant_lazy"
  get "dormant_cached" => "demos#dormant_cached" # issues #274 + #276 + #277
  get "dormant_stream" => "demos#dormant_stream"
  get "effects" => "demos#effects"
  get "debug" => "demos#debug"
  get "failure_surface" => "demos#failure_surface"
  get "network_status" => "demos#network_status"
  get "latency" => "demos#latency"
  get "chat" => "demos#chat"
  get "todos" => "demos#todos"
  get "combobox" => "demos#combobox"
  get "filter_combobox" => "demos#filter_combobox"
  get "city_filter" => "demos#city_filter"
  get "tags_field" => "demos#tags_field"
  # Issue #224: the form-builder shape — verbatim name: + id-targeted input:.
  get "form_tags_field" => "demos#form_tags_field"
  get "new_order" => "demos#new_order"
  get "order/:id" => "demos#order"
  # Issue #208: the draft nested-attribute rows form + its reconcile endpoint.
  get "draft_order" => "demos#draft_order"
  post "orders" => "demos#create_order"
  # Issue #208 (JSON mode): the same form, list `as: :json`, reconciled through
  # a hand-rolled JSON.parse controller path (no accepts_nested_attributes_for).
  get "draft_order_json" => "demos#draft_order_json"
  post "orders_json" => "demos#create_order_json"
  # Issue #208 Scenario A: fill-then-add (add controls OUTSIDE the row) — both
  # wire modes, reconciled through the SAME /orders and /orders_json endpoints.
  get "draft_order_fill" => "demos#draft_order_fill"
  get "draft_order_fill_json" => "demos#draft_order_fill_json"
  get "draft_order_fill_reset" => "demos#draft_order_fill_reset" # issue #466: clear: :reset
  # Issue #218: a JSON-mode draft list whose per-row remove confirms first —
  # reconciled through the SAME /orders_json endpoint.
  get "draft_order_confirm_remove" => "demos#draft_order_confirm_remove"
  # Issue #222: the per-row remove confirm carries a %{field} PLACEHOLDER; a
  # client-added row interpolates it from its own live field value on remove.
  get "draft_order_confirm_interpolate" => "demos#draft_order_confirm_interpolate"
  get "post_preview/:id" => "demos#post_preview"
  get "compute_seed" => "demos#compute_seed"
  get "compute_checked" => "demos#compute_checked"
  # Issue #226: the $ops flagship — normalize on input, auto-commit when complete.
  get "verification" => "demos#verification"
  # Issue #226: the multi-box variant — paste redistribution + focus advance.
  get "split_code" => "demos#split_code"
  # Issue #226: the declarative twin — reactive_on_complete, zero JavaScript.
  get "code_complete" => "demos#code_complete"
  get "notifications" => "demos#notifications"
  get "reactive_rows" => "demos#reactive_rows"
  get "rich_editor/:id" => "demos#rich_editor"
  get "form_submit/:id" => "demos#form_submit"
  get "dirty_form/:id" => "demos#dirty_form"
  get "editable_title/:id" => "demos#editable_title" # issue #351: reactive_editable
  get "late_editable" => "demos#late_editable" # issue #351: a stream appends the first editable
  get "late_show" => "demos#late_show" # issue #356: a stream appends the first show target
  get "logo_preview" => "demos#logo_preview" # issue #373: js.copy_media / reactive_media
  get "rib_preview" => "demos#rib_preview" # issue #380: reactive_media pending until take / match
  get "modal_dialog" => "demos#modal_dialog" # issue #365: show_modal / close_dialog / data-reactive-modal
  get "photo_preview" => "demos#photo_preview" # issue #375: js.preview_file
  get "image_fallback" => "demos#image_fallback" # issue #383: reactive_image_fallback
  get "image_fallback_frame" => "demos#image_fallback_frame" # issue #452: a fallback img in a Turbo frame
  get "countdown" => "demos#countdown" # issue #400: reactive_countdown
  get "css_vars" => "demos#css_vars" # issue #417: reactive_css_vars
  get "validated_photo_preview" => "demos#validated_photo_preview" # issue #382: preview_file valid:
  get "framed_photo_preview" => "demos#framed_photo_preview" # issue #391: preview_file wrap:/max_bytes:/accept:
  get "multi_photo_preview" => "demos#multi_photo_preview" # issue #439: preview_file per_file: on a multiple input
  get "notes_fill" => "demos#notes_fill" # issue #374: js.set_value
  get "link_picker" => "demos#link_picker" # issue #492: reactive_listnav(highlight: :first) over links
  get "link_picker/visit/:item" => "demos#link_picker_visit"
  get "listnav_reset" => "demos#listnav_reset" # issue #501: show-pass re-sync and js.listnav_reset
  get "item_picker" => "demos#item_picker" # issue #442: one delegated binding for a list (:trigger, from:, within:)
  get "kept_selection" => "demos#kept_selection" # issue #369: keep: on client ops survives a morph
  get "field_checks" => "demos#field_checks" # issues #394-#396: same:, digits:/after:, show transitions
  get "nested_editor" => "demos#nested_editor"
  get "shared_field" => "demos#shared_field" # issue #434: reactive_shared_field
  get "shared_bindings" => "demos#shared_bindings" # issue #440: a shared field drives the host's bindings
  get "tag_picker" => "demos#tag_picker"
  get "nested_params" => "demos#nested_params"
  get "debounce" => "demos#debounce"
  get "dropdown" => "demos#dropdown"
  get "client_tabs" => "demos#client_tabs"
  get "disclosure_menu" => "demos#disclosure_menu"
  # Issue #226: the general autosubmit story — on_client(:change, js.submit).
  get "autosubmit_filter" => "demos#autosubmit_filter"
  get "conditional_fieldset" => "demos#conditional_fieldset"
  # Issue #239: reactive_persist — client-only localStorage drafts; the POST
  # redirects so a successful turbo:submit-end clears the draft.
  get "persist_form" => "demos#persist_form"
  # Issue #275: a persist root that also posts an action, and the persist
  # feature module served after a delay (the "restore has not run yet" window).
  get "persist_action" => "demos#persist_action"
  get "slow_feature/:name.js" => "demos#slow_feature", constraints: { name: /[a-z]+/ }
  post "persist_form" => "demos#persist_form_submit"
  # Issue #319: bulk selection — select-all, a checked count, enable-by-condition,
  # and a confirmed submit through a hidden submitter.
  get "bulk_selection" => "demos#bulk_selection"
  post "bulk_selection" => "demos#bulk_selection_submit"
  # Issue #398: nested select-all groups under one wire name.
  get "nested_selection" => "demos#nested_selection"
  post "nested_selection" => "demos#nested_selection_submit"
  # Issue #343: a nested-root list driving an outside bulk bar (reactive_group_targets).
  get "group_targets" => "demos#group_targets"
  # Issue #346: a bulk form that clears its selection on a successful submit only.
  get "bulk_outcome" => "demos#bulk_outcome"
  # Issue #350: sortable lists — reorder, drag-in from a source, a failing list.
  get "sortable" => "demos#sortable"
  # Issue #416: draggable regions — a crop box with a focal point, a client-only box.
  get "drag" => "demos#drag"
  # Issue #428: a box and a point whose fields hold percentages (scale: 100).
  get "drag_scale" => "demos#drag_scale"
  # Issue #429: Escape shortcuts skip the key a drag already took.
  get "drag_shortcut" => "demos#drag_shortcut"
  # Issue #358: a presence roster (needs pgbus with per-connection presence).
  get "presence" => "demos#presence"
  # Issue #474: a component subscribed to its own broadcast stream (needs pgbus).
  get "subscribe/:todo_id" => "demos#subscribe"
  # Issue #478: the page renders, then a broadcast goes out before its source connects.
  get "subscribe/:todo_id/catch_up" => "demos#subscribe_catch_up"
  post "bulk_outcome" => "demos#bulk_outcome_submit"
  # Issue #504: a second submitter's endpoint for the same form (200, flash only).
  post "bulk_outcome/preview" => "demos#bulk_outcome_preview"
  # Issue #241: reactive_persist over rich editors (real Trix + Lexxy + a bare
  # contenteditable); ?late=1 defers the editor definitions past connect.
  get "persist_editors" => "demos#persist_editors"
  post "persist_editors" => "demos#persist_editors_submit"
  get "confirm" => "demos#confirm"
  get "client_op_confirm" => "demos#client_op_confirm"
  get "client_wait" => "demos#client_wait" # issue #393: on_client debounce:/throttle:
  get "blur_menu" => "demos#blur_menu" # issue #399: js.blur
  get "click_op" => "demos#click_op" # issue #471: js.click
  get "mixed_click" => "demos#mixed_click" # issue #494: reactive_mix keeps one type
  get "focus_first_match" => "demos#focus_first_match" # issue #488: focus on the first match
  get "drop_zone" => "demos#drop_zone" # issue #433: on_client prevent: false
  get "await_settled" => "demos#await_settled" # issue #475: a click that waits for pending saves
  post "await_settled/advance" => "demos#await_settled_advance"
  get "await_settled/advance_get" => "demos#await_settled_advance", defaults: { alt: "formaction-get" }
  get "await_settled/done" => "demos#await_settled_done"
  get "conditional_confirm" => "demos#conditional_confirm"
  get "schedule_confirm" => "demos#schedule_confirm"
  get "optimistic" => "demos#optimistic"
  get "loading_button" => "demos#loading_button"
  get "defer" => "demos#defer"
  get "lazy_stats" => "demos#lazy_stats"
  get "lazy_on" => "demos#lazy_on"
  get "lazy_on_early" => "demos#lazy_on_early"
  get "cached_menu" => "demos#cached_menu"   # issue #277: cacheable lazy fragment, viewer-keyed
  get "cached_panel" => "demos#cached_panel" # issue #277: on: + cache:, Vary: Cookie
  get "morph_grid/:id" => "demos#morph_grid"
  get "morph_normalize" => "demos#morph_normalize" # issue #338: focused value survives a normalising morph
  get "held_note/:id" => "demos#held_note" # issue #370: the action knows which focused fields a morph held
  get "js_focus/:id" => "demos#js_focus"
  get "reply_focus_ops" => "demos#reply_focus_ops" # issue #446: reply focus ops survive Turbo's focus restore
  get "partial_grid/:id" => "demos#partial_grid"
  get "checkbox_group" => "demos#checkbox_group"
  get "scoped_editor/:id" => "demos#scoped_editor" # issue #337: reactive_scope over the JSON wire
  get "document_upload/:id" => "demos#document_upload"
  # Nav probe: where a NON-intercepted form submit would land. Accept POST (and
  # GET) so a native submit produces an observable navigation, not a 404.
  match "nav_probe" => "demos#nav_probe", :via => %i[get post]
  # Issue #320: a request the server sits on for ?seconds= (bounded) — the
  # stand-in for a wedged server in the system-example timeout proof.
  get "stall" => "demos#stall"

  # The phlex-reactive engine appends POST /reactive/actions itself.
end
