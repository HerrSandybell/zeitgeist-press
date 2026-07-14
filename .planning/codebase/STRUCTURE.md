# Codebase Structure

**Analysis Date:** 2026-07-05

## Directory Layout

```
zeitgeist-press/
├── app/
│   ├── components/          # ViewComponent view components
│   ├── controllers/         # Rails controllers (MVC routing)
│   ├── javascript/          # Client-side JS (Stimulus controllers, Alpine.js)
│   ├── models/              # ActiveRecord models (business logic, relationships)
│   ├── views/               # ERB templates (page layouts, partials)
│   ├── assets/              # CSS stylesheets (design tokens, component styles)
│   ├── helpers/             # View helpers (minimal use)
│   ├── jobs/                # Background jobs (currently empty)
│   └── mailers/             # Mailers (currently empty)
├── config/
│   ├── environments/        # Environment-specific settings (dev, test, prod)
│   ├── initializers/        # Rails initializers
│   ├── locales/             # I18n translation files
│   ├── routes.rb            # HTTP routing (entry points)
│   ├── application.rb       # Rails app config
│   ├── database.yml         # Database config (SQLite)
│   ├── importmap.rb         # JavaScript module imports
│   ├── cable.yml            # Action Cable (Solid Cable config)
│   ├── queue.yml            # Solid Queue config
│   ├── cache.yml            # Solid Cache config
│   ├── puma.rb              # Puma server config
│   └── deploy.yml           # Kamal deployment config
├── db/
│   ├── migrate/             # Database migrations
│   ├── seeds.rb             # Seed data (newspapers, editions, stories, characters)
│   └── schema.rb            # Current DB schema (auto-generated)
├── test/
│   ├── models/              # Model tests (Minitest)
│   ├── controllers/         # Controller tests
│   ├── components/          # Component tests
│   ├── system/              # System/integration tests (Capybara)
│   ├── fixtures/            # YAML test fixtures
│   ├── test_helper.rb       # Test configuration
│   └── application_system_test_case.rb
├── lib/
│   └── tasks/               # Rake tasks (custom tasks)
├── public/                  # Static files (favicon, icons)
├── storage/                 # SQLite databases (committed for dev, generated in prod)
├── vendor/
│   └── javascript/          # Bundled JS (importmap pin sources)
├── docs/                    # Project documentation
├── .github/                 # GitHub Actions CI config
├── .claude/                 # Claude-specific config (hooks, worktrees)
├── .planning/               # GSD planning documents (phases, todos, codebase maps)
├── .vscode/                 # VS Code settings
├── bin/                     # Binstubs (bin/rails, bin/dev, bin/ci, etc.)
├── script/                  # Utility scripts
├── Gemfile                  # Ruby gem dependencies
├── Gemfile.lock             # Locked gem versions
├── Dockerfile               # Container image (multi-stage)
├── .dockerignore             # Docker build ignores
├── package.json             # Node.js metadata (Playwright for testing)
├── playwright.config.ts     # E2E test config (not currently used)
├── README.md                # Project overview
├── Rakefile                 # Rake task entry point
├── config.ru                # Rack app entry point (for servers)
└── CLAUDE.md                # Project-specific instructions for Claude
```

## Directory Purposes

**app/components/:**
- Purpose: Encapsulated, testable view components (ViewComponent gem)
- Contains: Ruby view component classes + corresponding .html.erb templates
- Key files:
  - `story_component.rb` — renders story card with two-column layout
  - `navbar_component.rb` — navigation bar with theme switcher
  - `footer_component.rb` — page footer
  - `select_menu_component.rb` — reusable dropdown menu

**app/controllers/:**
- Purpose: HTTP request routing and action logic
- Contains: Rails controller classes inheriting from `ApplicationController`
- Key files:
  - `editions_controller.rb` — main entry point (`show_current`, `show`)
  - `stories_controller.rb` — story overlay (full story display)
  - `comments_controller.rb` — comment creation and Turbo Stream responses
  - `newspapers_controller.rb` — newspaper listing
  - `themes_controller.rb` — session-based theme preference
  - `application_controller.rb` — base controller (browser version enforcement, importmap caching)

**app/models/:**
- Purpose: Business logic, relationships, validations
- Contains: ActiveRecord model classes
- Key files:
  - `newspaper.rb` — top-level publication entity; `has_many :editions`
  - `edition.rb` — newspaper issue; `has_many :stories`, `has_many :comments`; enum `:season`
  - `story.rb` — article or advertisement; enum `:story_type` (major/secondary/tertiary/advertisement)
  - `comment.rb` — reader comment; broadcasts via `after_create_commit` hook
  - `character.rb` — persona posting comments; `has_many :comments`
  - `application_record.rb` — base ActiveRecord class

**app/views/:**
- Purpose: ERB view templates (rendered by controllers)
- Structure:
  - `editions/show.html.erb` — main edition display (masthead, stories, comments, overlay frame)
  - `editions/_masthead.html.erb` — newspaper header partial
  - `stories/show_full.html.erb` — full story (rendered in Turbo Frame overlay)
  - `comments/_comment.html.erb` — single comment (rendered by Turbo Stream)
  - `comments/create.turbo_stream.erb` — Turbo Stream response (comment success/error)
  - `layouts/application.html.erb` — page skeleton (Turbo Drive target)
  - `newspapers/index.html.erb` — newspaper listing page

**app/javascript/:**
- Purpose: Client-side JavaScript and interactivity
- Structure:
  - `application.js` — entry point (imports Turbo, Stimulus, Alpine)
  - `controllers/` — Stimulus controller classes (one file per controller behavior)
    - `overlay_frame_controller.js` — manages story overlay backdrop and ESC key
    - `comment_thread_controller.js` — comment form character selection (localStorage)
    - `theme_switcher_controller.js` — theme toggle (if used)
    - `overflow_controller.js` — story text overflow detection (if used)
    - Others (hello_controller, etc. — likely boilerplate)
  - `controllers/index.js` — Stimulus auto-loader

**app/assets/stylesheets/:**
- Purpose: CSS styling organized by concern
- Structure:
  - `application.css` — main import manifest
  - `base/`
    - `tokens.css` — design tokens (colors, fonts, spacing) — **Semantic Tokens layer**
    - `layout.css` — page layout (flexbox, grid)
    - `typography.css` — font families, sizes, line heights
    - `grid.css` — CSS Grid definitions
  - `components/`
    - `story.css` — story card styling
    - `comments.css` — comment section and form
    - `masthead.css` — newspaper header
    - `navbar.css` — navigation bar
    - `footer.css` — footer
    - `story_overlay.css` — modal backdrop and frame
  - `themes/`
    - `broadsheet.css` — theme variant (primary theme)
    - `pryce_of_progress.css` — theme variant
    - `yellow_sheets.css` — theme variant
    - Applied via `body[data-theme="..."]` selector in `application.html.erb`

**config/:**
- Purpose: Application configuration
- Key files:
  - `routes.rb` — HTTP routing; RESTful resources for newspapers/editions/stories/comments
  - `application.rb` — Rails app class; gem loading; autoload config
  - `database.yml` — SQLite database paths (3 databases: primary, cache, queue, cable)
  - `importmap.rb` — JavaScript module pins (Turbo, Stimulus, Alpine via Importmap)
  - `puma.rb` — Puma server config (3 threads default; Solid Queue in Puma via plugin)
  - `cable.yml` — Action Cable (Solid Cable for WebSocket persistence)
  - `queue.yml` — Solid Queue (1 dispatcher, 3 workers)
  - `cache.yml` — Solid Cache (in-process in dev, database-backed in prod)
  - `deploy.yml` — Kamal deployment orchestration (Docker, environment vars, secrets)
  - `environments/` — environment-specific overrides (dev.rb, test.rb, production.rb)
  - `initializers/` — Rails initializers (loaded on boot)

**db/:**
- Purpose: Database schema and data management
- Key files:
  - `schema.rb` — current database schema (auto-generated from migrations; **commit this**)
  - `seeds.rb` — seed data initialization (newspapers, editions, stories, characters)
  - `migrate/` — database migrations (one file per schema change)

**test/:**
- Purpose: Test suite (Minitest + Capybara for system tests)
- Structure:
  - `models/` — model unit tests (validations, associations, business logic)
  - `controllers/` — controller action tests (routing, response status)
  - `components/` — ViewComponent tests (rendering, output)
  - `system/` — integration tests (full page workflows, Capybara)
  - `fixtures/` — YAML test data (automatically loaded by Rails test framework)
  - `test_helper.rb` — test configuration (parallel workers, fixtures)
- Patterns: Minitest DSL (no RSpec); fixtures for data; no FactoryBot

**lib/:**
- Purpose: Application-specific library code
- Contains:
  - `tasks/` — custom Rake tasks (if any)

**public/:**
- Purpose: Static files served directly by web server
- Contains: Favicon, Apple touch icon, SVG icon (icon.png, icon.svg)

**storage/:**
- Purpose: SQLite database files
- Contains:
  - `production.sqlite3` — primary application data
  - `production_cache.sqlite3` — Solid Cache store (in-process cache table data)
  - `production_queue.sqlite3` — Solid Queue job storage
  - `production_cable.sqlite3` — Solid Cable pub/sub storage

## Key File Locations

**Entry Points:**
- `config/routes.rb` — HTTP routing (root path maps to `editions#show_current`)
- `config/application.rb` — Rails app initialization
- `bin/dev` — local development launcher (runs Puma + asset compilation + importmap watch)
- `bin/rails` — Rails command-line interface

**Configuration:**
- `.env` (if present) — environment variables (**NEVER READ**, contains secrets)
- `config/credentials.yml.enc` — encrypted credentials (decrypted with `config/master.key`)
- `config/database.yml` — database connection strings
- `config/importmap.rb` — JavaScript module manifest

**Core Logic:**
- `app/models/edition.rb` — Edition model (primary business entity)
- `app/controllers/editions_controller.rb` — Edition controller (main request handler)
- `app/views/editions/show.html.erb` — Main page layout
- `app/components/story_component.rb` — Story rendering component

**Testing:**
- `test/test_helper.rb` — test framework configuration
- `test/fixtures/` — YAML test data
- `test/system/` — system/integration tests (Capybara + Selenium)

**Design:**
- `app/assets/stylesheets/base/tokens.css` — design tokens (colors, typography, spacing)
- `app/assets/stylesheets/themes/` — theme variants applied via `body[data-theme]` CSS selector

**Deployment:**
- `Dockerfile` — container image definition (multi-stage build)
- `config/deploy.yml` — Kamal deployment configuration
- `.github/workflows/` — CI/CD pipeline (GitHub Actions)

## Naming Conventions

**Files:**
- Controllers: `{model}_controller.rb` (e.g., `editions_controller.rb`)
- Models: singular lowercase (e.g., `edition.rb`)
- Views: template name matches action (e.g., `show.html.erb` for `show` action)
- Components: `{name}_component.rb` + `{name}_component.html.erb` (e.g., `story_component.rb`)
- Stimulus controllers: `{behavior}_controller.js` (e.g., `overlay_frame_controller.js`)
- Styles: filename matches component/concern (e.g., `comments.css`)
- Migrations: `{timestamp}_{description}.rb` (auto-generated by Rails)

**Directories:**
- Plural for collections: `app/models/`, `app/controllers/`, `app/views/`, `app/components/`
- Singular for shared code: `app/helpers/`, `app/jobs/`, `app/mailers/`
- Nested by feature: `app/javascript/controllers/`, `app/assets/stylesheets/components/`, `app/assets/stylesheets/themes/`

## Where to Add New Code

**New Feature (Complete Flow):**
1. **Database**: Create migration in `db/migrate/{timestamp}_*.rb` (run `bin/rails generate migration ...`)
2. **Model**: Add model to `app/models/{feature}.rb` with associations, validations, enums
3. **Controller**: Add controller to `app/controllers/{feature}s_controller.rb` with actions
4. **Routes**: Add route(s) to `config/routes.rb` (REST resource or custom action)
5. **Views**: Add view(s) to `app/views/{features}/` (e.g., `show.html.erb`, `_partial.html.erb`)
6. **Component** (if reusable): Add `app/components/{name}_component.rb` + `.html.erb` template
7. **Styles**: Add CSS to `app/assets/stylesheets/components/{feature}.css`
8. **Tests**: Add tests to `test/models/{feature}_test.rb`, `test/controllers/{feature}s_controller_test.rb`, `test/system/{feature}_test.rb`

**New Controller Action (API Endpoint or Page):**
- File: `app/controllers/{resource}_controller.rb`
- Add method: `def action_name ... end`
- Update route: `config/routes.rb`
- Add view: `app/views/{resources}/{action_name}.html.erb` (or `.turbo_stream.erb` for Turbo responses)
- Add tests: `test/controllers/{resource}s_controller_test.rb`

**New Stimulus Behavior:**
- File: `app/javascript/controllers/{behavior}_controller.js`
- Auto-loaded via `app/javascript/controllers/index.js`
- Attach to HTML with `data-controller="behavior"`, `data-action="event->behavior#method"`, etc.
- Test in `test/system/` via browser automation (Capybara)

**New ViewComponent:**
- File: `app/components/{name}_component.rb` (class inheriting from `ViewComponent::Base`)
- Template: `app/components/{name}_component.html.erb`
- Usage: Call in views/templates: `<%= render {NameComponent}.new(prop: value) %>`
- Test: Add to `test/components/{name}_component_test.rb`

**New Style/Theme:**
- Tokens: Edit `app/assets/stylesheets/base/tokens.css` (shared design system)
- Component CSS: Create `app/assets/stylesheets/components/{feature}.css`
- Theme variant: Add new file to `app/assets/stylesheets/themes/{variant_name}.css`
- Apply theme: Class selector on theme variant files (e.g., `body[data-theme="variant_name"] .selector { ... }`)

**New Rake Task:**
- File: `lib/tasks/{task_name}.rake`
- Syntax: `namespace :group do task :name do ... end end`
- Run: `bin/rake group:name`

**Database Seed Data:**
- File: `db/seeds.rb`
- Pattern: Use `find_or_create_by!` for idempotent seeding
- Run: `bin/rails db:seed`

**Background Job:**
- File: `app/jobs/{job_name}_job.rb` (inherits from `ApplicationJob`)
- Queue: `set queue: :default` (configurable)
- Enqueue: Call `{JobName}Job.perform_later(args)` from controller/model
- Config: `config/queue.yml` (Solid Queue settings)

## Special Directories

**storage/:**
- Purpose: SQLite database files (primary, cache, queue, cable)
- Generated: Yes (on `bin/rails db:create` or Puma startup)
- Committed: No (not committed to Git; generated per environment)

**.planning/:**
- Purpose: GSD workflow artifacts (planning, todos, codebase maps)
- Generated: Yes (by `/gsd-*` commands)
- Committed: Yes (planning documents tracked in Git)

**.claude/:**
- Purpose: Claude-specific configuration (hooks, worktrees, CLAUDE.md)
- Generated: Yes (by Claude Code harness)
- Committed: Yes (project-specific instructions, hooks in Git)

**vendor/javascript/:**
- Purpose: Bundled JavaScript from Importmap
- Generated: Yes (populated by Importmap on first run)
- Committed: No (generated from `config/importmap.rb` pins)

**.github/workflows/:**
- Purpose: GitHub Actions CI/CD pipeline
- Generated: No (manual creation)
- Committed: Yes (CI config tracked in Git)

**node_modules/:**
- Purpose: Node.js development dependencies (Playwright, TypeScript types)
- Generated: Yes (`npm install` or `npm ci`)
- Committed: No (generated from package-lock.json)

---

*Structure analysis: 2026-07-05*
