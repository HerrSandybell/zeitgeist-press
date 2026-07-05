# Testing Patterns

**Analysis Date:** 2026-07-05

## Test Framework

**Runner:**
- Minitest (built into Rails 8.1)
- Config: No separate config file; built-in Rails defaults
- Run all tests: `bin/rails test`
- Run specific file: `bin/rails test test/models/story_test.rb`
- Watch mode: Not configured (use file watcher or test runner IDE integration)

**Test Helpers:**
- `test/test_helper.rb` — bootstraps test environment
- Sets `Rails.env = "test"`, loads all fixtures globally via `fixtures :all`
- Enables parallelization with `parallelize(workers: :number_of_processors)`

**Assertion Library:**
- Minitest assertions (built-in): `assert`, `assert_equal`, `assert_not`, `assert_includes`, `assert_nil`, `assert_predicate`
- Capybara DSL for system tests: `visit`, `fill_in`, `click_button`, `assert_selector`, `assert_text`
- ViewComponent DSL for component tests: `render_inline`, `assert_selector`, `assert_no_selector`

## Test File Organization

**Location:**
- Unit tests (models): `test/models/`
- Controller tests: `test/controllers/`
- System tests (browser-driven): `test/system/`
- Component tests: `test/components/`
- Integration tests: `test/integration/`
- Fixtures (test data): `test/fixtures/`

**Naming:**
- Files: `[name]_test.rb`
- Classes: `[Name]Test` (inherits from appropriate base class)
- Examples: `test/models/story_test.rb` → `class StoryTest`, `test/controllers/editions_controller_test.rb` → `class EditionsControllerTest`

**Fixture Files:**
- Location: `test/fixtures/[model].yml` (plural model name)
- Files: `stories.yml`, `editions.yml`, `comments.yml`, `characters.yml`, `newspapers.yml`
- Each fixture gets a label (key in YAML): `one:`, `two:`, `orphan:`, `ad_one:`, etc.

## Test Structure

**Base Classes:**

| Test Type | Base Class | File Location | Example |
|-----------|-----------|----------------|---------|
| Model | `ActiveSupport::TestCase` | `test/models/*_test.rb` | `StoryTest` |
| Controller/Integration | `ActionDispatch::IntegrationTest` | `test/controllers/*_test.rb` | `EditionsControllerTest` |
| System/E2E | `ApplicationSystemTestCase` | `test/system/*_test.rb` | `CommentsTest` |
| Component | `ViewComponent::TestCase` | `test/components/*_test.rb` | `StoryComponentTest` |

**Suite Organization:**
```ruby
require "test_helper"

class StoryTest < ActiveSupport::TestCase
  test "story_type enum defines all four values" do
    assert_equal({ "major" => 0, "secondary" => 1, "tertiary" => 2, "advertisement" => 3 }, Story.story_types)
  end

  test "is valid without an edition" do
    assert_predicate stories(:orphan), :valid?
  end
end
```

**Setup Pattern:**

Model tests: Use fixtures loaded automatically via `fixtures :all`
```ruby
test "is invalid without headline" do
  story = stories(:one)
  story.headline = nil
  assert_not story.valid?
  assert_includes story.errors[:headline], "can't be blank"
end
```

System tests: Setup block visits the page under test
```ruby
class CommentsTest < ApplicationSystemTestCase
  setup do
    @edition   = editions(:one)
    @newspaper = @edition.newspaper
    visit newspaper_edition_path(@newspaper, @edition)
  end

  test "posting a comment appends it to the thread" do
    # Test runs with page already visited
  end
end
```

**Teardown Pattern:**
- Automatic: Rails rolls back database transactions after each test
- No explicit teardown blocks needed (Rails uses `ActiveRecord::Transactions` for isolation)

**Test Naming:**
- Use `test "..."` DSL (not `def test_...` method style)
- Names are descriptive and read like user stories
- Examples: `"story_type enum defines all four values"`, `"is invalid without headline"`, `"posting a comment appends it to the thread"`

## Assertion Patterns

**Model Validation Testing:**
```ruby
# Positive assertions
assert_predicate stories(:orphan), :valid?

# Negative assertions with error inspection
story.headline = nil
assert_not story.valid?
assert_includes story.errors[:headline], "can't be blank"
```

**Enum Testing:**
```ruby
test "season enum defines all four values" do
  assert_equal({ "spring" => 0, "summer" => 1, "autumn" => 2, "winter" => 3 }, Edition.seasons)
end

test "invalid season raises ArgumentError" do
  assert_raises(ArgumentError) { Edition.new(season: :invalid_season) }
end
```

**Scope Testing:**
```ruby
test "major scope returns only major stories" do
  assert_equal Story.where(story_type: :major).sort, Story.major.sort
  assert Story.major.all? { |s| s.major? }
end
```

**Controller/Integration Assertions:**
```ruby
test "show responds with 200" do
  get newspaper_edition_url(@newspaper, @edition)
  assert_response :success
end

test "show renders all non-advertisement stories" do
  get newspaper_edition_url(@newspaper, @edition)
  @edition.stories.where.not(story_type: :advertisement).each do |story|
    assert_includes response.body, story.headline
  end
end
```

**System Test Assertions:**
```ruby
# Selector assertions
assert_selector ".comment-bubble .comment-bubble__name", text: /#{Regexp.escape(characters(:harrow).name)}/i, wait: 5
assert_no_selector ".overlay-frame--open"

# Text assertions
assert_text @long.headline

# Field assertions
assert_field "comment[body]", with: ""
```

**Component Test Assertions:**
```ruby
test "renders headline and body" do
  story = stories(:one)
  render_inline(StoryComponent.new(story: story))

  assert_selector "article.story.story--major"
  assert_selector "h2.headline.headline--major", text: story.headline
  assert_selector ".story-body", text: story.body
end
```

## Fixtures and Test Data

**YAML Structure:**
```yaml
one:
  edition: one
  story_type: major
  headline: Chronicle Front Page Story
  body: The full text of the front page story.

orphan:
  story_type: major
  headline: An Orphaned Story
  body: This story has no edition yet.
```

**Access Pattern:**
- Reference fixtures via accessor methods: `stories(:one)`, `editions(:two)`, `characters(:harrow)`
- Returns a loaded model instance, not a hash
- Example: `@edition = editions(:one)` loads Edition fixture named "one"

**Fixture Location:**
- `test/fixtures/` directory
- File per model: `stories.yml`, `editions.yml`, `comments.yml`, etc.
- Naming conventions: `one`, `two`, `orphan`, `long_major`, `ad_one`, `ad_two`, etc.

**Lazy Initialization:**
- Use `begin...end` blocks in models to compute related data
- Example in `StoryComponent#body_halves`:
```ruby
def body_halves
  @body_halves ||= begin
    paragraphs = @story.body.split(/\n\n+/)
    midpoint   = (paragraphs.length / 2.0).ceil
    [
      paragraphs.first(midpoint).join("\n\n"),
      paragraphs.drop(midpoint).join("\n\n")
    ]
  end
end
```

## Mocking

**Framework:** Not formally used

**What NOT to Mock:**
- Models and their validations — test with real fixtures instead
- ActiveRecord scopes — test against real database state
- Views and components — use `render_inline` to test real rendering

**What to Test Real:**
- Database queries and scope chains (test against test database)
- Validations and enum behaviors
- Controller response handling (test with real fixtures and routes)

**Workarounds Without Mocking:**
- Use fixtures for all test data (no FactoryBot)
- Isolate tests via transaction rollback (Rails default)
- Update fixture data within test: `story.headline = nil; assert_not story.valid?`

**Example — No Mocking Needed:**
```ruby
# In StoryComponentTest
test "renders optional fields when present" do
  story = stories(:one)
  story.supertitle = "Dispatch from the Front"  # Modify fixture in-memory
  render_inline(StoryComponent.new(story: story))
  assert_selector ".story-supertitle", text: story.supertitle
end
```

## System Tests

**Framework:** Capybara + Selenium WebDriver

**Setup Example:**
```ruby
class CommentsTest < ApplicationSystemTestCase
  setup do
    @edition   = editions(:one)
    @newspaper = @edition.newspaper
    visit newspaper_edition_path(@newspaper, @edition)
  end
end
```

**Navigation:**
- `visit path_or_url` — load a page
- `click_button`, `click_link` — trigger actions
- `fill_in "selector_or_label", with: "value"` — fill form fields
- `select "option", from: "select_name"` — choose dropdown options

**Waiting & Assertions:**
- `wait: N` parameter waits up to N seconds for condition
- Example: `assert_selector ".comment-bubble", wait: 5`
- Default wait is Capybara's configured timeout (~5 seconds)

**Multi-Session Testing:**
```ruby
test "new comment is broadcast to a second browser session" do
  using_session(:viewer) do
    visit newspaper_edition_path(@newspaper, @edition)
  end

  using_session(:commenter) do
    visit newspaper_edition_path(@newspaper, @edition)
    fill_in "comment[body]", with: "I was there."
    click_button "Post Comment"
  end

  using_session(:viewer) do
    assert_selector ".comment-bubble", text: "I was there.", wait: 10
  end
end
```

**Scoping:**
- `within "selector" do ... end` — scope actions and assertions to a block
- Example: `within "article[data-story-id='#{@long.id}']" do ... end`

**Browser Automation:**
- `find("selector").click` — find and click a specific element
- `page.execute_script("...")` — run arbitrary JavaScript
- `send_keys(:escape)` — send keyboard events

## Component Tests

**Framework:** ViewComponent::TestCase

**Render Pattern:**
```ruby
test "renders headline and body" do
  story = stories(:one)
  render_inline(StoryComponent.new(story: story))

  assert_selector "h2.headline", text: story.headline
end
```

**HTML Inspection:**
```ruby
test "quote is rendered inside story-body between body paragraphs" do
  story = stories(:one)
  story.body = "First paragraph.\n\nSecond paragraph.\n\nThird paragraph."
  story.quote = "A pithy remark."

  render_inline(StoryComponent.new(story: story))

  html = page.native.inner_html
  first_pos = html.index('First paragraph')
  quote_pos = html.index('A pithy remark')
  third_pos = html.index('Third paragraph')

  assert first_pos < quote_pos
  assert quote_pos < third_pos
end
```

**Fixture Access:**
- Components receive fixtures the same way models do: `stories(:one)`
- Pass to component constructor: `StoryComponent.new(story: story)`

## Controller Tests

**Base Class:** `ActionDispatch::IntegrationTest`

**HTTP Method Pattern:**
```ruby
test "show responds with 200" do
  get newspaper_edition_url(@newspaper, @edition)
  assert_response :success
end
```

**Setup:**
```ruby
setup do
  @edition = editions(:one)
  @newspaper = @edition.newspaper
end
```

**Request Methods:**
- `get(path)` — GET request
- `post(path, params: { ... })` — POST with params
- `patch(path)` — PATCH request
- `delete(path)` — DELETE request

**Assertions:**
- `assert_response :success` or `assert_response 200`
- `assert_response :not_found` or `assert_response 404`
- `assert_includes response.body, "text"` — check response contains text
- `assert_select ".css-selector", text: "..."` — CSS selector assertions

**Example:**
```ruby
test "show caps advertisements at four" do
  get newspaper_edition_url(@newspaper, @edition)

  assert_includes response.body, stories(:ad_one).headline
  assert_includes response.body, stories(:ad_two).headline
  assert_includes response.body, stories(:ad_three).headline
  assert_includes response.body, stories(:ad_four).headline
  assert_not_includes response.body, stories(:ad_five).headline
end
```

## Test Coverage

**Requirements:** None enforced

**Current State:**
- 17 test files covering models, controllers, components, and system flows
- Comprehensive coverage of validation, scopes, and user interactions
- No SimpleCov or coverage tools configured

**To Add Coverage Reporting:**
- Add `gem "simplecov"` to Gemfile (test group)
- Create `test/simplecov_helper.rb` with SimpleCov config
- Require in `test/test_helper.rb` before Rails loads

## Running Tests

**All Tests:**
```bash
bin/rails test
```

**Specific Test File:**
```bash
bin/rails test test/models/story_test.rb
```

**Specific Test:**
```bash
bin/rails test test/models/story_test.rb -n "story_type enum"
```

**System Tests Only:**
```bash
bin/rails test:system
```

**With Verbose Output:**
```bash
bin/rails test --verbose
```

**Parallel Execution:**
- Enabled by default in `test/test_helper.rb`: `parallelize(workers: :number_of_processors)`
- Tests run in separate processes with transaction isolation

## Database Setup

**Test Database:**
- SQLite in-memory database by default (configured in `config/database.yml` for test env)
- Migrations run automatically before tests
- Each test runs in a transaction that is rolled back afterward
- No explicit setup/teardown needed for database state

---

*Testing analysis: 2026-07-05*
