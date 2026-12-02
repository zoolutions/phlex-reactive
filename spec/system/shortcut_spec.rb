# frozen_string_literal: true

require "system_helper"

# Issue #357: shortcut: on on() / on_client(). The three reproduction steps of
# the issue, in a real browser: the chord inside the textarea is the
# browser's (no request, not prevented), the chord on the page dispatches once
# and is prevented, and only this platform's `mod` twin fires.
RSpec.describe "Page-level keyboard shortcuts (issue #357)", type: :system do
  before do
    visit "/shortcuts"
    find("[data-reactive-connected]")
    # Runs after Stimulus's window listener (added at connect): it sees
    # whether the reactive binding prevented the chord. The modifier keys'
    # own keydowns are left out.
    page.execute_script(<<~JS)
      window.__prevented = []
      window.addEventListener("keydown", (e) => {
        if (!["Meta", "Control", "Shift", "Alt"].includes(e.key)) window.__prevented.push(e.defaultPrevented)
      })
    JS
    reset_reactive_requests!
  end

  # The client resolves `mod` from the platform the browser reports.
  let(:apple) { page.evaluate_script("/[Mm]ac|iP/.test(navigator.userAgentData?.platform ?? navigator.platform)") }
  let(:mod) { apple ? :meta : :control }
  let(:other_mod) { apple ? :control : :meta }

  def prevented = page.evaluate_script("window.__prevented")

  it "dispatches undo once from the page and prevents the chord" do
    find("[data-testid='list']").click
    find("body").send_keys([mod, "z"])

    expect(page).to have_css("[data-testid='undos']", text: "1")
    expect(page).to have_reactive_requests(1, kind: :action)
    expect(prevented).to eq([true])
  end

  it "keeps the chord inside the textarea for the browser: no request, not prevented" do
    notes = find("[data-testid='notes']")
    notes.click
    notes.send_keys("hello")
    notes.send_keys([mod, "z"])

    expect { expect(page).to have_reactive_requests(1, wait: 0.5) }
      .to raise_error(RSpec::Expectations::ExpectationNotMetError)
    expect(page).to have_css("[data-testid='undos']", exact_text: "0")
    expect(prevented.last).to be(false)
  end

  it "ignores the other platform's twin" do
    find("[data-testid='list']").click
    find("body").send_keys([other_mod, "z"])

    expect { expect(page).to have_reactive_requests(1, wait: 0.5) }
      .to raise_error(RSpec::Expectations::ExpectationNotMetError)
    expect(page).to have_css("[data-testid='undos']", exact_text: "0")
    expect(prevented).to eq([false])
  end

  it "tells undo from redo by the shift modifier" do
    find("body").send_keys([mod, :shift, "z"])

    expect(page).to have_css("[data-testid='redos']", text: "1")
    expect(page).to have_css("[data-testid='undos']", exact_text: "0")
  end

  it "runs an on_client shortcut's ops without a request" do
    find("body").send_keys([mod, "k"])

    expect(page).to have_css("[data-testid='palette']", visible: :visible)
    expect(reactive_request_count).to eq(action: 0, defer: 0)
    expect(prevented).to eq([true])
  end

  # Issue #366: delete and backspace are not in Stimulus's default key map. The
  # helper binds a bare window keydown and the client matches the chord, so
  # Stimulus never sees an "unknown key filter" (it would throw at keypress).
  describe "keys Stimulus does not know (issue #366)" do
    before do
      page.execute_script(<<~JS)
        window.__errors = []
        const error = console.error
        console.error = (...args) => { window.__errors.push(args.map(String).join(" ")); error(...args) }
        window.addEventListener("error", (e) => window.__errors.push(String(e.message)))
      JS
    end

    # Stimulus reports an unknown key filter by throwing from its listener.
    def expect_no_page_errors = expect(page.evaluate_script("window.__errors")).to be_empty

    def select_beta
      find("[data-testid='row-beta']").click
      expect(page).to have_css("li[aria-current='true']", text: "beta")
      reset_reactive_requests!
      # The select re-rendered the root, so its window listeners were re-added
      # after the recorder: record again from a listener added after them.
      page.execute_script(<<~JS)
        window.__preventedAfterSelect = []
        window.addEventListener("keydown", (e) => window.__preventedAfterSelect.push(e.defaultPrevented))
      JS
    end

    def prevented_after_select = page.evaluate_script("window.__preventedAfterSelect")

    it "removes the selected row on Delete, prevented, with one request" do
      select_beta
      find("body").send_keys(:delete)

      expect(page).to have_no_css("[data-testid='row-beta']")
      expect(page).to have_css("[data-testid='row-alpha']")
      expect(page).to have_reactive_requests(1, kind: :action)
      expect(prevented_after_select).to eq([true])
      expect_no_page_errors
    end

    it "leaves Delete typed in the search box to the field" do
      select_beta
      search = find("[data-testid='search']")
      search.fill_in(with: "abc")
      search.send_keys(:home, :delete)

      expect(search.value).to eq("bc")
      expect { expect(page).to have_reactive_requests(1, wait: 0.5) }
        .to raise_error(RSpec::Expectations::ExpectationNotMetError)
      expect(page).to have_css("[data-testid='row-beta']")
      expect_no_page_errors
    end

    it "ignores other keys on the page (not prevented, no request)" do
      select_beta
      find("body").send_keys("x", :backspace)

      expect { expect(page).to have_reactive_requests(1, wait: 0.5) }
        .to raise_error(RSpec::Expectations::ExpectationNotMetError)
      expect(page).to have_css("[data-testid='row-beta']")
      expect(page).to have_css("[data-testid='preview']", visible: :visible)
      expect(prevented_after_select).to eq([false, false])
      expect_no_page_errors
    end

    it "hides the preview on this platform's mod+Backspace only" do
      find("body").send_keys([other_mod, :backspace])
      expect(page).to have_css("[data-testid='preview']", visible: :visible)

      find("body").send_keys([mod, :backspace])
      expect(page).to have_css("[data-testid='preview']", visible: :hidden)
      expect(reactive_request_count).to eq(action: 0, defer: 0)
      expect(prevented).to eq([false, true])
      expect_no_page_errors
    end
  end
end

# Issue #491: a key sequence (g n) on a page-level shortcut, followed through a
# Turbo Drive visit to a page that binds the same sequence again; and
# delete/backspace key filters on element-bound bindings, which Stimulus's
# default key map would reject at keypress.
RSpec.describe "Key sequences and element-bound delete/backspace (issue #491)", type: :system do
  before do
    visit "/shortcut_sequences/1"
    find("[data-reactive-connected]")
    page.execute_script(<<~JS)
      window.__marker = "same-window"
      window.__nextClicks = 0
      window.__errors = []
      document.addEventListener("click", (e) => { if (e.target.closest("#next")) window.__nextClicks++ })
      window.addEventListener("error", (e) => window.__errors.push(String(e.message)))
    JS
    reset_reactive_requests!
  end

  def next_clicks = page.evaluate_script("window.__nextClicks")
  def expect_no_page_errors = expect(page.evaluate_script("window.__errors")).to be_empty

  it "follows the link on g then n through Turbo, and again on the next page, once each" do
    find("body").send_keys("g", "n")
    expect(page).to have_css("[data-testid='page']", text: "Page 2")
    expect(page.evaluate_script("window.__marker")).to eq("same-window")
    find("[data-reactive-connected]")

    find("body").send_keys("g", "n")
    expect(page).to have_css("[data-testid='page']", text: "Page 3")
    expect(page.evaluate_script("window.__marker")).to eq("same-window")
    expect(next_clicks).to eq(2)
    expect_no_page_errors
  end

  it "does not follow the link on n alone, nor on g, x, n" do
    find("body").send_keys("n")
    find("body").send_keys("g", "x", "n")

    expect(page).to have_no_css("[data-testid='page']", text: "Page 2", wait: 0.5)
    expect(next_clicks).to eq(0)
  end

  it "does not run the sequence while typing in a field" do
    chips = find("[data-testid='chips']")
    chips.click
    chips.send_keys("g", "n")

    expect(page).to have_no_css("[data-testid='page']", text: "Page 2", wait: 0.5)
    expect(chips.value).to eq("abcgn")
  end

  it "runs keydown.backspace and keydown.delete on the input for their own key only" do
    chips = find("[data-testid='chips']")
    chips.click
    chips.send_keys(:end, "z")
    expect(chips.value).to eq("abcz")
    expect(page).to have_css("[data-testid='chip-a']", visible: :visible)

    # prevent: false — the character is still removed.
    chips.send_keys(:backspace)
    expect(page).to have_css("[data-testid='chip-a']", visible: :hidden)
    expect(chips.value).to eq("abc")
    expect(page).to have_css("[data-testid='chip-b']", visible: :visible)

    # Delete is prevented (the default prevent: true): the character stays.
    chips.send_keys(:home, :delete)
    expect(page).to have_css("[data-testid='chip-b']", visible: :hidden)
    expect(chips.value).to eq("abc")
    expect(reactive_request_count).to eq(action: 0, defer: 0)
    expect_no_page_errors
  end

  it "dispatches on(event: keydown.backspace) on Backspace only, preventing it" do
    # A document listener runs after the input's own: it sees what the binding prevented.
    page.execute_script(<<~JS)
      window.__stackPrevented = []
      document.addEventListener("keydown", (e) => { if (e.target.matches("[data-testid=stack]")) window.__stackPrevented.push(e.defaultPrevented) })
    JS
    stack = find("[data-testid='stack']")
    stack.click
    stack.send_keys("x", "y")
    expect(stack.value).to eq("xy")
    expect { expect(page).to have_reactive_requests(1, wait: 0.5) }
      .to raise_error(RSpec::Expectations::ExpectationNotMetError)

    stack.send_keys(:backspace)
    expect(page).to have_css("[data-testid='pops']", text: "1")
    expect(page).to have_reactive_requests(1, kind: :action)
    expect(page.evaluate_script("window.__stackPrevented")).to eq([false, false, true])
    expect_no_page_errors
  end
end
