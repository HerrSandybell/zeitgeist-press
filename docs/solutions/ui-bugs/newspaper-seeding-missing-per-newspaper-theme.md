---
title: Newspaper seeding does not create a per-newspaper layout theme
date: 2026-07-13
category: ui-bugs
module: front-page-theming
problem_type: ui_bug
component: rails_view
symptoms:
  - "Headline words clipped against the column edge (BEFORE to BEFOR, CROWN to CROW)"
  - "Pull-quote stranded in the rightmost column instead of reading mid-story"
  - "Front page broken for any newspaper with no matching theme stylesheet"
root_cause: incomplete_setup
resolution_type: code_fix
severity: high
related_components:
  - rails_model
tags: [css-grid, per-newspaper-theme, headline-overflow, data-newspaper, front-page-layout, seed-data]
---

# Newspaper seeding does not create a per-newspaper layout theme

## Problem

A newly seeded newspaper, the **Flint Tribune**, rendered a broken front page: its major headline was visibly clipped mid-word, dropping the last letter of long words (e.g. `THE IRON GIANT FALLS BEFORE THE CROWN` rendered as `...BEFOR ... CROW`).

The root cause was a decoupling in the architecture. Front-page layout is driven entirely by **per-newspaper theme stylesheets** keyed on the `[data-newspaper="<slug>"]` selector. The `<body data-newspaper="...">` attribute is set from `@edition.newspaper.slug` in `app/views/layouts/application.html.erb`, and `Newspaper#slug` is `name.parameterize`.

Newspapers, however, are seeded from voice files:

```ruby
# app/models/newspaper.rb
def self.sync_from_voice_files!
  existing = all.index_by(&:slug)

  VOICE_ROOT.glob("*.md").sort.each do |path|
    slug = path.basename(".md").to_s
    next if existing.key?(slug)

    create!(name: humanize_slug(slug))
  end
end
```

A voice file (`app/prompts/voices/flint-tribune.md`) makes a paper **generatable** — the LLM has a voice to write in — but it does **not** create a layout theme. There was no `app/assets/stylesheets/themes/flint_tribune.css` and no matching `@import` in `application.css`, so no `[data-newspaper="flint-tribune"]` rules existed at all.

## Symptoms

- Flint Tribune major headline clipped its final characters on the front page (`CROWN` → `CROW`, `BEFORE` → `BEFOR`).
- Only the Flint Tribune was affected; existing papers (e.g. Pryce of Progress) rendered correctly.
- The story body text also rendered in an oddly narrow column.

The tell: everything wrong pointed at a story cell that was far too narrow — roughly a quarter of the expected width.

## What Didn't Work

**Attempt 1 — bespoke narrow-broadsheet layout.** The first fix gave Flint its own distinct design: major story spanning 8 of 12 columns with a **2-column** body, and secondary/tertiary stories in a right rail. This stopped the headline clipping — the column was now wide enough for the words. But it introduced a new defect: the story's **pull-quote stranded in the far-right column** instead of reading mid-story.

The reason is deterministic. `StoryComponent` splits the body paragraphs into halves (`body_halves`) and injects a `<blockquote class="story-quote">` at the midpoint. The body then flows through CSS multi-columns with `column-fill: auto`, and the quote carries `break-inside: avoid`:

```css
/* components/story.css */
.story-body blockquote { break-inside: avoid; }
```

With a **2-column** body, the content midpoint lands in the second (last) column, and `break-inside: avoid` shoves the whole quote there — so it reads "at the end" rather than mid-story.

**Attempt 2 — bump Flint's major body to 3 columns.** Increasing the bespoke layout's major body to 3 columns improved quote placement but, combined with the still-custom column widths, quote placement was **not reliably mid-story**. It was better, not correct.

The lesson from both attempts: the working papers already encode a known-good relationship between column count and quote placement. Reinventing that relationship from scratch was the mistake.

## Solution

Two changes: reuse the proven layout, and add a universal safety net.

**(a) Give Flint the known-good layout.** Rather than invent a layout, created `app/assets/stylesheets/themes/flint_tribune.css` mirroring `pryce_of_progress.css` **exactly** — full-width major (`span 12`) with a **3-column** body — and registered it in `application.css`.

Before — Flint had no theme, so it fell back to the base grid:

```css
/* base/tokens.css — the fallback Flint was landing on */
:root { --grid-columns: 4; }

/* base/grid.css */
.front-page-grid {
  grid-template-columns: repeat(var(--grid-columns), 1fr);
}
```

With 4 columns and no `.story--major` override, the major story spanned 1 of 4 columns (~25% width). A `3rem` headline (`.headline--major { font-size: 3rem }`) cannot fit a long word in a ~25%-wide column, and `.story { overflow: hidden }` — the same clip that powers the "Continued on page N" overflow effect — sheared the overflowing characters off.

After — `themes/flint_tribune.css`:

```css
[data-newspaper="flint-tribune"] {
  --grid-row-unit:    20rem;
  --grid-columns:     12;
  --page-width:       1100px;
}

[data-newspaper="flint-tribune"] .story--major {
  grid-column: span 12;
  grid-row: span 2;
}

[data-newspaper="flint-tribune"] .story--major .story-body {
  column-count: 3;
  column-fill: auto;
  column-gap: var(--column-gap);
  column-rule: var(--rule-width) solid var(--color-rule);
}
```

And registered in the Propshaft manifest:

```css
/* application.css */
@import "themes/pryce_of_progress.css";
@import "themes/flint_tribune.css";   /* added */
```

**Design decision:** distinct per-paper layouts are a later effort. For now Flint reuses Pryce's layout verbatim, kept as its **own file** so that diverging later is a local edit rather than untangling a shared rule.

**(b) Add a universal safety net.** So that any *future* themeless paper degrades gracefully instead of shearing text, added one rule in `components/story_overlay.css`:

```css
.headline {
  text-transform: uppercase;
  /* Wrap an over-long word rather than clipping it against the column edge —
   * a safety net for papers whose column is narrower than a headline word. */
  overflow-wrap: break-word;
}
```

## Why This Works

**Full width fixes the clip.** At `span 12` the major story occupies the full 1100px page, so the `3rem` headline has room for its longest word. Nothing overflows, so `.story { overflow: hidden }` has nothing to clip.

**3 columns fixes the pull-quote — deterministically.** Quote placement is a pure function of the body's column count, because the quote sits at the content midpoint and carries `break-inside: avoid`:

- **2-column** body → midpoint falls in the last (right) column → quote is pushed to the end.
- **3-column** body → the midpoint gives the quote a **middle** column, so it reads mid-story as intended.

By copying Pryce's 3-column major body exactly, Flint inherits Pryce's already-correct quote placement. The Pryce overflow-gradient offset (`.story--major.story--overflows::after { left: 66% }`) is copied too, keeping the "Continued" fade aligned to the third column.

**The safety net changes the failure mode, not the layout.** `overflow-wrap: break-word` means the next themeless paper will *wrap* an over-long headline word onto a second line — degraded but readable — instead of clipping it against the column edge. It does not give that paper a real layout; a 1-of-4-column front page is still wrong, just no longer character-shearing.

## Prevention

**A newspaper needs two coupled things, and seeding only creates one.**

1. A voice file at `app/prompts/voices/<slug>.md` — makes the paper *generatable*. `sync_from_voice_files!` creates a `Newspaper` row from this.
2. A theme stylesheet at `app/assets/stylesheets/themes/<filename>.css` with `[data-newspaper="<slug>"]` rules **and** a matching `@import` in `application.css` — makes the paper *renderable*.

These are decoupled. Seeding a paper does **not** create its theme. **When you add a paper, add its theme.** The `overflow-wrap: break-word` net makes a themeless paper degrade gracefully; it is a safety net, not a substitute for a real layout.

**Mind the slug → filename convention.** Three related-but-distinct strings:

| Thing | Value |
|-------|-------|
| Newspaper name | `Flint Tribune` |
| Slug (`name.parameterize`) | `flint-tribune` (hyphen) |
| Theme filename | `flint_tribune.css` (underscore) |
| CSS selector | `[data-newspaper="flint-tribune"]` (hyphen) |

The selector and the voice filename use the hyphenated slug; the stylesheet file uses underscores. Get either wrong and the theme silently never applies.

**Add a guard so a new paper can't ship a broken front page.** A themeless paper fails silently — it renders, just wrongly. Assert the coupling with a test that globs the voice files and requires a matching theme stylesheet plus its `@import`:

```ruby
# test/integration/newspaper_theme_coverage_test.rb
require "test_helper"

class NewspaperThemeCoverageTest < ActiveSupport::TestCase
  VOICES  = Rails.root.join("app/prompts/voices")
  THEMES  = Rails.root.join("app/assets/stylesheets/themes")
  MANIFEST = Rails.root.join("app/assets/stylesheets/application.css")

  test "every voiced newspaper has a layout theme and an @import" do
    manifest = MANIFEST.read

    VOICES.glob("*.md").each do |voice|
      slug     = voice.basename(".md").to_s          # "flint-tribune"
      filename = "#{slug.tr('-', '_')}.css"          # "flint_tribune.css"
      theme    = THEMES.join(filename)

      assert theme.exist?,
        "Newspaper '#{slug}' has a voice file but no theme #{filename}"
      assert_includes theme.read, %([data-newspaper="#{slug}"]),
        "#{filename} is missing its [data-newspaper=\"#{slug}\"] selector"
      assert_includes manifest, %(@import "themes/#{filename}";),
        "application.css does not @import themes/#{filename}"
    end
  end
end
```

This turns a silent visual regression into a failing test the moment a paper is seeded without a theme.

## Related Issues

- The design-system work that established the `[data-newspaper]` theming contract and the token layer this bug falls back to: `docs/superpowers/plans/2026-05-10-design-system-foundation.md`.
- The front-page CSS-grid layout contract (per-story-type spans, the overflow/"Continued" clip): `docs/superpowers/plans/2026-05-11-edition-front-page-layout.md`.
- The GM edition-flow work that seeded Flint Tribune from voice files, where this gap surfaced: `docs/plans/2026-07-13-001-fix-gm-edition-flow-polish-plan.md`.
- Reference implementation to mirror when adding a paper: `app/assets/stylesheets/themes/pryce_of_progress.css`.
