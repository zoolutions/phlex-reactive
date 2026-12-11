# frozen_string_literal: true

require "system_helper"

# Issue #346: on_client("turbo:submit-end", js.check_group("ids[]", false),
# detail: { success: true }) clears the selection after a successful submit
# whose reply only swaps a flash, and keeps it after a failed (422) one so the
# user can retry.
RSpec.describe "Clear a selection on a successful submit only (issue #346)", type: :system do
  def box(testid) = find("[data-testid='#{testid}']")

  before { visit "/bulk_outcome" }

  it "clears the group after a 200 flash-only reply and keeps it after a 422" do
    box("row-1").click
    box("row-2").click
    expect(page).to have_css("[data-testid='count']", text: "2")

    box("fail").click
    expect(page).to have_css("#flash", text: "Could not publish 1,2")
    expect(page).to have_css("[data-testid='count']", text: "2")
    expect(box("row-1")).to be_checked
    expect(box("row-2")).to be_checked

    box("publish").click
    expect(page).to have_css("#flash", text: "Published 1,2")
    expect(page).to have_css("[data-testid='count']", text: "0")
    expect(box("row-1")).not_to be_checked
    expect(box("row-2")).not_to be_checked
    expect(box("all")).not_to be_checked

    # The binding survives the clearing re-sync: a later failed submit keeps
    # the new selection.
    box("row-1").click
    box("fail").click
    expect(page).to have_css("#flash", text: "Could not publish 1")
    expect(page).to have_css("[data-testid='count']", text: "1")
    expect(box("row-1")).to be_checked
  end

  # Issue #504: a Preview button with its own formaction posts the same fields
  # elsewhere and answers 200 — a successful turbo:submit-end that is not the
  # form's own. except_submitter: "[formaction]" keeps the selection for it.
  it "keeps the group after a successful submit by an except_submitter button, and clears it after Publish" do
    # A document listener runs after the form's own binding: its count is the
    # barrier that the binding has already seen each turbo:submit-end.
    page.execute_script(<<~JS)
      document.addEventListener("turbo:submit-end", () => {
        document.body.dataset.submitEnds = Number(document.body.dataset.submitEnds || 0) + 1
      })
    JS
    box("row-1").click
    box("row-3").click
    expect(page).to have_css("[data-testid='count']", text: "2")

    box("preview").click
    expect(page).to have_css("body[data-submit-ends='1']")
    expect(page).to have_css("#flash", text: "Previewed 1,3")
    expect(page).to have_css("[data-testid='count']", text: "2")
    expect(box("row-1")).to be_checked
    expect(box("row-3")).to be_checked

    box("publish").click
    expect(page).to have_css("body[data-submit-ends='2']")
    expect(page).to have_css("#flash", text: "Published 1,3")
    expect(page).to have_css("[data-testid='count']", text: "0")
    expect(box("row-1")).not_to be_checked
  end
end
