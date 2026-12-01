# frozen_string_literal: true

require "system_helper"

# Issue #488: js.focus and js.focus_first act on the FIRST match of a selector
# that matches several elements, like js.click; focusing each match in turn
# left the last one holding focus. js.blur still acts on every match.
RSpec.describe "js.focus on the first match (issue #488)", type: :system do
  before do
    visit "/focus_first_match"
    page.find("#focus-first-match[data-controller='reactive']")
  end

  it "focuses the first of three matching items" do
    find("[data-testid='trigger']").send_keys(:down)

    expect(page).to have_css("#ffm-first:focus")
    expect(page).to have_no_css("#ffm-third:focus")
  end

  it "focuses the first focusable item of the first of two matching menus" do
    find("[data-testid='open']").send_keys(:down)

    expect(page).to have_css("#ffm-first:focus")
    expect(page).to have_no_css("#ffm-fourth:focus")
  end

  it "focus_first with an empty first match leaves focus where it was" do
    find("[data-testid='to-panel']").send_keys(:down)

    expect(page).to have_css("#ffm-to-panel:focus")
    expect(page).to have_no_css("#ffm-later:focus")
  end

  it "focus_first skips hidden inputs and focuses the form's submit button" do
    find("[data-testid='to-form']").send_keys(:down)

    expect(page).to have_css("#ffm-submit:focus")
  end

  it "still blurs an item focused inside the second matching menu" do
    page.execute_script("document.getElementById('ffm-fifth').focus()")
    expect(page).to have_css("#ffm-fifth:focus")

    find_by_id("ffm-fifth").send_keys(:escape)

    expect(page).to have_no_css("#ffm-fifth:focus")
    expect(page).to have_no_css("#ffm-more:focus-within")
  end
end
