import { Controller } from "@hotwired/stimulus"

// Drives the edition wizard: step navigation with client-side validation
// gating, the capped advertisement slot list, and the derived-phase display
// (server-computed so the timeline has one source of truth).
export default class extends Controller {
  static targets = ["step", "adRows", "adTemplate", "addAdButton", "phaseDisplay", "referenceLine"]
  static values = {
    phaseUrl: String, initialStep: Number, maxAds: Number,
    suggestions: Object, prefillOnConnect: Boolean
  }

  connect() {
    this.index = this.hasInitialStepValue ? this.initialStepValue : 0
    this.showStep()
    this.updateAdButton()
    // Only prefill from the latest edition on a fresh form — never on a
    // validation re-render, where it would clobber what the GM just typed.
    if (this.prefillOnConnectValue) this.applySuggestion()
    this.refreshPhase()
  }

  // Fills masthead fields and the reference line from the selected paper's
  // latest edition. Papers with no prior edition leave the fields untouched.
  applySuggestion() {
    const id = this.field("newspaper_id")?.value
    const suggestion = this.suggestionsValue[id]

    if (!suggestion) {
      if (this.hasReferenceLineTarget) this.referenceLineTarget.hidden = true
      return
    }

    this.setField("year", suggestion.year)
    this.setField("season", suggestion.season)
    this.setField("day", suggestion.day)

    if (this.hasReferenceLineTarget) {
      const draft = suggestion.published ? "" : " (draft)"
      this.referenceLineTarget.textContent = `Latest: ${suggestion.label}${draft}`
      this.referenceLineTarget.hidden = false
    }

    this.refreshPhase()
  }

  field(name) {
    return this.element.querySelector(`[name="edition_spec[${name}]"]`)
  }

  setField(name, value) {
    const el = this.field(name)
    if (el) el.value = value
  }

  next() {
    const step = this.stepTargets[this.index]
    if (step && !this.stepValid(step)) return

    this.index = Math.min(this.index + 1, this.stepTargets.length - 1)
    this.showStep()
  }

  prev() {
    this.index = Math.max(this.index - 1, 0)
    this.showStep()
  }

  // Refuses to advance while the current step has an invalid field, surfacing
  // the browser's native validation message on the first offender.
  stepValid(step) {
    for (const field of step.querySelectorAll("input, select, textarea")) {
      if (!field.checkValidity()) {
        field.reportValidity()
        return false
      }
    }
    return true
  }

  showStep() {
    this.stepTargets.forEach((el, i) => { el.hidden = i !== this.index })
  }

  addAd() {
    if (this.adRowsTarget.children.length >= this.maxAdsValue) return

    this.adRowsTarget.appendChild(this.adTemplateTarget.content.cloneNode(true))
    this.updateAdButton()
  }

  removeAd(event) {
    event.target.closest("[data-ad-row]").remove()
    this.updateAdButton()
  }

  updateAdButton() {
    if (!this.hasAddAdButtonTarget) return

    this.addAdButtonTarget.disabled = this.adRowsTarget.children.length >= this.maxAdsValue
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
