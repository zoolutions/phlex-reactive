# frozen_string_literal: true

require "system_helper"

# Issue #501: reactive_listnav(highlight: :first) catches up after a show pass,
# and js.listnav_reset re-opens a list on its first option, scrolled to the top.
RSpec.describe "Listnav re-sync and listnav_reset", type: :system do
  def highlighted(within) = find("#{within} [data-reactive-highlighted]")

  it "moves the highlight when a show pass hides and reveals its group" do
    visit "/listnav_reset"
    query = find("[data-testid='kind-query']")
    expect(page).to have_css("[data-kind-option][data-reactive-highlighted]", count: 1, text: "Only B")
    query.send_keys(:down, :down)
    expect(page).to have_css("[data-kind-option][data-reactive-highlighted]", count: 1, text: "Beta")

    find("[data-testid='only-b']").click
    expect(page).to have_no_css("[data-testid='beta']")
    expect(page).to have_css("[data-kind-option][data-reactive-highlighted]", count: 1, text: "Only B")
    expect(query["aria-activedescendant"]).to eq(highlighted("[data-testid='listnav-reset']")[:id])
    expect(page).to have_css("[data-kind-option][aria-selected='true']", count: 1)

    find("[data-testid='back']").click
    expect(page).to have_css("[data-testid='beta']")
    expect(page).to have_css("[data-kind-option][data-reactive-highlighted]", count: 1, text: "Only B")
  end

  it "re-opens the dialog on its first option, its list scrolled to the top" do
    visit "/listnav_reset"
    find("[data-testid='open']").click
    query = find("[data-testid='fruit-query']")
    expect(page).to have_css("[data-fruit][data-reactive-highlighted]", count: 1, text: "Apple")

    query.send_keys(:end)
    expect(page).to have_css("[data-fruit][data-reactive-highlighted]", count: 1, text: "Mango")
    expect(page.evaluate_script("document.getElementById('fruit-list').scrollTop")).to be > 0
    find("[data-testid='close']").click
    expect(page).to have_no_css("[data-testid='fruit-query']")

    find("[data-testid='open']").click

    expect(page).to have_css("[data-fruit][data-reactive-highlighted]", count: 1, text: "Apple")
    expect(page).to have_css("[data-fruit][aria-selected='true']", count: 1)
    expect(find("[data-testid='fruit-query']")["aria-activedescendant"]).to eq(find("[data-testid='fruit-apple']")[:id])
    expect(page.evaluate_script("document.getElementById('fruit-list').scrollTop")).to eq(0)
    expect(find("[data-testid='fruit-heading']")).to be_visible
  end

  # The scroll proof without a close in between (hiding the dialog may drop
  # the scroll offset on its own): listnav_reset itself takes the list back.
  it "scrolls the open list back to the top and highlights the first option" do
    visit "/listnav_reset"
    find("[data-testid='open']").click
    query = find("[data-testid='fruit-query']")
    query.send_keys(:end)
    expect(page).to have_css("[data-fruit][data-reactive-highlighted]", count: 1, text: "Mango")
    expect(page.evaluate_script("document.getElementById('fruit-list').scrollTop")).to be > 0

    find("[data-testid='start-over']").click

    expect(page).to have_css("[data-fruit][data-reactive-highlighted]", count: 1, text: "Apple")
    expect(page.evaluate_script("document.getElementById('fruit-list').scrollTop")).to eq(0)
  end
end
