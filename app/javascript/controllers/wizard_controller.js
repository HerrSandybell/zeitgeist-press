import { Controller } from "@hotwired/stimulus"

// Drives the edition wizard: step navigation, story-row management, and the
// derived-phase display (server-computed so the timeline has one source of truth).
export default class extends Controller {
  static targets = ["step", "storyRows", "template", "phaseDisplay"]
  static values = { phaseUrl: String }

  connect() {
    this.index = 0
    this.showStep()
    this.refreshPhase()
  }

  next() {
    this.index = Math.min(this.index + 1, this.stepTargets.length - 1)
    this.showStep()
  }

  prev() {
    this.index = Math.max(this.index - 1, 0)
    this.showStep()
  }

  showStep() {
    this.stepTargets.forEach((el, i) => { el.hidden = i !== this.index })
  }

  addStory() {
    this.storyRowsTarget.appendChild(this.templateTarget.content.cloneNode(true))
  }

  removeStory(event) {
    event.target.closest("[data-story-row]").remove()
  }

  async refreshPhase() {
    const field = (name) =>
      this.element.querySelector(`[name="edition_spec[${name}]"]`)?.value

    const params = new URLSearchParams({
      year: field("year") || "",
      season: field("season") || "",
      day: field("day") || ""
    })

    try {
      const response = await fetch(`${this.phaseUrlValue}?${params}`, {
        headers: { Accept: "application/json" }
      })
      const data = await response.json()
      this.phaseDisplayTarget.textContent = response.ok ? `Phase ${data.phase}` : "—"
    } catch {
      this.phaseDisplayTarget.textContent = "—"
    }
  }
}
