---
title: In-App AI Edition Authoring - Plan
type: feat
date: 2026-07-12
topic: ai-edition-authoring
artifact_contract: ce-unified-plan/v1
artifact_readiness: implementation-ready
product_contract_source: ce-brainstorm
execution: code
deepened: 2026-07-12
---

# In-App AI Edition Authoring - Plan

## Goal Capsule

- **Objective:** Replace the Claude Desktop edition-authoring workflow with an in-app generate → preview → revise → publish pipeline, built as a production-quality demonstration of LLM engineering (structured output as the centerpiece; streaming, agentic tool use, and production operations in supporting roles).
- **Product authority:** This document's Product Contract, grounded in STRATEGY.md's "In-app authoring" and "Pattern showcase" tracks.
- **Execution profile:** Two stages. Stage 1 (U1–U7) is independently shippable; Stage 2 (U8) layers the revision chat on top. Work units in dependency order.
- **Stop conditions:** Surface a blocker instead of guessing when a decision would change product scope (R-IDs), weaken the spoiler wall (KTD5), or expose the authoring surface ungated.
- **Open blockers:** None.

---

## Product Contract

### Summary

A GM-gated authoring surface: a wizard collects edition metadata and a flexible story list, one structured-output Claude API call generates the complete edition (stories plus character comments) streaming into a live preview, and a deterministic linter validates it against the edition schema, word budgets, and the campaign phase's reserved-terms ledger before it persists as a draft. Drafts are revised through an AI chat with a bounded tool surface, then published.

### Problem Frame

Editions are currently authored in a Claude Desktop project holding four knowledge files: a setting brief, a campaign reference with a seven-phase timeline and a tiered spoiler ledger, and two publication voice skills (Flint Tribune, Pryce of Progress) that emit app-ready JSON. The workflow works but ends in a manual chain — generate in Desktop, download JSON, import into the database by hand. The deeper motivation is professional: the GM (a software engineer) wants to learn and demonstrate building a production AI pipeline end to end, and this feature is the vehicle. Convenience is the forcing function; the demonstration is the goal.

### Key Decisions

- **Input granularity is per-story; generation granularity is the whole edition.** The wizard collects a spec story by story, but a single structured-output call generates the complete edition. A front page is editorially coherent — the attention bar and summary ticker reference the main story, and character comments react to the whole page — so isolated per-story generation would break it. Per-story regeneration happens in revision, where the rest of the edition is context.
- **The spoiler wall is deterministic, never model-inferred.** The campaign phase is derived from the edition's in-world date via a lookup table (shown in the wizard, GM-overridable), and the linter scans generated text against that phase's reserved-terms ledger. The model receives the reference material for flavor; it does not decide what is safe to print.
- **Structured output is the showcase; the revision chat is stage 2.** The wizard pipeline ships first and stands alone; the draft-scoped revision chat (agentic tool use) layers on second within the same milestone.
- **Auth is a swappable boundary inside the app, not an external service.** One guard on all authoring routes delegating to a pluggable strategy; v1 is HTTP Basic with credentials from deployment config. Host-agnostic (Render today, any host later); a real auth provider later replaces the strategy, not the controllers.
- **Bring-your-own Claude key, encrypted at rest.** The deployment operator configures their own Anthropic API key in a GM settings surface; the developer's personal key is never baked in. Claude is the only provider for now, behind a thin client wrapper so a second provider is additive.
- **Campaign knowledge ships as per-newspaper prompt assets in the repo.** Voice, reference, and setting material are versioned files, not database records, and not editable in-app. This keeps the future multi-setting roadmap a data swap rather than a rewrite.
- **Comments have no wizard step.** The 4-6 character comments generate with the edition per the roster rules and are adjusted in revision if needed.

### Actors

- A1. **GM** — sole authorized author; runs the wizard, revises, publishes; also the deployment operator.
- A2. **Players** — readers of published editions; their surface is unchanged.
- A3. **Generation pipeline** — the Claude API integration that turns an edition spec into a draft.

### Requirements

**Generation wizard**

- R1. The GM composes an edition spec through a multi-step wizard: edition metadata first (newspaper, in-world date, volume/issue, optional attention bar), then a story list.
- R2. Each story entry carries a story type and an optional free-text prompt, and the list supports variable story counts and type mixes.
- R3. A story entry with no prompt (expected for advertisements) generates setting-appropriate content on its own.
- R4. The wizard derives the campaign phase from the edition's in-world date via a timeline lookup and displays it with a GM override.

**Generation pipeline and validation**

- R5. One structured-output API call generates the complete edition — stories and character comments — constrained to the edition JSON schema.
- R6. Generation progress streams into the page so the GM watches the edition arrive rather than staring at a spinner.
- R7. A deterministic linter checks every generated or imported edition: schema validity, per-type word budgets, reserved-terms scan for the effective phase, and comment roster rules (4-6 comments, 280-character cap, at least one street-level voice).
- R8. Lint violations surface on the draft — reserved-term violations block publishing, word-budget and roster issues warn; the GM resolves them by revising or regenerating, and nothing auto-publishes.
- R9. Generated editions persist as unpublished drafts; publishing is always an explicit GM action.
- R10. The generation prompt context includes the newspaper's voice asset, the campaign reference material, and recent published editions for continuity of ongoing beats.

**Revision and publishing**

- R11. The GM revises a draft through a chat scoped to that draft, whose bounded tools apply targeted changes (regenerate a story, rework a headline, replace a comment) with the full edition as context; changed content re-runs the linter.
- R12. The GM publishes a draft from a preview rendered on the real front-page layout; published editions appear to players like any other edition.

**Import fallback**

- R13. The same validate-and-persist rail accepts pasted Desktop-generated JSON as an alternate input, so the Desktop workflow remains a fallback.

**Access and configuration**

- R14. All authoring routes (wizard, drafts, revision, settings) sit behind a swappable auth boundary; the v1 strategy is HTTP Basic with credentials from deployment configuration.
- R15. The Anthropic API key is configured per deployment through a GM settings surface and stored encrypted at rest.

**Data model**

- R16. Edition day validation accepts 1-91 to match the setting's 91-day seasons (currently capped at 90 in app/models/edition.rb).

### Key Flows

```mermaid
flowchart TB
  W[Wizard: metadata + story list] --> S[Edition spec]
  S --> G[Single structured generation call\nstreams into preview]
  J[Pasted Desktop JSON] --> L
  G --> L{Linter: schema, word budgets,\nreserved terms, roster rules}
  L -->|violations| D
  L -->|clean| D[Unpublished draft]
  D --> RC[Revision chat: bounded tools,\nper-story regeneration]
  RC --> L
  D --> P[GM publishes]
  P --> R[Players read edition]
```

- F1. **Generate.**
  - **Trigger:** GM opens the authoring wizard.
  - **Steps:** Wizard collects metadata, derives and displays the phase (override available), collects the story list; GM submits; one structured call generates the edition, streaming into a preview; the linter runs; the edition lands as a draft with any violations flagged.
  - **Covers:** R1-R10.
- F2. **Revise and publish.**
  - **Trigger:** GM opens a draft.
  - **Steps:** GM issues revision instructions in the draft's chat; tools apply targeted regenerations with the full edition as context; linter re-runs on changed content; GM publishes from the front-page preview.
  - **Covers:** R11, R12, R9.
- F3. **Import.**
  - **Trigger:** GM pastes JSON generated in Claude Desktop.
  - **Steps:** The payload runs through the same linter and draft persistence; flow continues as F2.
  - **Covers:** R13.

### Acceptance Examples

- AE1. **Covers R7, R8.** Given an edition dated within Phase 3, when a generated story body contains "Borne", then the linter flags a reserved-term violation on the draft and the draft cannot be published until the GM revises or regenerates the story.
- AE2. **Covers R3.** Given a story entry of type advertisement with an empty prompt, when the edition generates, then the advertisement contains period- and setting-appropriate content consistent with the newspaper's voice.
- AE3. **Covers R4, R7.** Given the wizard derived Phase 4 and the GM overrides to Phase 3, when the linter runs, then it scans against the Phase 3 ledger.
- AE4. **Covers R16.** Given edition metadata dated the 91st of Winter, when the GM saves, then the edition persists without a validation error.
- AE5. **Covers R5, R9.** Given the API returns a response that fails schema validation after retries, when the pipeline gives up, then the failure is shown to the GM and no partial edition, story, or comment rows persist.

### Success Criteria

- New editions are authored in-app; the Desktop project becomes a fallback rather than the workflow (the signal STRATEGY.md already earmarks for this track).
- Published AI-generated editions are indistinguishable in structure and rendering from the existing seed editions.
- The pipeline demonstrates the four learning goals concretely: schema-constrained generation with validation and retry, streamed generation UX, tool-based revision, and operable production posture (gated routes, encrypted key management, visible failure handling).

### Scope Boundaries

**Deferred for later**

- Manual edit forms for editions and stories (AI revision is the only edit path in v1).
- Multi-setting/multi-campaign support and in-app editing of voice or reference assets.
- Modular page-layout templates beyond the current flexible grid.
- Additional LLM providers beyond Claude.
- Cost/usage dashboards beyond basic request visibility.
- A GM-facing model picker (model is app config in v1; see KTD3).

**Outside this product's identity**

- User accounts and multi-user authentication.
- Public or player-facing generation of any kind.

### Dependencies / Assumptions

- The Anthropic Ruby SDK provides the needed surface (structured outputs via JSON schema, streaming, tool use) — confirmed against current API documentation.
- The four Desktop knowledge files in .temp/ are the source material to be adapted into repo prompt assets; the reference document's timeline section supports a mechanical date-to-phase lookup.
- The editions schema already matches the Desktop JSON contract (city, edition_type, price columns exist; the data-model table in CLAUDE.md is stale on this).
- The front-page layout renders variable story counts today (app/views/editions/show.html.erb iterates a grid), so the wizard's flexible story list needs no layout work.
- Single-GM usage; hosting is Render today and must not be assumed elsewhere.

### Sources / Research

- .temp/flint-tribune.md, .temp/pryce-of-progress.md — voice skills defining the edition JSON contract, word budgets (main 350-420, secondary 80-110, side 170-220 words), comment roster and selection rules.
- .temp/zeitgeist_newspaper_reference.md — seven-phase timeline and tiered reserved-terms ledger (the lint's data source); .temp/setting_brief.md — setting canon.
- db/schema.rb — editions/stories/comments/characters columns aligning with the JSON contract.
- app/models/edition.rb — day validation currently 1-90 (R16); app/models/comment.rb — 280-char validation and Turbo Stream broadcast pattern to mirror.
- app/views/editions/show.html.erb — flexible front-page grid, comment section with turbo_stream_from subscription.
- STRATEGY.md — "In-app authoring" and "Pattern showcase" tracks; CLAUDE.md M2 sketch this plan supersedes in shape (form-first rather than chat-first).
- Anthropic API documentation (loaded during planning; load-bearing): structured outputs via `output_config.format` JSON schema, streaming required for long outputs, Ruby SDK tool runner for bounded tool loops, prompt caching as byte-exact prefix match with `cache_control` breakpoints.

---

## Planning Contract

**Product Contract preservation:** changed: R8 — clarified violation severities (reserved terms block, budgets/roster warn) to match the linter's model; a wording refinement, not a scope change. All other R-IDs, A/F/AE IDs, and scope boundaries carried verbatim from the brainstorm. The brainstorm's "Outstanding Questions — deferred to planning" list is resolved into the Key Technical Decisions below; residual execution-time unknowns moved to Open Questions.

### Key Technical Decisions

- KTD1. **Generation runs in a background job; progress reaches the page over Turbo Streams.** A structured generation call can run for minutes — inside a web request it would couple to HTTP timeouts and die on navigation. An `EditionGenerationJob` (Solid Queue, already in the stack) makes the API call and broadcasts progress and per-story arrivals to a draft-scoped stream, mirroring the existing `Comment#broadcast_append_to` pattern. Streaming granularity is per-story arrival plus status updates, not per-token — structured JSON arrives as parseable chunks, and per-story rendering is the honest v1 granularity (R6).
- KTD2. **Schema enforcement at the API layer, validation defense at the app layer.** The generation call uses the SDK's structured-output support (`output_config.format` with a JSON schema mirroring the edition contract), which guarantees parseable, schema-shaped output. The app still validates the parsed payload (model validations plus the linter) before persisting — the API guarantees shape, not content. On parse/validation failure: up to 2 retries, then a visible failure with nothing persisted (AE5).
- KTD3. **Model is app configuration, not user configuration.** Default `claude-opus-4-8`, set in one config location; only the API key is GM-configurable (R15). A model picker is deferred (Scope Boundaries).
- KTD4. **Prompt assembly is cache-first.** Assets ride in a fixed order — voice file, setting brief, campaign reference — as the stable prefix with a `cache_control` breakpoint, so repeat generations and revision turns read the corpus at cache rates. Volatile content (date, effective phase, story spec, recent-editions digest) follows the breakpoint. The digest covers up to 3 recent published editions of the same newspaper, condensed to headlines/decks/tickers.
- KTD5. **Campaign state is structured data, not parsed prose.** Three curated YAML files — timeline (date range → phase), reserved terms (term, earliest permitted phase, match patterns), roster (characters, emojis, street-level flag) — are the source of truth for phase derivation (R4) and the linter (R7). The GM updates campaign state by editing these files; the prose reference doc feeds only the prompt.
- KTD6. **Auth is a controller concern delegating to a strategy object.** `GmAuthentication` guards a `gm` route namespace; the v1 strategy is HTTP Basic reading credentials from Rails credentials/ENV. Swapping to a real auth provider later replaces the strategy class only (R14).
- KTD7. **API key stored via Active Record encryption on a singleton Setting record.** Rails' built-in `encrypts` handles at-rest encryption; the settings page masks the stored key (R15). Requires AR encryption keys in credentials (see Open Questions).
- KTD8. **The SDK is wrapped once, and tests substitute at that seam.** `EditionGenerator` is the only class that touches the anthropic gem. Tests inject a fake generator/client — no live API calls, no webmock/vcr dependency, consistent with the repo's no-mocking-unless-impractical posture (real API calls in CI are impractical).
- KTD9. **Revision chat uses the SDK tool runner over app-defined tools.** Three bounded tools — regenerate a story, regenerate/replace comments, update an edition field — each mutates the draft, re-runs the linter, and broadcasts the refreshed preview. Chat messages persist in a draft-scoped table so a conversation survives reloads. The tool surface is the permission boundary: the model can only do what the three tools do (R11).

### High-Level Technical Design

Component topology — how the authoring subsystem attaches to the existing app:

```mermaid
flowchart TB
  subgraph GM surface [gm namespace, GmAuthentication]
    WZ[Wizard UI\nStimulus steps] --> EC[Gm::EditionsController]
    IM[Import paste form] --> IC[Gm::ImportsController]
    CH[Revision chat UI] --> RC2[Gm::RevisionsController]
    ST[Settings page] --> SC[Gm::SettingsController]
  end
  EC -->|EditionSpec| JOB[EditionGenerationJob\nSolid Queue]
  RC2 --> RJOB[RevisionJob\ntool runner loop]
  JOB --> GEN[EditionGenerator\nanthropic gem wrapper]
  RJOB --> GEN
  GEN --> API[(Claude API\nstructured output)]
  GEN --> PA[PromptAssets\napp/prompts + cache breakpoints]
  JOB --> PERSIST[Draft persistence\nedition + stories + comments txn]
  IC --> PERSIST
  PERSIST --> LINT[EditionLinter\nconfig/campaign YAML]
  RJOB --> LINT
  JOB -.broadcast.-> TS[Turbo Stream\ndraft preview channel]
  RJOB -.broadcast.-> TS
  SC --> SET[(Setting\nencrypted API key)]
  GEN --> SET
```

Generation sequence (F1):

```mermaid
sequenceDiagram
  participant GM as GM browser
  participant C as Gm::EditionsController
  participant Q as EditionGenerationJob
  participant G as EditionGenerator
  participant A as Claude API
  participant DB as SQLite
  GM->>C: submit wizard (EditionSpec)
  C->>DB: create pending draft shell
  C->>Q: enqueue(spec, draft)
  C-->>GM: redirect to draft page (subscribed to stream)
  Q->>G: generate(spec)
  G->>A: structured-output call (cached prefix + spec)
  A-->>G: streamed JSON chunks
  G-->>Q: per-story payloads as they complete
  Q-->>GM: broadcast story into preview
  Q->>DB: transaction: stories + comments + metadata
  Q->>Q: run EditionLinter
  Q-->>GM: broadcast lint results + final state
```

Draft lifecycle:

```mermaid
stateDiagram-v2
  [*] --> generating: wizard submit / enqueue
  generating --> draft: persisted + linted
  generating --> failed: retries exhausted (AE5)
  failed --> generating: GM retries
  draft --> draft: revision chat turn (re-lint)
  draft --> published: GM publishes (no blocking violations)
  published --> [*]
```

### Assumptions

- Active Record encryption keys may not yet exist in credentials; U1 sets them up if absent.
- Development runs jobs on the async Active Job adapter in-process; production runs Solid Queue in Puma. Both deliver Turbo Stream broadcasts via the dev async / prod solid_cable cable adapters already configured.
- The .temp/ files are adapted (not copied verbatim) into prompt assets: Desktop-skill interaction instructions ("ask the user for…") and the JSON-payload examples are stripped, since the wizard supplies inputs and the schema enforces shape.

### System-Wide Impact

- **Public route draft leakage (must fix in U6).** `EditionsController#show` currently finds any edition by id with no `published` scope — safe today because all seeded editions are published, but drafts would be publicly reachable the moment U4 creates one. U6 scopes the public show to published editions (drafts render only under the gm namespace).
- **Preview reuses reader-facing partials.** The draft preview renders the same front-page components players see; lint badges and authoring chrome live in gm views only, so nothing authoring-specific leaks into the public render path.
- **Character auto-creation feeds the public comment picker.** DraftPersister's `find_or_create_by` on comment characters means a generated character outside the seeded roster would appear in the reader comment dropdown. `config/campaign/roster.yml` is the guard: the linter flags comments from non-roster characters (warning severity).
- **Job and cable infrastructure reuse.** Development runs jobs in-process (async adapter) and production runs Solid Queue inside Puma; broadcasts ride the existing cable setup in both. No new infrastructure, but a dev-server restart mid-generation abandons the in-flight job — the draft stays in `generating`/`failed` state rather than corrupting.

### Risks & Dependencies

- **AI-generated content is untrusted input rendered into pages.** Story bodies and comments must go through Rails' default escaping — no `raw`/`html_safe` on generated fields. The brakeman gate on U6/U7 backstops this.
- **Streamed-JSON parsing may prove fragile.** Mitigation already planned: fall back to status-only progress (Open Questions) — R6's intent survives either way.
- **API spend is bounded by design.** Every generation is an explicit GM action; retries cap at 2; the U8 tool-runner loop carries a max-iterations bound. No unattended loops exist.
- **Deploy prerequisites.** The Render (or any host) environment needs the HTTP Basic credential pair and Active Record encryption keys before first boot; missing encryption keys fail loudly at key save, not silently.
- **The spoiler wall is only as good as the ledger.** `reserved_terms.yml` is hand-curated; a term missing from it passes the lint. Mitigation: AE1-style tests pin the ledger's mechanics, and the GM updates the file as the campaign advances (KTD5 makes that a one-file edit).

### Open Questions

**Deferred to implementation (non-blocking)**

- Exact partial-JSON parsing for per-story broadcast: parse complete story objects out of the streamed response vs. fall back to status-only progress if chunk boundaries prove unreliable. The fallback still satisfies R6's intent; pick whichever proves robust against the real stream.
- How aggressively to trim the campaign reference in the prompt (full document vs. curated sections) — tune against observed token usage and output quality.
- Whether the Desktop payload's `edition` wrapper key and field spellings need a small mapping layer at import (U7) — verify against a real exported payload.

---

## Output Structure

New files this plan creates (existing directories omitted; per-unit Files lists are authoritative):

```text
app/
  controllers/
    concerns/gm_authentication.rb
    gm/{base,editions,imports,revisions,settings}_controller.rb
  jobs/{edition_generation_job,revision_job}.rb
  models/{setting,chat_message}.rb
  models/edition_spec.rb            # form object (ActiveModel)
  services/{edition_generator,edition_linter,prompt_assets,campaign_phase,draft_persister}.rb
  prompts/
    setting_brief.md
    reference.md
    voices/{flint-tribune,pryce-of-progress}.md
  views/gm/...                      # wizard, draft preview, import, settings, chat
  javascript/controllers/{wizard,revision_chat}_controller.js
config/campaign/{timeline,reserved_terms,roster}.yml
test/...                           # per-unit test files below
```

---

## Implementation Units

### Stage 1 — wizard pipeline

### U1. Data groundwork: settings model and day-range fix

**Goal:** A singleton Setting record holding the encrypted Anthropic API key, and editions accepting day 1-91.
**Requirements:** R15 (storage), R16.
**Dependencies:** None.
**Files:** `db/migrate/*_create_settings.rb`, `app/models/setting.rb`, `app/models/edition.rb`, `test/models/setting_test.rb`, `test/models/edition_test.rb`, `test/fixtures/settings.yml`.
**Approach:** Setting is a single-row table (`Setting.instance` accessor) with `encrypts :anthropic_api_key`. Run `bin/rails db:encryption:init` and store keys in credentials if not already present. Change the day validation to `in: 1..91`.
**Patterns to follow:** Model validation style in `app/models/edition.rb`; fixture conventions in `test/fixtures/`.
**Test scenarios:**
- Covers AE4. Edition with day 91 is valid; day 92 and day 0 are invalid.
- Setting round-trips the API key through encryption (stored ciphertext differs from plaintext; reader returns plaintext).
- `Setting.instance` returns the same record across calls and creates it on first access.
- `api_key_configured?` is false for blank/nil key, true otherwise.
**Verification:** Model tests green; a console round-trip shows the key column encrypted at rest.

### U2. GM auth boundary and settings surface

**Goal:** Every authoring route requires GM auth through a swappable strategy; the GM can store their API key on a settings page.
**Requirements:** R14, R15 (UI).
**Dependencies:** U1.
**Files:** `app/controllers/concerns/gm_authentication.rb`, `app/controllers/gm/base_controller.rb`, `app/controllers/gm/settings_controller.rb`, `app/views/gm/settings/show.html.erb`, `config/routes.rb`, `test/controllers/gm/settings_controller_test.rb`.
**Approach:** `GmAuthentication` includes a `before_action` that delegates to a strategy object (v1: HTTP Basic against credentials/ENV values). `Gm::BaseController` includes the concern; all authoring controllers inherit from it. Settings page shows a masked key indicator and accepts a new key. The key parameter joins `filter_parameters`, and the key is never passed as a job argument — jobs read it from Setting at call time.
**Test scenarios:**
- Unauthenticated request to any gm route returns 401.
- Authenticated request succeeds.
- Updating the key persists it encrypted and never renders the plaintext back into the page.
- Error and failure paths: wrong credentials rejected; blank key submission handled with a form error rather than clearing silently (explicit clear allowed via checkbox or similar).
- The key parameter is covered by Rails parameter filtering, so its value cannot appear in request logs.
**Verification:** Controller tests green; brakeman run shows no new warnings on the auth surface.

### U3. Campaign data, prompt assets, and phase derivation

**Goal:** Versioned prompt assets and campaign data files, plus deterministic date-to-phase derivation.
**Requirements:** R4 (derivation), R10 (assets), feeds R7.
**Dependencies:** None (parallel with U1/U2).
**Files:** `app/prompts/setting_brief.md`, `app/prompts/reference.md`, `app/prompts/voices/flint-tribune.md`, `app/prompts/voices/pryce-of-progress.md`, `config/campaign/timeline.yml`, `config/campaign/reserved_terms.yml`, `config/campaign/roster.yml`, `app/services/campaign_phase.rb`, `app/services/prompt_assets.rb`, `test/services/campaign_phase_test.rb`, `test/services/prompt_assets_test.rb`.
**Approach:** Adapt the four .temp/ documents into prompt assets (strip Desktop interaction instructions and JSON examples). Curate the reference doc's Reserved Terms table into `reserved_terms.yml` (term, earliest phase, match patterns including case variants) and the timeline into `timeline.yml` (year/season/day ranges → phase 1-7). `roster.yml` carries the 13 comment characters with emoji and a street-level flag. `CampaignPhase.derive(year:, season:, day:)` does a range lookup. `PromptAssets` resolves a newspaper to its voice file (parameterized name) and loads shared assets.
**Test scenarios:**
- Phase derivation at documented boundaries: Summer 500 → 2; Autumn 500 → 3; Spring 11, 501 → 4; Summer 501 → 5; a date before Spring 500 and after the final phase raise or clamp explicitly.
- Ledger loads and exposes reserved terms for a given phase (term permitted at phase N is absent from the scan list at N, present at N-1).
- Voice resolution: both seeded newspapers resolve to their asset; an unknown newspaper raises a clear error.
**Verification:** Service tests green; each YAML file parses and covers the documented phases/terms/roster.

### U4. Edition spec and generation pipeline

**Goal:** A validated edition spec travels through a background job to the Claude API and lands as a complete draft, or fails visibly with nothing persisted.
**Requirements:** R3, R5, R9, R10; KTD1, KTD2, KTD4, KTD8.
**Dependencies:** U1, U3.
**Files:** `Gemfile` (+ `anthropic`), `app/models/edition_spec.rb`, `app/services/edition_generator.rb`, `app/services/draft_persister.rb`, `app/jobs/edition_generation_job.rb`, `test/models/edition_spec_test.rb`, `test/services/edition_generator_test.rb`, `test/jobs/edition_generation_job_test.rb`.
**Approach:** `EditionSpec` (ActiveModel) validates metadata plus a stories array of `{story_type, prompt}` entries. `EditionGenerator` builds the request — stable cached prefix (voice, setting, reference) then volatile tail (date, effective phase, spec, recent-editions digest), JSON schema for the full edition including comments, streaming call — and yields per-story payloads as they parse. Promptless stories get a standing instruction to invent setting-appropriate content (R3). `DraftPersister` writes edition + stories + comments in one transaction, resolving comment characters by name (`find_or_create_by` with emoji from payload). The job wires generator → persister → linter → broadcasts, with retry ×2 on parse/validation failure then a failed state.
**Execution note:** All tests run against a fake generator/client injected at the KTD8 seam; assert on the request the builder produces, not on live API behavior.
**Test scenarios:**
- Happy path: valid spec + fake response → draft edition with stories, comments, `published: false`; characters resolved (existing matched, new created with emoji).
- Covers AE5. Fake client returns schema-invalid payloads three times → job records failure, broadcasts it, and zero edition/story/comment rows persist.
- Covers AE2 (prompt half). Spec with a promptless advertisement → built request carries the invent-setting-appropriate instruction for that slot.
- Prompt assembly: request contains voice + setting + reference in stable order with a cache breakpoint, and the digest of up to 3 recent published editions of the same newspaper after it; a newspaper with no published editions produces an empty digest without error.
- Edge: spec with zero stories is invalid; spec with unknown story type is invalid.
**Verification:** Unit and job tests green; a manual run with a real key (execution-time smoke, not CI) produces a persisted draft.

### U5. Edition linter

**Goal:** A pure, deterministic linter that turns a draft plus an effective phase into a list of violations with severities.
**Requirements:** R7, R8 (violation data); KTD5.
**Dependencies:** U3.
**Files:** `app/services/edition_linter.rb`, `test/services/edition_linter_test.rb`.
**Approach:** Input: an edition (with stories and comments) and an effective phase. Checks: required fields per story type; word-count bands per type (main 350-420, secondary 80-110, tertiary 170-220, ±20% tolerance before flagging); reserved-terms scan of all prose fields against the ledger for the phase; roster rules (4-6 comments, each ≤280 chars, at least one street-level character). Output: violation objects with rule, location, message, and severity — reserved-term hits are `blocking` (publish disabled), word-budget and roster issues are `warning`.
**Execution note:** Build test-first; this unit is pure logic and the plan's clearest TDD candidate.
**Test scenarios:**
- Covers AE1. Phase 3 edition whose story body contains "Borne" → blocking violation naming the story and term; same body at phase 5 → no violation.
- Covers AE3. Linter receives overridden phase 3 while the date implies 4 → scans with the phase it was given.
- Reserved-term matching catches case variants and possessives per the ledger's patterns ("Obscurati", "the Obscurati's").
- Word budgets: main story at 380 words passes; at 250 flags; boundary at the tolerance edge documented in the test.
- Roster: 3 comments flags; 7 flags; a 281-char comment flags; comment set with no street-level character flags.
- Clean fixture edition produces an empty violation list.
**Verification:** Linter test suite green and readable as a specification of the rules.

### U6. Authoring wizard, streaming preview, and publish

**Goal:** The GM composes a spec in a wizard, watches the draft arrive, reviews it with lint results on the real front page, and publishes.
**Requirements:** R1, R2, R4 (override UI), R6, R8 (enforcement), R9, R12; F1; KTD1.
**Dependencies:** U2, U4, U5.
**Files:** `app/controllers/gm/editions_controller.rb`, `app/views/gm/editions/` (new/wizard, show/preview, index), `app/javascript/controllers/wizard_controller.js`, `config/routes.rb`, `test/controllers/gm/editions_controller_test.rb`, `test/system/gm_authoring_test.rb`.
**Approach:** Wizard steps (metadata with derived phase + override field, story list with add/remove rows, review) handled by one Stimulus controller over a single form; submit builds an EditionSpec, creates the pending draft, enqueues the job, and lands on the draft page subscribed via `turbo_stream_from`. Draft page renders the existing front-page partials/components for preview, a lint panel, and a publish button disabled while blocking violations exist. Publish flips `published` after re-checking violations server-side. This unit also scopes the public `EditionsController#show` to published editions so drafts are reachable only under the gm namespace (System-Wide Impact). A failed draft's page offers a retry action that re-enqueues generation with the same spec.
**Patterns to follow:** `comment_thread_controller.js` and the comment section's `turbo_stream_from` wiring; SelectMenuComponent for selects; existing front-page rendering from `app/views/editions/show.html.erb`.
**Test scenarios:**
- Controller: unauthenticated 401 on every action; create with valid spec enqueues the job and creates a pending draft; create with invalid spec re-renders with errors and enqueues nothing.
- Covers AE3 (UI half). Phase override param is passed through to the job/linter as the effective phase.
- Publish with a blocking violation is rejected server-side even if the button state were bypassed; publish on a clean draft sets `published` and the edition renders at the public route.
- Covers R9. An unpublished draft requested at the public editions route returns 404; the same draft renders under the gm preview route.
- Retry on a failed draft re-enqueues the generation job and returns the draft to generating state.
- System test: wizard filled (fake generator) → stories appear in preview → lint panel visible → publish → edition on the front page.
**Verification:** Controller and system tests green; manual walkthrough in dev shows stories arriving progressively.

### U7. Desktop JSON import rail

**Goal:** Pasted Desktop-exported JSON becomes a linted draft through the same persistence path.
**Requirements:** R13; F3.
**Dependencies:** U2, U4 (DraftPersister), U5.
**Files:** `app/controllers/gm/imports_controller.rb`, `app/views/gm/imports/new.html.erb`, `config/routes.rb`, `test/controllers/gm/imports_controller_test.rb`.
**Approach:** A paste form; parse the Desktop payload shape (top-level `edition` with nested `stories`, sibling `comments`), map onto DraftPersister, run the linter with the phase derived from the payload's date, land on the draft preview.
**Test scenarios:**
- Valid payload (fixture mirroring the Desktop contract, including edition_type/price/city) → draft with stories and comments, lint results attached.
- Malformed JSON → form error, nothing persisted.
- Payload violating the ledger for its phase → draft created with blocking violation (import never bypasses the lint).
**Verification:** Controller tests green; a real Desktop export pastes through successfully (execution-time check).

### Stage 2 — revision chat

### U8. Draft-scoped revision chat with bounded tools

**Goal:** The GM converses with the draft; the model applies targeted changes through three app-defined tools, and every change re-lints and refreshes the preview.
**Requirements:** R11; F2; KTD9.
**Dependencies:** U4, U5, U6.
**Files:** `db/migrate/*_create_chat_messages.rb`, `app/models/chat_message.rb`, `app/controllers/gm/revisions_controller.rb`, `app/jobs/revision_job.rb`, extension of `app/services/edition_generator.rb` (or a sibling `revision_engine.rb`), chat view + Stimulus controller, `test/models/chat_message_test.rb`, `test/jobs/revision_job_test.rb`, `test/controllers/gm/revisions_controller_test.rb`.
**Approach:** ChatMessage belongs to edition (role, body). Posting a message enqueues RevisionJob, which runs the SDK tool runner: system context = current edition serialized + voice/reference (cached prefix), tools = `regenerate_story`, `regenerate_comments`, `update_edition_field`. Each tool executes app-side (targeted structured generation for the story/comments case), mutates the draft, re-runs the linter, and broadcasts preview + lint updates; the assistant's closing message lands in the chat. Conversation replays prior ChatMessages. The tool-runner loop carries a max-iterations bound so a single GM message cannot spend unbounded API calls.
**Test scenarios:**
- Fake client scripting a `regenerate_story` call → that story's fields change, others untouched, linter re-ran, broadcasts sent, assistant reply persisted.
- Covers AE1 (resolution path). Draft with a blocking violation → revision that removes the term → violation clears and publish becomes available.
- Tool boundary: a scripted call to an undefined tool is rejected and surfaced as an error message in chat, draft untouched.
- Conversation context: second message's request includes prior chat turns and current (post-revision) edition state.
- Error path: API failure mid-revision leaves the draft unchanged and posts a visible error to the chat.
**Verification:** Tests green; manual session revises a headline and publishes.

---

## Verification Contract

| Gate | Command | Applies to | Done signal |
|---|---|---|---|
| Unit + integration tests | `bin/rails test` | All units | Green, including new suites per unit |
| System tests | `bin/rails test:system` | U6 | Wizard-to-publish path passes with fake generator |
| Lint/style | `bin/rubocop` | All units | No new offenses |
| Security scan | `bin/brakeman` | U2, U7 (auth, params, key handling) | No new warnings |
| Live smoke (manual, not CI) | Generate one edition per newspaper with a real key in dev | U4-U6 | Draft persists, streams, lints, publishes |

Test scenarios in each unit are the coverage floor; AE1-AE5 must each be enforced by at least one cited test.

## Definition of Done

- All eight units landed with the full suite green (`bin/rails test`, `bin/rails test:system`, `bin/rubocop`, `bin/brakeman` clean).
- Each acceptance example AE1-AE5 is enforced by a test named in the unit scenarios.
- The GM can, in a deployed or dev environment with a real key: configure the key in settings, generate an edition through the wizard, watch it arrive, see lint results, revise via chat, and publish — and players see the published edition unchanged from today's reading experience.
- Pasting a Desktop export produces a linted draft (fallback path proven).
- All authoring routes reject unauthenticated requests; the API key is encrypted at rest and never rendered back in plaintext.
- No dead-end or experimental code from abandoned approaches remains in the diff.
