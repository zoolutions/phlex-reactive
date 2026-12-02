# frozen_string_literal: true

module Phlex
  module Reactive
    # A page-level keyboard shortcut (issue #357), the value behind
    # `on(..., shortcut:)` and `on_client(:keydown, ..., shortcut:)`.
    #
    #   Shortcut.parse("mod+z")                          # String form
    #   Shortcut.parse({ keys: "esc", in_editable: true }) # Hash form
    #   Shortcut.parse({ keys: "esc", handled: true })     # runs on a handled key
    #   Shortcut.parse("g i")                            # a key sequence (issue #491)
    #   Shortcut.parse({ keys: "g i", within: 1500 })     # ms allowed between strokes
    #
    # `mod` is meta on Apple platforms and ctrl elsewhere. Stimulus has no
    # "either" modifier (its key filter compares all four modifier flags
    # exactly), so a `mod` chord renders TWO descriptors, a meta twin and a ctrl
    # twin, and the client runs only the twin for its platform. Stimulus keeps
    # the key filtering; the client adds the platform check, the editable-target
    # guard, the handled-key skip (issue #429: a keydown another handler already
    # prevented is not the shortcut's, unless `handled: true`) and
    # preventDefault. The exception is a key Stimulus's default map
    # lacks (delete, backspace — issue #366): it binds a bare window keydown,
    # no twins, and the client matches the whole chord.
    #
    # A key sequence (issue #491) is two or three space-separated strokes, each
    # a chord by the rules above ("g i", "mod+k m"). It binds a bare window
    # keydown too: the client keeps one page-wide log of the strokes pressed
    # and runs the binding when its strokes end that log, each within
    # `within:` ms (default 1000) of the one before.
    #
    # Validation is loud, at render: Stimulus reports an unknown key token by
    # throwing at keypress time, which is too late to notice.
    class Shortcut
      MODIFIERS = %w[mod meta ctrl alt shift].freeze
      # Stimulus's default keyMappings: the named keys plus a-z and 0-9.
      STIMULUS_KEYS = %w[enter tab esc space up down left right home end page_up page_down].freeze
      # Keys Stimulus's default map lacks (issue #366): a key filter naming one
      # makes Stimulus throw at keypress, so such a chord renders a bare
      # `keydown@window` and the client alone matches it.
      LIBRARY_KEYS = %w[delete backspace].freeze
      NAMED_KEYS = (STIMULUS_KEYS + LIBRARY_KEYS).freeze
      HASH_KEYS = %i[keys in_editable handled within].freeze
      MAX_STROKES = 3
      KEY_EVENTS = %w[keydown. keyup. keypress.].freeze
      # Stimulus's own key-filter modifiers (no `mod`: that is shortcut:'s).
      FILTER_MODIFIERS = %w[meta ctrl alt shift].freeze

      private_constant :MODIFIERS, :STIMULUS_KEYS, :LIBRARY_KEYS, :NAMED_KEYS, :HASH_KEYS, :MAX_STROKES,
        :KEY_EVENTS, :FILTER_MODIFIERS

      # Issue #491: a key event whose filter names a key Stimulus's default map
      # lacks ("keydown.backspace", "keyup.Shift+Delete", "keydown.delete+ctrl").
      # Stimulus throws at keypress on such a filter, so on()/on_client render
      # the bare event and the client matches the filter itself. Answers the
      # event with its filter canonical — lowercase, modifiers first, the key
      # last, as the client and phlex/reactive/early read it — or nil for any
      # other event. A filter naming a second key raises.
      def self.library_key_event(event)
        # "key" first: a click or input event leaves at one cheap check (on() is a hot path).
        return unless event.start_with?("key") && event.start_with?(*KEY_EVENTS)

        type, filter = event.to_s.split(".", 2)
        tokens = filter.downcase.split("+")
        return unless tokens.intersect?(LIBRARY_KEYS)

        if FILTER_MODIFIERS.any? { tokens.count(it) > 1 }
          raise ArgumentError, "#{event.to_s.inspect} repeats a modifier — a key filter names each modifier once"
        end

        key = tokens - FILTER_MODIFIERS
        unless key.size == 1
          raise ArgumentError,
            "#{event.to_s.inspect} names #{key.size} keys — a key filter is one key and its modifiers " \
            "(\"keydown.shift+backspace\")"
        end

        "#{type}.#{[*FILTER_MODIFIERS.select { tokens.include?(it) }, key.first].join("+")}"
      end

      attr_reader :keys

      def self.parse(spec)
        case spec
        when String then new(spec, in_editable: false, handled: false, within: nil)
        when Hash then from_hash(spec)
        else
          raise ArgumentError,
            "shortcut: takes a String (\"mod+z\", or a sequence \"g i\") or a Hash ({ keys: \"esc\", " \
            "in_editable: true, handled: true, within: 1000 }), got #{spec.inspect}"
        end
      end

      def self.from_hash(spec)
        keys = spec[:keys]
        in_editable = spec.fetch(:in_editable, false)
        handled = spec.fetch(:handled, false)
        unless (spec.keys - HASH_KEYS).empty? && keys.is_a?(String)
          raise ArgumentError,
            "shortcut: as a Hash takes keys: (a String, e.g. \"esc\") and optional " \
            "in_editable: and handled: (true/false) and within: (ms, a sequence only), got #{spec.inspect}"
        end
        { in_editable:, handled: }.each do |name, value|
          next if [true, false].include?(value)

          raise ArgumentError, "shortcut: #{name}: is true or false, got #{value.inspect}"
        end
        within = spec[:within]
        if spec.key?(:within) && !(within.is_a?(Integer) && within.positive?)
          raise ArgumentError, "shortcut: within: is a positive Integer (ms), got #{within.inspect}"
        end

        new(keys, in_editable:, handled:, within:)
      end
      private_class_method :from_hash

      def initialize(keys, in_editable:, handled:, within:)
        # Spaces around "+" belong to the chord ("mod + z"); the rest split strokes.
        strokes = keys.downcase.gsub(/\s*\+\s*/, "+").split
        @in_editable = in_editable
        @handled = handled
        @keys = strokes_of(keys, strokes).join(" ").freeze
        if within && !sequence?
          raise ArgumentError,
            "shortcut: #{keys.inspect} got within: — within: is the time between the strokes of a " \
            "sequence (\"g i\"); a single chord has no next key to wait for"
        end
        @within = within
        freeze
      end

      # A key sequence: two or three strokes (issue #491).
      def sequence? = @keys.include?(" ")

      # False for a sequence, and for a chord whose key Stimulus's default map
      # lacks (delete, backspace): it binds without a key filter and without
      # twins — the client's shortcut check matches the keys and picks the
      # platform's `mod`.
      def stimulus_filterable? = !sequence? && !LIBRARY_KEYS.include?(@keys.split("+").last)

      # The Stimulus key filters to bind: the meta and ctrl twins for a `mod`
      # chord, else the chord itself.
      def filters
        return [@keys] unless @keys.start_with?("mod+")

        %w[meta ctrl].map { @keys.sub("mod", it) }
      end

      # The wire form the client reads (data-reactive-shortcut-param, or the
      # on_client record's "shortcut"): the canonical String, or the Hash form
      # when the shortcut also fires inside editable targets and/or on a key
      # another handler already prevented (issue #429), and/or when a sequence
      # names its own time between strokes (issue #491).
      def param
        return @keys unless @in_editable || @handled || @within

        { "keys" => @keys, "inEditable" => (true if @in_editable), "handled" => (true if @handled),
          "within" => @within }.compact
      end

      private

      def strokes_of(source, strokes)
        if strokes.size > MAX_STROKES
          raise ArgumentError,
            "shortcut: #{source.inspect} has #{strokes.size} strokes — a sequence is at most three " \
            "(\"g i\", \"mod+k m\")"
        end
        # An empty spec keeps today's message: "must name exactly one key".
        (strokes.empty? ? [""] : strokes).map { canonical(source, it.split("+"), strokes.size > 1) }
      end

      def canonical(source, tokens, sequence)
        mods = tokens.select { MODIFIERS.include?(it) }
        key = tokens - MODIFIERS
        validate!(source, mods, key, sequence)
        [*MODIFIERS.select { mods.include?(it) }, key.first].join("+")
      end

      def validate!(source, mods, key, sequence)
        unless key.size == 1
          raise ArgumentError,
            "shortcut: #{source.inspect} must name exactly one key#{" in each stroke" if sequence} " \
            "(e.g. \"mod+z\")"
        end
        raise ArgumentError, "shortcut: #{source.inspect} repeats a modifier" unless mods.uniq.size == mods.size
        if mods.include?("mod") && mods.intersect?(%w[meta ctrl])
          raise ArgumentError,
            "shortcut: #{source.inspect} combines mod with meta/ctrl — mod already is meta on Apple " \
            "platforms and ctrl elsewhere"
        end
        return if known_key?(key.first)

        raise ArgumentError,
          "shortcut: #{source.inspect} has an unknown key #{key.first.inspect} — use a letter, a digit, " \
          "or one of #{NAMED_KEYS.join(", ")} (Stimulus's default key map, plus delete and backspace, " \
          "which the library matches itself; custom keyMappings are not known on the server, bind " \
          "those with event: and window: instead)"
      end

      def known_key?(key) = NAMED_KEYS.include?(key) || key.match?(/\A[a-z0-9]\z/)
    end
  end
end
