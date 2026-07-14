---
title: GM Edition Flow Usability Pass - Plan
type: fix
date: 2026-07-13
topic: gm-edition-flow-polish
artifact_contract: ce-unified-plan/v1
artifact_readiness: implementation-ready
product_contract_source: ce-brainstorm
execution: code
---

# GM Edition Flow Usability Pass - Plan

## Goal Capsule

- **Objective:** Fix the usability and correctness gaps the first smoke test of the AI edition-authoring flow surfaced: a real two-step wizard (progress, navigation, validation gating, slot-capped composition), masthead prefill from the paper's latest edition, working draft-preview story overlays, GM navigation, newspapers seeded from voice files, and a styled GM area.
- **Product authority:** This document's Product Contract. Follow-up to `docs/plans/2026-07-12-001-feat-ai-edition-authoring-plan.md` (the feature this pass polishes); that plan's Product Contract is unchanged.
- **Execution profile:** Seven units. U3 depends on U2 (validation before wizard gating); U3 and U4 are a sequenced pair (both edit the wizard view, controller, and Stimulus controller — U4 follows U3); U7 lands last (styles the final markup). U1, U2, U5, U6 can land in any order.
- **Stop conditions:** Surface a blocker instead of guessing if a fix would change the composition contract (KTD1), weaken the published-only visibility rule for players (R7), or require touching the auth boundary.
- **Open blockers:** None.

---

## Product Contract

### Summary

A polish pass on the GM edition flow: the wizard becomes navigable and self-explanatory (step count, back/forward, blocked advancement on invalid input, errors returning to the offending step), enforces the front page's fixed story composition, prefills masthead numbers from the paper's latest edition, and gets real styling; the draft preview's story overlay works; the GM area is reachable from the navbar; and every voice file in the repo yields a selectable newspaper.

### Problem Frame

The first end-to-end smoke test of the in-app authoring flow (2026-07-12 plan, shipped) surfaced seven issues. The wizard is a bare two-fieldset form: no step indication, no way back from step 2 without losing context, no client-side gating, and server-side validation failures dump the GM back on step 1 even when the error is in the stories step. Nothing marks which fields are optional. Composing the masthead numbers (year/season/day, volume, issue) requires looking up the previous edition by hand. The story list allows compositions the front page doesn't support (e.g., three majors). The draft preview's "Continued on page" link 404s because `StoryComponent` hardcodes the public full-story route, which only serves published editions. The GM area is reachable only by typing the URL. And the GM views reference CSS classes (`gm-wizard`, `gm-flash`, …) that no stylesheet defines, so everything renders as unstyled HTML.

### Key Decisions

- **The front page composition is a fixed contract: exactly 1 major, 1 secondary, 1 tertiary, 0–5 advertisements.** Verified against the one published edition (1/1/1 + 5 ads). Enforced in the wizard UI and in `EditionSpec` validation. Flexible per-paper composition is explicitly a later initiative.
- **Newspapers are seeded from voice files, not managed in-app.** One `Newspaper` row per file in `app/prompts/voices/`, matched by slug so the dropdown can never offer a paper the generator can't voice (`PromptAssets.voice_for` raises on a missing file). In-app newspaper management is out of scope.
- **Masthead prefill comes from the paper's latest edition, embedded in the page.** No new endpoint: the controller builds a per-newspaper suggestion map (next issue number, current volume, latest date, human label) and the wizard fills fields when the paper changes, showing a "Latest: Vol. 2, No. 98 — …" reference line. All values stay editable.
- **The story step renders fixed slots, not free-form type selects.** Three fixed prompt boxes (major, secondary, tertiary) plus addable advertisement rows capped at 5. The submitted params shape is unchanged. This makes the composition contract visible instead of policed.
- **Draft preview overlays go through a GM-scoped full-story route.** `StoryComponent` takes an optional full-story path (defaulting to the public route), and the GM preview passes a `gm/`-namespaced route that skips the published filter but sits behind the existing GM auth boundary. The public route's visibility rule is untouched.
- **Restyle covers the GM screens only**, on the existing token/component layer (`base/tokens.css`, `SelectMenuComponent`). Public pages are already themed and stay untouched.

### Actors

- A1. **GM** — sole user of every surface this plan touches (behind the existing GM auth gate).
- A2. **Players** — unaffected; the public full-story route and front page behavior must not change.

### Requirements

**Wizard structure and navigation**

- R1. The wizard shows which step the GM is on and how many steps exist, on every step.
- R2. The GM can move back and forward between steps without losing entered data.
- R3. The wizard blocks advancing past a step with invalid or missing required fields, and a server-side validation failure re-renders with the offending step active.
- R4. Optional fields (attention bar, phase override, story prompts) are visibly marked optional.

**Composition and prefill**

- R5. An edition spec must contain exactly one major, one secondary, and one tertiary story, and at most five advertisements — enforced in the UI and in server-side validation.
- R6. Volume and issue number are derived automatically from the paper and the in-world date (not entered by the GM): volume = year − the paper's founding year, and the issue number grows monotonically with the date. Selecting a newspaper prefills year/season/day from that paper's latest edition and shows a reference line identifying it; papers with no editions fall back to the current defaults.

**Flow correctness and reachability**

- R7. In the GM draft preview, an overflowing story's "Continued on page" link opens the full-story overlay (no 404), while unpublished stories remain invisible on public routes.
- R8. The navbar links to the GM editions index.
- R9. Every voice file in `app/prompts/voices/` has a corresponding `Newspaper` row after seeding (Flint Tribune becomes selectable).

**Presentation**

- R10. GM screens (wizard, edition workbench, index, import, settings) are styled with the design-token layer and existing components instead of bare HTML.

### Acceptance Examples

- AE1. Given a draft edition with an overflowing major story, clicking "Continued on page 2" in the GM preview opens the cutout overlay with the full story; visiting the public `/stories/:id/full` URL for that same story still returns 404.
- AE2. Submitting the wizard with a valid masthead but a second major story is impossible through the UI; a forged request with two majors is rejected by `EditionSpec` validation, and the re-rendered form opens on the stories step.
- AE3. Selecting Flint Tribune (no editions yet) leaves the defaults; selecting Pryce of Progress prefills volume 2, issue 99, and the latest edition's date, with a reference line naming Vol. 2, No. 98.
- AE4. After `db:seed`, both Pryce of Progress and Flint Tribune appear in the wizard's newspaper dropdown, and generating for Flint Tribune finds its voice file.

### Scope Boundaries

**Deferred for later**

- Flexible / per-newspaper composition rules (user-named separate initiative).
- In-app newspaper and voice management.
- Retroactive renumbering of existing editions when a paper's founding year changes — volume/issue are computed and stored at creation, not recomputed later.

**Not in scope**

- Auth changes — the GM link is visible to all visitors; the GM routes themselves stay behind the existing auth boundary.
- Public-page styling or behavior changes.
- Import/linter composition enforcement — imported desktop editions keep the current lenient linter treatment (warning on missing major only).

### Assumptions

Made without a second confirmation round (user said "go ahead"):

1. Advertisements have no minimum (0–5); only the three article slots are mandatory.
2. Prefill copies the latest edition's date as-is; no day/season advancement logic. Volume and issue number are derived from the date, not prefilled.
3. The navbar link is labeled "GM Desk" and always visible (auth challenges on click).
4. The stories step's fixed slots replace the type dropdown entirely; advertisements are the only addable/removable rows.
5. `EditionSpec`'s existing "at least one story" validation is superseded by the composition validation.

---

## Planning Contract

### Key Technical Decisions

- **KTD1 — Single source for composition rules.** `EditionSpec::SLOT_LIMITS` (type → allowed count range: `major: 1..1, secondary: 1..1, tertiary: 1..1, advertisement: 0..5`) drives both the server-side validation and the wizard's rendered slots/ad cap. No duplicated numbers in views or JS.
- **KTD2 — Error-step routing is server-computed.** `Gm::EditionsController#create` derives the initial step from which attributes carry errors (masthead attribute errors → step 1, story/composition errors → step 2; masthead wins when both) and passes it as a Stimulus value (`data-wizard-initial-step-value`). The wizard controller reads it in `connect()` instead of always starting at 0.
- **KTD3 — Client-side gating uses native constraint validation.** `wizard#next` calls `reportValidity()` across the current fieldset's fields and refuses to advance on failure. No custom validation framework; server-side validation remains authoritative.
- **KTD4 — Prefill data is embedded, not fetched.** `#new`/`#create` build a JSON map `{newspaper_id: {year, season, day, label, published}}` from each paper's latest edition (by id), rendered as a data attribute. The Stimulus controller fills the date fields and the reference line on newspaper change; the connect-time fill is gated so it runs only on pristine `#new` renders. The view embeds a `data-wizard-prefill-on-connect-value` flag the controller sets true on `#new` and false on `#create` validation-failure re-renders, so `connect()` never overwrites values the GM just submitted (newspaper-change fills always run). Mirrors the page-embedded style already used for wizard config; `derived_phase` stays the only wizard endpoint.
- **KTD8 — Volume and issue number are derived, not GM-entered.** `Newspaper#founding_year` drives `volume_for(year) = year − founding_year`; `issue_number_for(year, season, day)` accumulates `EDITIONS_PER_YEAR` per volume plus the edition's position within its own year, giving a monotonic number whose magnitude matches each paper's masthead (old Flint Tribune in the thousands, young Pryce of Progress small). The controller computes both at create time from the paper and date; `EditionSpec` no longer collects or requires them. Founding years live in seeds (Flint 358, Pryce 499), reproducing the papers' lore volumes.
- **KTD5 — GM full-story route, threaded through the finished-preview render path.** `Gm::StoriesController#show_full` under the `gm` namespace (inherits the auth boundary from `Gm::BaseController`), finds the story unscoped, renders the existing `stories/show_full` template. The finished GM preview renders stories through the shared `editions/_front_page` partial (not `_preview_story`, which only handles mid-generation live-append), so `_front_page` gains an optional per-story full-path callable (default nil → existing public `full_story_path`, so the public front page is unchanged) that `gm/editions/show` supplies as the GM route and forwards into `StoryComponent.new(story:, full_path:)`. The overlay itself needs a frame host: the `turbo-frame#story-overlay` + `overlay-frame` backdrop currently live only in public `editions/show`, so extract that host into a shared partial and render it from `gm/editions/show` too, or the link full-page-navigates to a layoutless cutout. Public `StoriesController` and front page are untouched.
- **KTD6 — Newspaper sync is create-only and slug-matched.** `Newspaper.sync_from_voice_files!` iterates `app/prompts/voices/*.md`, matches existing rows by `slug` (so "Pryce of Progress" isn't duplicated), and creates missing rows with a titleized name that lowercases minor words ("of", "the", "and") to satisfy the `name.parameterize == filename` voice-lookup contract. Never renames or destroys. Seeds call it before edition seeding.
- **KTD7 — GM styles live in `app/assets/stylesheets/components/gm.css`**, built on `base/tokens.css` variables only (no hardcoded colors), following the existing component-stylesheet convention. Wizard/import/settings selects adopt `SelectMenuComponent` where markup allows.

### Patterns to Follow

- Stimulus values API for server→JS data (`data-wizard-phase-url-value` in `app/views/gm/editions/new.html.erb`).
- Component-scoped stylesheets under `app/assets/stylesheets/components/` (e.g., `navbar.css`, `story.css`).
- Controller tests in `test/controllers/gm/`, model tests with per-test record creation (see `test/models/chat_message_test.rb`).
- Idempotent `find_or_create_by!` seeding (`db/seeds.rb`).

---

## Implementation Units

### U1. Seed newspapers from voice files

**Goal:** Every voice file yields a selectable newspaper; Flint Tribune appears.
**Requirements:** R9 (AE4).
**Dependencies:** None.
**Files:** `app/models/newspaper.rb`, `db/seeds.rb`, `test/models/newspaper_test.rb`.
**Approach:** Add `Newspaper.sync_from_voice_files!` per KTD6; call it at the top of seeds. Keep the existing Pryce of Progress seed block working unchanged (the sync must match it by slug, not create a duplicate).
**Test scenarios:**
- Sync with both voice files present creates Flint Tribune and does not duplicate an existing "Pryce of Progress" row (slug match).
- Created names round-trip the voice lookup: `name.parameterize` equals the source filename basename for every synced paper.
- Running sync twice creates no additional rows.
**Verification:** `bin/rails db:seed` on a seeded database adds exactly one newspaper (Flint Tribune); wizard dropdown lists both papers.

### U2. Composition rules in EditionSpec

**Goal:** Server-side enforcement of the fixed front-page contract.
**Requirements:** R5 (AE2).
**Dependencies:** None.
**Files:** `app/models/edition_spec.rb`, `test/models/edition_spec_test.rb`.
**Approach:** Add `SLOT_LIMITS` (KTD1) and replace `stories_are_present_and_typed`'s at-least-one rule with per-type count validation producing messages that name the type and allowed count. Unknown-type rejection stays.
**Test scenarios:**
- Covers AE2. Valid spec (1 major, 1 secondary, 1 tertiary, 3 ads) passes.
- Two majors → invalid, error names "major".
- Missing secondary → invalid.
- Six advertisements → invalid; five → valid; zero → valid.
- Unknown story type still rejected.
**Verification:** Model tests green; a forged over-cap POST re-renders the form with errors rather than creating an edition.

### U3. Wizard navigation, gating, error routing, and slot UI

**Goal:** The wizard becomes navigable, self-explanatory, and composition-shaped.
**Requirements:** R1, R2, R3, R4, R5 (UI half) (AE2).
**Dependencies:** U2 (renders slots and messages from `SLOT_LIMITS`).
**Files:** `app/views/gm/editions/new.html.erb`, `app/javascript/controllers/wizard_controller.js`, `app/controllers/gm/editions_controller.rb`, `test/controllers/gm/editions_controller_test.rb`.
**Approach:** Step header ("Step 1 of 2 — Masthead" / "Step 2 of 2 — Stories") rendered per step; Back button on step 2 already exists — add forward/back symmetry. Within a single client-side session the steps are hidden div's (never re-rendered), so entered data persists there for free. On a server-side validation-failure re-render, though, the form is rebuilt from `@spec`: the three fixed prompt boxes and ad rows must be built by looping over `@spec.stories` (matching each submitted story_type/prompt back into its slot, one ad row per submitted advertisement) instead of the current single hardcoded blank row — otherwise a masthead-only error blanks the story text the GM already wrote. `wizard#next` gates via `reportValidity()` (KTD3). Controller computes the initial step on validation failure (KTD2); wizard `connect()` honors it. Replace the type-select rows with three fixed prompt boxes plus addable ad rows capped at `SLOT_LIMITS` (KTD1); once ad rows reach the cap, disable the "Add advertisement" button (re-enable it when a row is removed) rather than leaving it a dead click; mark attention bar, phase override, and prompts "(optional)".
**Test scenarios:**
- Covers AE2. Create with a masthead error (blank volume) responds 422 and the rendered form marks step 1 active.
- Create with valid masthead but bad composition responds 422 with step 2 active.
- Errors on both steps → step 1 active.
- A masthead-only error re-render preserves the submitted story prompts and ad rows (the re-rendered stories step shows the GM's typed content, not blank slots).
- Valid submission still creates the edition and redirects (regression).
**Execution note:** The `reportValidity` gating and ad-row cap are client behavior — verify by browser smoke; controller tests cover the server half.
**Verification:** Wizard walkthrough in the browser: can't advance with a blank masthead, the "Add advertisement" button disables at the ad cap and re-enables after a removal, failed submit lands on the failing step with story text intact.

### U4. Masthead prefill from the latest edition

**Goal:** No more looking up the previous paper by hand.
**Requirements:** R6 (AE3).
**Dependencies:** U3 (shares the wizard view, controller, and Stimulus controller; must land after U3 to avoid conflicting edits).
**Files:** `app/controllers/gm/editions_controller.rb`, `app/views/gm/editions/new.html.erb`, `app/javascript/controllers/wizard_controller.js`, `test/controllers/gm/editions_controller_test.rb`.
**Approach:** Controller builds the per-paper suggestion map (KTD4); view embeds it as a Stimulus value plus the `prefill-on-connect` flag (true only on `#new`), and adds a reference-line element; wizard controller fills year/season/day and the reference line on newspaper change, and once on connect only when the flag is set, leaving papers without editions at the current defaults. Volume and issue number are no longer wizard fields — they are derived at create time (KTD8).
**Test scenarios:**
- Covers AE3. `GET new` embeds suggestions for a paper with editions: latest date fields, label naming the latest edition, published flag.
- Create derives volume and issue number from the paper and date (KTD8), ignoring any client-submitted values.
- A paper with no editions has no suggestion entry.
- Latest edition is chosen by recency (a draft newer than the published edition wins, and its label says so).
- `#new` sets the prefill-on-connect flag true; a `create` validation-failure re-render sets it false (so submitted masthead values are not overwritten on re-render).
**Verification:** In the browser, switching papers updates the fields and reference line; on a validation-failure re-render the GM's hand-edited masthead survives (connect-time prefill is suppressed there).

### U5. GM full-story route for draft previews

**Goal:** Draft preview overlays work without loosening player-facing visibility.
**Requirements:** R7 (AE1).
**Dependencies:** None.
**Files:** `config/routes.rb`, `app/controllers/gm/stories_controller.rb`, `app/components/story_component.rb`, `app/components/story_component.html.erb`, `app/views/editions/_front_page.html.erb`, `app/views/gm/editions/show.html.erb`, `app/views/editions/show.html.erb`, `app/views/editions/_story_overlay.html.erb` (new, extracted host), `test/controllers/gm/stories_controller_test.rb`.
**Approach:** Per KTD5 — new GM route + controller reusing the existing `show_full` template; `StoryComponent` gains an optional `full_path:` argument. Because the finished GM preview renders stories through the shared `editions/_front_page` partial (not `_preview_story`, which is live-append only), thread an optional per-story full-path callable through `_front_page` (default nil preserves the public route) and have `gm/editions/show` pass the GM route. Extract the `turbo-frame#story-overlay` + `overlay-frame` backdrop host from public `editions/show` into a shared `_story_overlay` partial and render it from `gm/editions/show`, so the overflow link opens in place instead of full-page-navigating to a bare cutout.
**Test scenarios:**
- Covers AE1. Draft story via GM route (authenticated) renders the full-story cutout.
- Same draft story via public route still 404s (regression on the visibility rule).
- Published story via public route still renders (regression).
- GM route without credentials is challenged (inherits `Gm::BaseController`).
- Public front page still resolves story overlays through the public route (the nil-default callable leaves `_front_page` behavior unchanged).
**Verification:** On the finished GM workbench preview, the overflow link opens the overlay in place (no full-page navigation); the public URL for the same draft story stays a 404 and the public front page overlay is unchanged.

### U6. Navbar link to the GM area

**Goal:** GM area reachable without typing a URL.
**Requirements:** R8.
**Dependencies:** None.
**Files:** `app/components/navbar_component.html.erb`, `app/assets/stylesheets/components/navbar.css`.
**Approach:** Add a "GM Desk" link to `gm_editions_path` beside the theme switcher, styled consistently with the navbar.
**Test scenarios:** Test expectation: none — single static link; covered by any request spec rendering the layout and by U7's visual pass.
**Verification:** Link visible on public pages; clicking it reaches the GM editions index (through the auth challenge when unauthenticated).

### U7. GM area restyle on the token layer

**Goal:** GM screens look like part of the product, not unstyled HTML.
**Requirements:** R10.
**Dependencies:** U3, U4 (styles the final wizard markup); U5 (styles the final preview markup); U6.
**Files:** `app/assets/stylesheets/components/gm.css` (new), `app/views/gm/editions/*.html.erb`, `app/views/gm/imports/new.html.erb`, `app/views/gm/settings/show.html.erb`.
**Approach:** Per KTD7 — one GM component stylesheet on token variables covering the wizard (steps, slots, phase line, reference line), the edition workbench (`show`: status, lint panel, chat, preview), the index table, and the import/settings forms. Adopt `SelectMenuComponent` for GM selects where markup allows. Class names already in the views (`gm-wizard`, `gm-flash`, …) become the styling contract; add classes only where views lack hooks.
**Test scenarios:** Test expectation: none — pure presentation.
**Execution note:** Verify visually — screenshot each GM screen (Playwright MCP if configured; otherwise a throwaway Capybara/Selenium screenshot script using the existing system-test stack) in both light and dark themes before calling it done.
**Verification:** All five GM screens render with token-consistent styling in both themes; no hardcoded colors in `gm.css`.

---

## Verification Contract

- `bin/rails test` fully green (new model, controller, and component coverage included).
- `bin/rubocop` clean.
- Browser smoke of the wizard end-to-end: seed → new edition for Flint Tribune → prefill check → composition limits → generate → draft preview overlay → publish path unchanged.
- Public-surface regression: published edition front page and its story overlays behave exactly as before; draft stories stay invisible publicly.

## Definition of Done

- All seven units landed with their test scenarios passing.
- AE1–AE4 each demonstrated (test or recorded browser smoke).
- No changes to public-page behavior, the auth boundary, or the 2026-07-12 plan's Product Contract.
