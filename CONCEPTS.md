# Concepts

Shared domain vocabulary for this project — entities, named processes, and status concepts with project-specific meaning. Seeded with core domain vocabulary, then accretes as ce-compound and ce-compound-refresh process learnings; direct edits are fine. Glossary only, not a spec or catch-all.

## Relationships

- A Newspaper owns many Editions; an Edition owns many Stories (and reader comments).
- A Newspaper is paired with exactly one Voice and one Theme, both keyed by its slug. The two are independent: giving a paper a Voice does not give it a Theme.

## Publishing model

### Newspaper
A publication that issues Editions in its own editorial Voice and renders them in its own visual Theme. Each Newspaper has a slug derived from its name that links it to both.

### Edition
A single dated issue of a Newspaper, identified by its in-world date (year, season, day) and its volume and issue number. An Edition owns its Stories and reader comments; it is generated as a draft and later published, and is visible to readers only once published.

### Story
One article or advertisement on an Edition's front page, carrying a Story type that fixes where it sits in the layout.

### Story type
The kind of a Story — major, secondary, tertiary, or advertisement — which determines its slot and prominence on the Front page. A front page holds one of each article type plus a bounded number of advertisements.

### Front page
The fixed-slot grid of an Edition's Stories. Its structure is supplied per-Newspaper by that paper's Theme; a Story that overflows its slot is truncated and offers a "continued on page" link into the full cutout.

## Voice and Theme (per-newspaper)

### Voice
The editorial persona a Newspaper writes in — its politics, tone, and house style — used to generate that paper's Stories and comments. A Newspaper's Voice makes it *generatable*, and is separate from and independent of its Theme.

### Theme
The visual front-page layout a Newspaper renders in — its grid dimensions and per-Story-type slot spans. A Newspaper's Theme makes it *renderable*. It is independent of the paper's Voice: a paper can have a Voice but no Theme, in which case its front page falls back to a broken default rather than failing loudly.

## Campaign continuity

### Campaign phase
The stage of the tabletop campaign's timeline that an Edition falls in, derived from the Edition's in-world date (and optionally overridden by the author). The phase governs which Reserved Terms may appear in print.

### Reserved Terms ledger
The phase-gated list of names and facts that must not yet appear in a published Edition because the campaign has not revealed them at that point in its timeline. Enforced against an Edition's generated text before it can be published.
*Avoid:* spoiler wall (informal name for the same gate)
