# frozen_string_literal: true

require "system_helper"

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

  it "counts a key another handler stopped: g, x (stopped), n does not follow the link" do
    # A document capture listener stops x before the bare window binding hears it.
    page.execute_script(<<~JS)
      document.addEventListener("keydown", (e) => { if (e.key === "x") e.stopPropagation() }, true)
    JS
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
    # The Enter binding beside the bare backspace/delete one runs on Enter only.
    expect(page).to have_css("[data-testid='chip-c']", visible: :visible)
    chips.send_keys(:enter)
    expect(page).to have_css("[data-testid='chip-c']", visible: :hidden)
    expect(page).to have_css("[data-testid='chip-a']", visible: :visible)
    expect(page).to have_css("[data-testid='chip-b']", visible: :visible)
    expect(chips.value).to eq("abcz")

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
