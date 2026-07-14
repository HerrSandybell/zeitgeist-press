---
title: Definition of Done must include the repo's full CI gate, not a hand-written subset
date: 2026-07-14
category: workflow-issues
module: dev-workflow
problem_type: workflow_issue
component: development_workflow
severity: high
symptoms:
  - "PR opened by an agent-driven work cycle failed 4 of 6 CI checks (lint, scan_ruby, test, system-test)"
  - "Pre-existing repo-wide rubocop offenses surfaced only in CI, not during the work phase"
  - "brakeman --ensure-latest failed on version drift and bundler-audit failed on freshly disclosed gem CVEs"
  - "Tests passed locally but failed in CI because RAILS_MASTER_KEY was unset there (Active Record encryption creds)"
  - "Stale system tests for removed form fields went undetected because WSL2 has no browser to run them locally"
root_cause: missing_workflow_step
resolution_type: workflow_improvement
applies_when:
  - "An AI agent work cycle (plan -> work -> PR) runs in a repo that has an existing CI gate command (e.g. bin/ci)"
  - "The work phase's Definition of Done is narrower than the repo's full CI pipeline (e.g. only touched-file lint + unit tests)"
  - "The local environment cannot execute every CI check (no browser for system tests, missing CI-only secrets)"
  - "CI includes environment-sensitive or time-sensitive checks (tool version pins, dependency CVE scans)"
related_components:
  - testing_framework
  - tooling
tags: [definition-of-done, ci-gate, bin-ci, agent-workflow, pre-pr-verification, rubocop, bundler-audit, rails-master-key]
---

# Definition of Done must include the repo's full CI gate, not a hand-written subset

## Context

An AI-agent-driven work cycle (brainstorm → plan → work) implemented a GM edition-authoring feature on `feat/gm-edition-flow-polish`. The plan's Definition of Done said roughly "unit tests pass; rubocop clean on touched files." By that standard the work was finished: 219 unit tests green locally, rubocop clean on every touched file, committed, PR #28 opened into main.

The PR immediately failed 4 of its 6 CI checks — lint, scan_ruby, test, and system-test — across five distinct failure classes:

1. **lint** — 31 pre-existing rubocop offenses in test files elsewhere in the repo (bracket spacing, string quotes, trailing newline). "Rubocop clean on touched files" was too narrow; CI lints the whole tree. Fixed with `bin/rubocop -a`.
2. **scan_ruby (brakeman)** — `bin/brakeman` forces `--ensure-latest`; installed 8.0.4 vs released 8.0.5 → exit 5 with zero findings. Pure version drift, no code involvement. Fixed with `bundle update brakeman`.
3. **scan_ruby (bundler-audit, unmasked once brakeman passed)** — six freshly disclosed CVEs in transitive/runtime gems (websocket-driver, view_component, sqlite3, puma, net-imap, msgpack); the advisory DB had updated that same day. Again zero code involvement. Fixed with targeted `bundle update` per gem.
4. **test** — 4 errors: `ActiveRecord::Encryption::Errors::Configuration: Missing Active Record encryption credential`. CI deliberately runs without `RAILS_MASTER_KEY` (commented out in ci.yml); locally the credentials decrypt fine, so the suite was green locally and red in CI. Fixed with fixed dummy encryption keys in `config/environments/test.rb`.
5. **system-test** — three issues at once: (a) the feature removed the wizard's Volume/Issue form fields (now derived), but the system test still did `fill_in "Volume"` — stale because the dev environment (WSL2, no Chrome) cannot run system tests locally; (b) a failure pre-existing on main for ~2 months: the `long_major` fixture body was too short to overflow the 3-column layout, so the "Continued" link never appeared; (c) a latent case bug — `assert_text @long.headline` against a `text-transform: uppercase` rendering. Fixed by updating the test to the new form, lengthening the fixture, and using a case-insensitive regex.

After four fix commits driving every check green, the PR merged.

The key insight: **the repo already had the gate.** `bin/ci` (driven by `config/ci.rb` via Rails 8.1's `ActiveSupport::ContinuousIntegration`) covered failure classes 1–4:

```ruby
# config/ci.rb — the local CI gate, invoked via bin/ci
step "Setup", "bin/setup --skip-server"
step "Style: Ruby", "bin/rubocop"
step "Security: Gem audit", "bin/bundler-audit"
step "Security: Importmap audit", "bin/importmap audit"
step "Security: Brakeman code analysis",
     "bin/brakeman", "--quiet", "--no-pager", "--exit-on-warn", "--exit-on-error"
step "Tests: Rails", "bin/rails test"
# step "Tests: System", "bin/rails test:system"   # commented out — needs a browser
step "Seeds: Replant", "env RAILS_ENV=test bin/rails db:seed:replant"
```

Nothing in the agent work cycle ran it before opening the PR. The plan-level Definition of Done was hand-written and narrower than the repo's actual gate. The checks existed; they just weren't part of "done."

## Guidance

Make the repo's full CI gate the Definition of Done, and put that definition where every future plan will read it — the agent instruction file — instead of re-deriving it (narrowly) per plan.

**1. Per-repo: a top-level `## Definition of Done` section in the repo's agent instruction file** (CLAUDE.md / AGENTS.md). This repo's CLAUDE.md now carries exactly this section:

```markdown
## Definition of Done

A change is not done until:

- `bin/ci` exits 0 — rubocop, bundler-audit, importmap audit, brakeman,
  `bin/rails test`, seed replant
- `bin/rails test:system` passes — needs a browser; if the local
  environment lacks one, it still runs in GitHub CI, so watch the PR
  checks and fix until green
- Changed form fields, routes, or layouts have their matching system
  tests and fixtures updated in the same change
```

**2. Global: a meta-rule in the user-level instruction file** (applies in every repo, so it works even before a repo has its own DoD section):

```markdown
- Before declaring work done or opening a PR, satisfy the repo's
  Definition of Done; if none is written, run the repo's CI gate
  (`bin/ci` or equivalent) green first
- After opening a PR, confirm its CI checks pass; fix and push until they do
```

**3. Phase ownership.** The WORK phase owns the gate — both halves of it:
- *Pre-PR*: run `bin/ci` and fix whatever it surfaces. The work phase has the context to fix failures; fixing them is part of finishing, not a separate task.
- *Post-PR*: drive the PR's CI checks green, covering everything the local environment cannot run (system tests without a browser, the no-`RAILS_MASTER_KEY` test environment).

The REVIEW phase is a correctness backstop for what a green build can't catch: tests asserting the wrong thing, traceability misses like a removed form field with a surviving system test.

**4. Deliberately not done: forcing system tests into the local gate.** `bin/rails test:system` stays commented out of `config/ci.rb`. A local gate that fails for everyone without a browser trains people to ignore the gate. Instead, the DoD names system tests as a separate item with the environment caveat and the post-PR fallback.

## Why This Matters

- **The hard gate already existed — it just fired too late.** GitHub CI blocks merge, so nothing broken lands on main, but catching failures post-PR means a red PR, context-switching, and a fix cycle that could have happened before opening it. The goal is shift-left: same gate, run at done-time.
- **An instruction-file DoD compounds; a plan-level DoD doesn't.** The DoD section is a soft gate, but the planning phase reads the instruction file, so it biases every future plan's Definition of Done. The full gate propagates automatically instead of being re-derived — and narrowed — plan by plan. That is exactly how "rubocop clean on touched files" happened: a hand-written DoD reconstructed a subset of a gate that was already scripted.
- **Local-green ≠ CI-green.** Environment-driven blind spots cut both ways: the dev environment lacked a browser (system tests never ran locally, so a stale `fill_in "Volume"` survived a form redesign), and CI lacked `RAILS_MASTER_KEY` (encryption tests passed locally and failed in CI). This is why the DoD needs a post-PR clause — "confirm the PR's checks pass" — and not just a pre-PR one.
- **A branch can go red by standing still.** Two of the five failure classes involved zero code: brakeman's `--ensure-latest` failed on a same-week release, and bundler-audit failed on six CVEs disclosed the same day. Gate results decay with time, so the gate must be run at done-time, never assumed from the last green run.
- **Gates rot when they aren't run.** The system-test suite had been red on main for ~2 months (a fixture too short to trigger the overflow layout) plus a latent uppercase-rendering assertion bug. Checks that no phase owns silently stop being checks.

## When to Apply

- Any agent-driven (or human) work cycle in a repo that has a CI pipeline — before declaring work done and before opening a PR.
- Highest value when:
  - The repo's agent instruction file has no `## Definition of Done` section yet — add one as part of the current work.
  - The local environment cannot run every CI check (no browser for system tests, missing services), so PR checks are the only place some failures surface.
  - CI's environment differs from local (secrets, credentials, `RAILS_MASTER_KEY`), making local-green an unreliable proxy.
  - The repo has security/audit checks that drift with time (brakeman `--ensure-latest`, bundler-audit advisory DB, importmap audit) — run the gate fresh even if nothing changed.
- When writing a plan's Definition of Done: reference the repo gate (`bin/ci` exits 0) rather than hand-listing a subset of its steps.

## Examples

**Before — plan-level DoD, hand-written and narrower than the repo gate:**

```markdown
Definition of Done:
- Unit tests pass
- Rubocop clean on touched files
```

Result: 219 tests green locally, PR #28 opened, 4 of 6 CI checks red — whole-tree lint offenses, brakeman version drift, six fresh CVEs, credential-dependent test failures, and a system test still filling in a form field the feature had removed.

**After — repo-level DoD that plans inherit:** see the `## Definition of Done` section in `CLAUDE.md` (quoted under Guidance above).

**The done-time sequence in practice:**

```bash
# Pre-PR (work phase, before declaring done)
bin/ci                         # setup, rubocop, bundler-audit,
                               # importmap audit, brakeman, rails test,
                               # seed replant — must exit 0

# Post-PR (work phase, for checks local env can't run)
gh pr checks 28 --watch        # includes system-test; fix and push until green
```

**Typical fixes the gate surfaces, by failure class:**

```bash
bin/rubocop -a                 # whole-tree style offenses
bundle update brakeman         # scanner version drift (--ensure-latest)
bundle update puma sqlite3 …   # targeted bumps for fresh CVE advisories
```

```ruby
# config/environments/test.rb — CI runs without RAILS_MASTER_KEY,
# so tests must not depend on decryptable credentials
config.active_record.encryption.primary_key = "test_primary_key"
config.active_record.encryption.deterministic_key = "test_deterministic_key"
config.active_record.encryption.key_derivation_salt = "test_derivation_salt"
```

```ruby
# System test asserting text rendered with text-transform: uppercase —
# assert case-insensitively, not against the raw attribute
assert_text(/#{Regexp.escape(@long.headline)}/i)
```

## Related

- `CLAUDE.md` → `## Definition of Done` — the encoded artifact this learning produced; the per-repo gate lives there.
- `bin/ci` + `config/ci.rb` — the local gate command and its canonical step list.
- `.github/workflows/ci.yml` — the remote mirror of the same gate; the checks PR #28 failed.
- PR #28 (merged) — the triggering incident: opened with 4 failing checks, merged after four fix commits.
- `docs/plans/2026-07-13-001-fix-gm-edition-flow-polish-plan.md` — the plan whose hand-written DoD was narrower than the repo gate.
- `docs/solutions/ui-bugs/newspaper-seeding-missing-per-newspaper-theme.md` — sibling learning from the same work cycle (different problem space).
