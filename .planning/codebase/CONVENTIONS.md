# Coding Conventions

**Analysis Date:** 2026-07-05

## Naming Patterns

**Files:**
- `snake_case` for all filenames: `story_component.rb`, `overflow_controller.js`, `editions_controller.rb`
- Test files: `[name]_test.rb` (e.g., `story_test.rb`, `editions_controller_test.rb`)
- Fixtures: `[plural_model_name].yml` (e.g., `stories.yml`, `editions.yml`)
- Components: `[singular]_component.rb` (e.g., `story_component.rb`)

**Classes and Constants:**
- `CamelCase` for all class names
- Models: singular (e.g., `Story`, `Edition`, `Comment`)
- Controllers: plural + `Controller` (e.g., `EditionsController`, `CommentsController`)
- Components: singular + `Component` (e.g., `StoryComponent`, `NavbarComponent`)
- Test classes: match the class being tested + `Test` (e.g., `StoryTest`, `EditionsControllerTest`, `StoryComponentTest`)

**Functions and Methods:**
- `snake_case` for all method names
- No `is_` or `get_` prefixes — use descriptive names directly
- Examples: `label`, `continued_page`, `detect_overflow`, `change`

**Variables:**
- `snake_case` for local variables and instance variables
- Private method helpers prefixed with underscores in conceptual naming (but Ruby doesn't enforce visibility at the language level; use `private` keyword)
- Example: `@edition`, `@stories`, `body_halves`, `overflows_vertically`

**Enums:**
- `snake_case` enum name in model definition: `enum :story_type`
- `snake_case` enum values in definition: `{ major: 0, secondary: 1, tertiary: 2, advertisement: 3 }`

**IDs and Foreign Keys:**
- `[model]_id` for foreign key columns in database and params: `edition_id`, `newspaper_id`, `character_id`
- HTML data attributes: `data-story-id`, `data-controller`, `data-overflow-target`

## Code Style

**Formatting:**
- RuboCop with `rubocop-rails-omakase` ruleset (Basecamp's opinionated defaults)
- Config: `.rubocop.yml` (inherits gem config directly, minimal overrides)
- Linter enforces spacing, line length, and idiomatic Ruby patterns
- No custom configuration — use Omakase conventions as-is

**Linting:**
- Run via `bin/rubocop` or `bundle exec rubocop`
- All Ruby files in `app/` and `config/` are checked
- Fixtures in `test/fixtures/` are excluded from linting

**Ruby Style Notes:**
- Use modern Ruby 3.3+ syntax (safe navigation operator `&.`, numbered parameters, etc.)
- Prefer readability over cleverness
- No unnecessary abbreviations in variable names
- Use method chaining where it improves clarity (e.g., `Edition.includes(:newspaper).find(...)`)

**JavaScript Style:**
- Stimulus controllers use standard ESM imports: `import { Controller } from "@hotwired/stimulus"`
- Arrow functions for callbacks and event handlers
- Descriptive variable names even in small controllers
- Comments explain *why*, not *what* — see `app/javascript/controllers/overflow_controller.js` for the pattern

## Import Organization

**Ruby Files:**
1. Standard library requires
2. Rails requires
3. Gem requires
4. Local app requires (models, controllers, components)

**JavaScript/Stimulus:**
1. Hotwire/third-party imports: `import { Controller } from "@hotwired/stimulus"`
2. No internal imports (Stimulus controllers are self-contained)

**Path Aliases:**
- Rails autoloads `app/` by default — no explicit path aliases needed
- Controllers: `app/controllers/`
- Models: `app/models/`
- Components: `app/components/`
- Stimulus: `app/javascript/controllers/`

## Error Handling

**Patterns:**
- Use Rails built-in validations for data integrity — no custom error classes
- Model validations: `validates :field, presence: true` and `validates :day, numericality: { in: 1..90 }`
- Controller response handling via `respond_to` blocks (see `CommentsController#create`)
- No custom rescue middleware — Rails error pages in development, default error handling in production
- Invalid enum values raise `ArgumentError` (built-in behavior)

**Validation Example:**
```ruby
# app/models/edition.rb
validates :year, :season, :day, :volume, :issue_number, presence: true
validates :day, numericality: { in: 1..90 }
```

**Error Display in Views:**
- Use `@comment.errors.full_messages.to_sentence` to render validation errors
- Example in `CommentsController`: `turbo_stream.update("comment-errors", @comment.errors.full_messages.to_sentence)`

## Logging

**Framework:** Default Rails logger (`Rails.logger`)

**Patterns:**
- No custom log formatting configured
- Standard Rails request/response logging in production
- Use `Rails.logger.info`, `Rails.logger.warn`, `Rails.logger.error` for explicit logging (rare)
- Debug output via `debug` gem in development (`.byebug_history` excluded from git)

## Comments

**When to Comment:**
- Comment **why**, never **what** — the code should express the what clearly
- Example of good comment: `app/javascript/controllers/overflow_controller.js` explains why fonts.ready and rAF are needed (browser layout guarantees), not what `scrollHeight > clientHeight` does

**JSDoc/TSDoc:**
- Not used in this codebase (Stimulus controllers are simple)
- Keep comments concise and focused on intent

**Model/Controller Comments:**
- Rare — models and controllers are kept thin and self-documenting
- If needed, explain business logic or non-obvious Rails behavior

## Function Design

**Size:**
- Keep methods short and focused (most methods 1–10 lines)
- Example: `continued_page` in `Story` model is 2 lines; `label` in `Edition` is 1 line

**Parameters:**
- Prefer implicit `self` references over parameter passing for instance data
- Use keyword arguments in components: `def initialize(story:)` (see `StoryComponent`)

**Return Values:**
- Explicit `return` not required in Ruby (implicit last value)
- Use nil-coalescing operator or methods like `||` for defaults
- Example: `(position || 0) + 1` in `Story#continued_page`

**Example Pattern:**
```ruby
# app/models/story.rb
def continued_page
  (position || 0) + 1
end
```

## Module Design

**Exports:**
- Rails convention: models, controllers, and components are autoloaded
- No explicit `module` wrappers for organization — use Rails directory structure

**Barrel Files:**
- `app/javascript/controllers/index.js` registers all Stimulus controllers via `eagerLoadControllersFrom('controllers', application)`
- No equivalent in Ruby — Rails autoloads by directory convention

**Patterns:**
- Thin models with inline validations and enums
- Thin controllers with private helper methods (see `EditionsController#load_stories`)
- No service objects, decorators, or presenters in use
- ViewComponent for UI logic separation (see `StoryComponent`)

**Example — Thin Controller:**
```ruby
# app/controllers/editions_controller.rb
def show
  @edition = Edition.includes(:newspaper).find(params[:id])
  load_stories
  @characters = Character.order(:name)
end

private

def load_stories
  non_ads  = @edition.stories.where.not(story_type: :advertisement).order(:story_type, :position)
  ads      = @edition.stories.advertisement.order(:position).limit(4)
  @stories = non_ads + ads
end
```

## Stimulus Controllers

**Naming:** `[name]_controller.js` in `app/javascript/controllers/`

**Pattern:**
```javascript
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["link"]
  
  connect() {
    // Runs when element enters the DOM
  }
  
  methodName() {
    // Action method
  }
}
```

**Targets and Actions:**
- Define targets via `static targets = [...]`
- Access via `this.linkTarget` or `this.hasLinkTarget`
- Bind actions in HTML: `data-action="click->overflow#detectOverflow"`
- Example: `app/javascript/controllers/overflow_controller.js`

---

*Convention analysis: 2026-07-05*
