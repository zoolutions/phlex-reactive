# frozen_string_literal: true

require "system_helper"

# Issue #494: on(:bump) and on_client(:click, ops) on one button inside a native
# form, both with prevent: false, so nothing but the button's type keeps the
# form from submitting. reactive_mix renders one type="button"; Phlex's mix
# renders type="button button", which the browser treats as a submit button.
RSpec.describe "reactive_mix on one click button (issue #494)", type: :system do
  def visit_mixed(path)
    visit path
    page.find("#mixed-click[data-reactive-connected]")
    page.execute_script(<<~JS)
      window.__marker = "kept"
      window.__opsRan = 0
      document.addEventListener("mixed:clicked", () => { window.__opsRan += 1 })
    JS
  end

  it "runs the action and the client op once each, and leaves the form unsubmitted" do
    visit_mixed "/mixed_click"
    expect(page.evaluate_script("document.querySelector('[data-testid=bump]').type")).to eq("button")

    find("[data-testid='bump']").click

    expect(page).to have_css("[data-testid='count']", text: "1")
    expect(page.evaluate_script("window.__opsRan")).to eq(1)
    expect(page).to have_css("[data-testid='submitted']", text: "not submitted")
    expect(page).to have_current_path("/mixed_click")
    expect(page.evaluate_script("window.__marker")).to eq("kept")
  end

  it "submits the form when the same bindings go through plain mix (the bug)" do
    visit_mixed "/mixed_click?merge=mix"
    expect(page.evaluate_script("document.querySelector('[data-testid=bump]').getAttribute('type')"))
      .to eq("button button")

    find("[data-testid='bump']").click

    expect(page).to have_css("[data-testid='submitted']", text: /\Asubmitted\z/)
  end
end
