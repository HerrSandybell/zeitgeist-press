# Codebase Concerns

**Analysis Date:** 2026-07-05

## Test Coverage Gaps

**CommentsController — No unit tests:**
- Files: `app/controllers/comments_controller.rb`
- What's not tested: Comment creation, validation error handling, Turbo Stream responses
- Risk: Changes to error handling or Turbo Stream formatting could break silently
- Priority: Medium
- Mitigation: System tests in `test/system/comments_test.rb` cover end-to-end behavior; add `test/controllers/comments_controller_test.rb` for isolated unit coverage

**Comment model — Minimal test fixtures:**
- Files: `test/fixtures/comments.yml`, `test/models/comment_test.rb`
- What's not tested: Multiple comments on same edition, character interaction patterns, concurrent posts
- Risk: Edge cases in multi-comment scenarios could be missed
- Priority: Low
- Mitigation: Test fixtures are minimal but functional; system tests cover the multi-browser broadcast scenario

## Model Validation Concerns

**Implicit belongs_to validations — Not explicit in code:**
- Files: `app/models/comment.rb`, `app/models/edition.rb`
- Issue: Comment model relies on Rails's automatic validation for presence of `edition` and `character`; Edition relies on it for `newspaper`
- Risk: Implicit behavior is unclear and fragile if Rails version changes
- Priority: Low
- Fix approach: Add explicit `validates :edition, presence: true` and `validates :character, presence: true` to Comment; `validates :newspaper, presence: true` to Edition

**Character parameter validation — Trusts form input:**
- Files: `app/controllers/comments_controller.rb` (line 30), `app/models/comment.rb`
- Issue: `comment_params` permits `character_id` from user input; Comment model does not explicitly validate it exists
- Risk: Invalid character_id will fail on database foreign key, but error message may not be user-friendly
- Priority: Low
- Fix approach: Add `validates :character, presence: true` to Comment model and customize error message, or validate character_id in controller before save

## Database Schema Gaps

**Missing indices on frequently-sorted columns:**
- Files: `db/schema.rb`
- Issue: No index on `comments.created_at` or `stories.created_at`, though views sort/display by these
- Risk: Slow range queries on large comment/story sets; table scans on sort operations
- Capacity: Not yet a problem at current data volume (~15 stories, 6 comments)
- Priority: Medium (preventative)
- Fix approach: Add migrations:
  ```ruby
  add_index :comments, :created_at
  add_index :stories, :created_at
  ```

**No covering index for comment retrieval pattern:**
- Files: `app/views/editions/show.html.erb` (line 27)
- Issue: `@edition.comments.includes(:character).order(:created_at)` queries by edition_id + order by created_at
- Risk: Could be slow without a composite index
- Priority: Low (comments small enough for table scan at M1 scale)
- Fix approach: Add `add_index :comments, [:edition_id, :created_at]` if comment volume grows

## UI/Form Behavior Gaps

**Comment error messages concatenated into sentence:**
- Files: `app/controllers/comments_controller.rb` (line 15), `app/views/comments/create.turbo_stream.erb` (line 8)
- Issue: Multiple validation errors are joined with `.to_sentence`, producing awkward grammar
- Example: "Body can't be blank, body is too long" instead of separate messages
- Risk: Poor user experience if validation fails with multiple errors
- Priority: Low
- Fix approach: Update error rendering to display each error on its own line; refactor to use `turbo_stream.update("comment-errors") { render partial: "errors", locals: { errors: @comment.errors } }`

## JavaScript/Stimulus Concerns

**localStorage character selection — No validation on retrieval:**
- Files: `app/javascript/controllers/comment_thread_controller.js` (lines 8-12)
- Issue: `localStorage.getItem(STORAGE_KEY)` is set to select dropdown without validation that the value is a current character
- Risk: If a character is deleted from the database, user's stored selection will be invalid on form submission, causing foreign key error
- Priority: Low (characters unlikely to be deleted; would show as form error)
- Mitigation: Form submission validates character_id; graceful fallback is unselected dropdown
- Safe modification: Test character existence in controller before allowing form submission, or clear invalid selections in connect()

**Event listener lifecycle in overlay_frame_controller:**
- Files: `app/javascript/controllers/overlay_frame_controller.js`
- What's right: `closeOnEscape` is properly bound in connect() and removed in close()
- Potential issue: If frame never closes (e.g., user navigates away), listener remains attached
- Risk: Minor memory leak if user opens many overlays and leaves page open
- Priority: Very Low
- Mitigation: Stimulus automatically disconnects controllers on Turbo navigation; listener is cleaned up

## Architectural Constraints

**Single Newspaper + Single Edition model:**
- Files: Entire `app/models/` and `app/controllers/`
- Issue: Routes assume one newspaper per edition; data model supports multi-newspaper (seeds create only one)
- Risk: If future phases add multiple newspapers, refactoring will be needed
- Priority: Low (in scope planning; not a bug)
- Example: `newspapers/:newspaper_id/editions/:id` routing is correct, but seed only creates Pryce of Progress

**Turbo Stream broadcast without session isolation:**
- Files: `app/models/comment.rb` (lines 7–12)
- Issue: `broadcast_append_to [edition, :comments]` broadcasts to all users viewing the edition without session/user ID filtering
- Risk: Not a security issue for read-only app, but could be confusing if user expects personal filtering
- Priority: Very Low (no user accounts; broadcast is intentional)
- Note: This is the correct behavior for a newspaper archive where all readers see the same comments

## Performance Observations

**Story component body_halves memoization:**
- Files: `app/components/story_component.rb` (lines 9–16)
- Pattern: Memoization in component works fine for single render
- Risk: None (component instantiated per story, memoization scoped to component lifetime)

**Edition show controller — Multiple queries in load_stories:**
- Files: `app/controllers/editions_controller.rb` (lines 17–21)
- Pattern: Two separate queries (non-ads + ads) then concatenated
- Risk: Low — queries are simple and results are small
- Alternative: Could use single query with order clause, but current approach is readable

## Security Observations

**CSP policy — Properly restricted:**
- Files: `config/initializers/content_security_policy.rb`
- What's right: `default_src :self`, no `unsafe-inline`, nonce-based script-src for importmap
- Status: No concerns

**CSRF protection — Enabled by default:**
- Files: Default Rails behavior
- Status: No concerns (form_with includes CSRF token)

**Parameter filtering — Implemented:**
- Files: `config/initializers/filter_parameter_logging.rb`
- Status: Standard Rails protection active

## Fragile Areas

**Story overflow detection timing:**
- Files: `app/javascript/controllers/overflow_controller.js`
- Why fragile: Depends on `document.fonts.ready` and requestAnimationFrame timing
- Risk: If fonts load very slowly or browser has slow layout, "Continued" link may not appear immediately
- Safe modification: Add unit test that mocks fonts.ready; verify detection runs after fonts load
- Test coverage: `test/system/story_overflow_test.rb` covers end-to-end behavior

**Ordinalize on Edition.label:**
- Files: `app/models/edition.rb` (line 12)
- Why fragile: Calls `ordinalize` on `day` without nil check (though validations ensure it's present)
- Risk: Very low — day is required and validated in range 1..90
- Safe modification: Add comment documenting that day is always present due to validations

## Known Limitations

**No pagination on comments:**
- Files: `app/views/editions/show.html.erb` (line 27)
- Issue: All edition comments are loaded and rendered; no limit or pagination
- Risk: Edition with 1000+ comments could cause memory/rendering issues
- Capacity: Current seed has 6 comments; acceptable for M1
- Priority: Defer to M2+ (can add with pagination gem if needed)

**Temporary hardcoded constants:**
- Files: `app/javascript/controllers/comment_thread_controller.js` (line 3)
- Issue: `STORAGE_KEY = "zp_character_id"` is hardcoded; if changed, users' saved selections are lost
- Risk: Unlikely unless renaming feature; could be a concern if app evolves
- Priority: Very Low
- Mitigation: Document the key if user data persistence becomes important

## Dependencies at Risk

**No known vulnerable gems:**
- Status: CI runs `brakeman` and `bundler-audit`; no issues reported in recent commits
- Monitoring: Dependabot enabled (`.github/dependabot.yml`)
- Priority: N/A — preventative scanning in place

## Missing Critical Features

**No form of data persistence validation:**
- Issue: No tests verify that data written via Turbo Streams persists correctly across page reloads
- Files: System tests in `test/system/comments_test.rb` don't reload page after posting
- Risk: Could miss bugs where Turbo Stream renders but database save fails
- Priority: Medium
- Fix approach: Add system test that posts comment, reloads page, verifies comment still there

---

*Concerns audit: 2026-07-05*
