# frozen_string_literal: true

require "system_helper"

# Issue #475: a click that must follow the page's pending debounced saves.
# The row's save is debounced (800 ms) and slow (0.5 s on the server); the
# step POST refuses while the server still has the draft title. Every
# assertion reads what the SERVER saw (the title it read when the click
# arrived), never a timing.
RSpec.describe "A click that waits for pending debounced saves (issue #475)", type: :system do
  before { DemosController::AWAIT_SETTLED_HITS.clear }

  def hits = DemosController::AWAIT_SETTLED_HITS.to_a

  def open_page(inside: false, same_root: false, morph: false)
    query = { inside:, same_root:, morph: }.select { |_, on| on }.transform_values { 1 }.to_query
    visit("/await_settled?#{query}")
    page.find("#await-row[data-reactive-connected]")
    page.find("#await-step[data-reactive-connected]")
  end

  def type_title(text) = find("[data-testid='title']").fill_in(with: text)

  it "without the hold, the click beats the save: the server refuses the draft (the race)" do
    open_page
    type_title("Hello")
    find("[data-testid='continue-unheld']").click

    expect(page).to have_css("[data-testid='refused']", text: "Every row needs a title")
  end

  it "a held form submits only after the save landed, with its submitter" do
    open_page
    type_title("Hello")
    find("[data-testid='continue']").click

    expect(page).to have_css("[data-testid='done']", text: "two: Hello")
  end

  it "keeps the submitter's formaction and formmethod on the replay" do
    open_page
    type_title("Hello")
    find("[data-testid='continue-formaction']").click

    expect(page).to have_css("[data-testid='done']", text: "formaction-get: Hello")
    expect(hits).to eq(["formaction-get"])
  end

  it "replays a held form inside the root the save's plain replace re-rendered" do
    open_page(same_root: true)
    type_title("Hello")
    find("[data-testid='row-continue']").click

    expect(page).to have_css("[data-testid='done']", text: "in-root: Hello")
  end

  it "replays the held form, not the decoy a morph reply put before it" do
    open_page(morph: true)
    type_title("Hello")
    find("[data-testid='row-continue']").click

    expect(page).to have_css("[data-testid='done']", text: "in-root: Hello")
    expect(hits).to eq(["in-root"])
  end

  it "sends an await_settled trigger on the root the save's plain replace re-rendered" do
    open_page(same_root: true)
    type_title("Hello")
    find("[data-testid='row-advance']").click

    expect(page).to have_css("[data-testid='row-seen']", text: "Hello")
  end

  it "holds a submit that skips the blur: a button that takes no focus" do
    open_page
    page.execute_script(<<~JS)
      document.querySelector("[data-testid='continue-unfocused']").addEventListener("mousedown", (e) => e.preventDefault())
    JS
    type_title("Hello")
    find("[data-testid='continue-unfocused']").click

    expect(page).to have_css("[data-testid='done']", text: "unfocused: Hello")
  end

  it "holds a programmatic requestSubmit()" do
    open_page
    type_title("Hello")
    page.execute_script("document.querySelector(\"[data-testid='held-form']\").requestSubmit()")

    expect(page).to have_css("[data-testid='done']", text: ": Hello")
  end

  it "holds Enter in the debounced field inside the form" do
    open_page(inside: true)
    type_title("Hello")
    find("[data-testid='title']").send_keys(:enter)

    expect(page).to have_css("[data-testid='done']", text: "two: Hello")
  end

  it "holds a marked link until the save landed" do
    open_page
    type_title("Hello")
    find("[data-testid='next']").click

    expect(page).to have_css("[data-testid='done']", text: "link: Hello")
  end

  it "on(..., await_settled: true) enqueues its action after the save landed" do
    open_page
    page.execute_script('window.__noReload = "alive"')
    type_title("Hello")
    find("[data-testid='advance']").click

    expect(page).to have_css("[data-testid='step-seen']", text: "Hello")
    expect(page.evaluate_script("window.__noReload")).to eq("alive")
  end

  it "a Turbo visit while the click is held drops it: nothing is replayed on the next page" do
    open_page
    todo_id = find("[data-testid='held-form'] input[name='todo_id']", visible: :all).value
    type_title("Hello")
    find("[data-testid='continue']").click
    # The same page again: its held form stands where the old one stood.
    page.execute_script("Turbo.visit('/await_settled')")

    expect(page).to have_no_css("[data-testid='held-form'] input[name='todo_id'][value='#{todo_id}']", visible: :all)
    expect(page).to have_css("#await-row[data-reactive-connected]")
    expect(page).to have_no_css("html[data-reactive-active]")
    # A second visit is the barrier: a wrongly replayed submit would have
    # reached the server before it.
    # (seen: given, so the barrier reads nothing the save writes.)
    visit "/await_settled/done?todo_id=#{todo_id}&via=barrier&seen=x"
    expect(page).to have_css("[data-testid='done']", text: "barrier: x")
    expect(hits).to eq([])
  end

  it "a failed save is not replayed over: the server never sees that submit, the row keeps its error marker" do
    open_page
    type_title("boom")
    find("[data-testid='continue']").click

    expect(page).to have_css("#await-row[data-reactive-error='http']")
    expect(page).to have_no_css("[data-reactive-awaiting]")
    expect(page).to have_no_css("html[data-reactive-active]")
    # A later, unheld submit is the barrier: a wrongly replayed "two" would
    # have reached the server before it.
    find("[data-testid='continue-unheld']").click
    expect(page).to have_css("[data-testid='refused']")
    expect(hits).to eq(["unheld"])
  end
end
