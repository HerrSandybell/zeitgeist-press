# Technology Stack

**Analysis Date:** 2026-07-05

## Languages

**Primary:**
- Ruby 3.3.5 - Entire application (pinned in `.ruby-version`)

## Runtime

**Environment:**
- Ruby 3.3.5 (CRuby)
- Puma 8.0.1 - Multi-threaded HTTP server (3 threads default, configurable via `RAILS_MAX_THREADS`)
- Runs within Docker container (`ruby:3.3.5-slim` base image)

**Package Manager:**
- Bundler 2.5.16
- Lockfile: `Gemfile.lock` (present)

## Frameworks

**Core:**
- Rails 8.1.3 - Full-stack web framework (`config/`)
  - ActionCable (WebSocket, powered by Solid Cable in production)
  - ActiveRecord (ORM for SQLite)
  - Propshaft 1.3.2 - Asset pipeline (CSS, JS)
  - Jbuilder 2.14.1 - JSON view templates

**Frontend:**
- Hotwire Turbo 2.0.23 - SPA-like page updates (Turbo Streams, Turbo Frames, Turbo Drive)
  - Turbo Streams for real-time DOM updates over WebSocket or form response
  - Turbo Frames for scoped region updates
  - Turbo Drive intercepts page navigation for seamless SPA feel
- Hotwire Stimulus 1.3.4 - Modest JavaScript framework for behavior
  - Controllers defined in `app/javascript/controllers/`
  - HTML data-attributes trigger behavior
- Alpine.js 3.15.12 - Lightweight inline interactivity (overlays, toggles)
  - Pinned via importmap at `config/importmap.rb`
  - Used for client-side UI state management
- View Component 4.9.0 - Encapsulated, testable view components (`app/components/`)

**Build/Dev:**
- Importmap-rails 2.2.3 - ESM import maps (no bundler/Node.js required)
  - JavaScript pinned at `config/importmap.rb`
  - Replaces webpack/esbuild entirely
- Propshaft 1.3.2 - Modern asset pipeline (replaces Sprockets)
  - Digest-stamped assets with far-future cache headers
- Thruster 0.1.20 - HTTP caching/compression proxy in front of Puma (production only)

**Testing:**
- Minitest 6.0.6 - Built-in Rails test runner
- Capybara 3.40.0 - System/integration test DSL
- Selenium-webdriver 4.43.0 - Browser automation for system tests

## Key Dependencies

**Critical Infrastructure:**
- sqlite3 2.9.4 - ActiveRecord adapter for SQLite (4 separate databases in production)
- solid_queue 1.4.0 - Database-backed job queue (SQLite; runs in Puma via `SOLID_QUEUE_IN_PUMA`)
- solid_cache 1.0.10 - Database-backed Rails cache (SQLite)
- solid_cable 3.0.12 - Database-backed Action Cable adapter (SQLite; async in dev, Solid Cable in production)

**Asset & Image Processing:**
- image_processing 1.2+ - Active Storage variant generation
- ruby-vips 2.3.0 / mini_magick 5.3.1 - Image processing backends
  - Requires `libvips` system package (installed in Docker image)

**Boot & Performance:**
- bootsnap 1.24.3 - Boot time cache; precompiled in Docker for both gems and app code

**Security & Linting:**
- Brakeman 8.0.4 - Rails security scanner (run in CI via `bin/brakeman`)
- Bundler-audit 0.9.3 - Gem vulnerability scanner (run in CI via `bin/bundler-audit`)
- RuboCop 1.86.1 with rubocop-rails-omakase 1.1.0 - Linting/style enforcement
  - Config at `.rubocop.yml` (inherits omakase ruleset with no overrides)
  - Run via `bin/rubocop`

**Development Tools:**
- web-console 4.3.0 - In-browser Rails console on error pages (dev only)
- debug 1.11.1 - Ruby debugger

**Deployment:**
- Kamal 2.11.0 - Docker-based deployment orchestration
  - Config: `config/deploy.yml`
  - Deploys to single server (44.250.45.80) with Puma + Thruster proxy

## Configuration

**Environment:**
- Encrypted credentials via `config/credentials.yml.enc` (decrypted with `config/master.key`)
- Kamal injects `RAILS_MASTER_KEY` as a secret at deploy time
- Environment variables (set via `.kamal/secrets` or `config/deploy.yml`):
  - `RAILS_MAX_THREADS` (default: 5)
  - `SOLID_QUEUE_IN_PUMA` (default: true in production)
  - `JOB_CONCURRENCY` (default: 1)
  - `APPLICATION_HOST` (set to 44.250.45.80 in production)
  - `PORT` (default: 3000)

**Build:**
- Gemfile at `Gemfile` with versions pinned to `~>` ranges
- Gemfile.lock present and committed
- `.ruby-version` pinned to 3.3.5
- Dockerfile: Multi-stage build (build + runtime stages) in `.dockerignore`
- `.dockerignore` present to exclude development files

**Rails Environment Config:**
- `config/environments/development.rb` - Development settings
- `config/environments/test.rb` - Test settings
- `config/environments/production.rb` - Production settings
  - `config.assume_ssl = true` (Kamal proxy handles SSL termination)
  - `config.force_ssl` disabled in favor of proxy-handled SSL

## Database

| Database | File | Purpose |
|----------|------|---------|
| Primary | `storage/production.sqlite3` | Application data (newspapers, editions, stories, comments, characters) |
| Cache | `storage/production_cache.sqlite3` | Solid Cache store |
| Queue | `storage/production_queue.sqlite3` | Solid Queue job storage |
| Cable | `storage/production_cable.sqlite3` | Solid Cable pub/sub for Action Cable |

**Connection Pool:**
- Max connections: 5 (configurable via `RAILS_MAX_THREADS`)
- Timeout: 5 seconds
- Configured at `config/database.yml`

## Background Processing

- **Framework:** Solid Queue 1.4.0 (SQLite-backed)
- **Config:** `config/queue.yml`
- **Dispatcher:** 1 process, 500-job batches, 1s polling interval
- **Workers:** 3 threads, 1 process by default (scaled via `JOB_CONCURRENCY` env var)
- **Deployment:** Runs inside Puma process (single-server) via `SOLID_QUEUE_IN_PUMA=true`
- **Recurring jobs:** `config/recurring.yml` - `SolidQueue::Job.clear_finished_in_batches` every hour at :12

## Caching

- **Framework:** Solid Cache 1.0.10 (SQLite-backed)
- **Config:** `config/cache.yml`
- **Max size:** 256 MB
- **Development/test:** In-process memory cache (Solid Cache not activated)
- **Production:** Solid Cache with SQLite backing
- **Fragment caching:** Enabled in production (`config.action_controller.perform_caching = true`)
- **HTTP caching:** Static assets cached via Thruster with far-future expiry (1 year digest-stamped)

## Platform Requirements

**Development:**
- Ruby 3.3.5
- Bundler 2.5.16
- SQLite 3.8.0+
- libvips (for image processing)
- Docker (optional, for local containerization)

**Production:**
- Docker (required)
- Deployment via Kamal 2 to Linux server
- Server: Ubuntu Linux (deployed to 44.250.45.80)
- Port: 3000 (Puma), proxied via Thruster on HTTPS (SSL via Let's Encrypt)
- Persistent storage volume for SQLite databases (`zeitgeist_press_storage:/rails/storage`)

## CI/CD

- **CI:** GitHub Actions (`.github/workflows/ci.yml`)
  - Runs on: `pull_request` and `push` to `main`
  - Jobs:
    - `scan_ruby`: Brakeman + Bundler-audit
    - `scan_js`: Importmap audit
    - `lint`: RuboCop style checks
    - `test`: Minitest unit/integration tests
    - `system-test`: Capybara system tests with Selenium
  - Installs: libvips for CI system tests
- **Dependabot:** Weekly automated updates for Bundler and GitHub Actions (`.github/dependabot.yml`)

---

*Stack analysis: 2026-07-05*
