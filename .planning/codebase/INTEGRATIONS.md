# External Integrations

**Analysis Date:** 2026-07-05

## APIs & External Services

**None Detected**

Current milestone (M1) does not include external API integrations. Planned for M2:
- Claude API integration for AI story generation
- Chat interface with tool-use for approving/editing generated content

## Data Storage

**Databases:**
- SQLite 3.8.0+
  - 4 separate SQLite databases (primary, cache, queue, cable)
  - Connection: Local file-based (`storage/*.sqlite3`)
  - Client: ActiveRecord (Rails built-in ORM)
  - No external database service (SQLite only)

**File Storage:**
- Local disk only (`storage/` directory mounted as Docker volume)
- Active Storage configured for disk storage at `config/storage.yml`
- S3 and Google Cloud Storage configs present but commented out (not in use)
- Generated/processed variants: Image processing via libvips/ImageMagick (local only)

**Caching:**
- Solid Cache 1.0.10 (SQLite-backed, no external Redis/Memcached)
- SQLite database: `storage/production_cache.sqlite3`

## Queue & Job Processing

**Job Queue:**
- Solid Queue 1.4.0 (SQLite-backed, no external Sidekiq/RabbitMQ)
- SQLite database: `storage/production_queue.sqlite3`
- Runs inside Puma process (single-server; no dedicated job server)

## WebSocket & Real-Time

**Real-Time Messaging:**
- Solid Cable 3.0.12 (SQLite-backed Action Cable adapter)
- SQLite database: `storage/production_cable.sqlite3`
- No external Redis/RabbitMQ for pub/sub
- Development: Async adapter (in-process)
- Production: Solid Cable with 0.1s polling interval, 1-day message retention

## Authentication & Identity

**Auth Provider:**
- Custom implementation (no third-party auth)
- No Devise, Auth0, Firebase, or similar
- User model planned (not yet implemented)
- Password auth: bcrypt gem present but not currently used (commented in Gemfile)

## Email Service

**Mail Provider:**
- Not configured (commented in `config/environments/production.rb`)
- SMTP config present but disabled:
  - `user_name: Rails.application.credentials.dig(:smtp, :user_name)`
  - `password: Rails.application.credentials.dig(:smtp, :password)`
- ActionMailer available but not wired to external service

## Monitoring & Observability

**Error Tracking:**
- Not detected (no Sentry, Rollbar, or similar)

**Logs:**
- Default Rails logger only
- No structured logging or external log aggregation
- Log level configurable via `RAILS_LOG_LEVEL` env var (development: debug, production: info default)

**Health Check:**
- `GET /up` - Rails built-in health check endpoint

## CI/CD & Deployment

**Hosting:**
- Docker container deployed via Kamal 2
- Server: Linux (Ubuntu) at 44.250.45.80 (single server)
- Proxy: Kamal proxy handles SSL/TLS termination (Let's Encrypt auto-cert)
- No multi-server setup (no load balancer, no separate DB server)

**CI Pipeline:**
- GitHub Actions
  - No external services (runs on GitHub's runners)
  - Requires: libvips system package installed at test time
  - No external test reporting or artifact services (only artifact upload for failed screenshots)

**Registry:**
- Docker Hub
  - Image: `talatrach751/zeitgeist_press`
  - Auth: `KAMAL_REGISTRY_PASSWORD` injected at deploy time

## Deployment Configuration

**Environment:**
- Secrets injected at deploy time:
  - `RAILS_MASTER_KEY` - Decryption key for `config/credentials.yml.enc`
- Clear env vars set in `config/deploy.yml`:
  - `SOLID_QUEUE_IN_PUMA=true` - Run job queue inside Puma
  - `APPLICATION_HOST=44.250.45.80` - Application hostname

**Volumes:**
- `zeitgeist_press_storage:/rails/storage` - Persistent volume for SQLite databases and Active Storage files
- Recommended: Mount to a path backed up off-server for production data safety

## Webhooks & Callbacks

**Incoming:**
- None detected

**Outgoing:**
- None detected

## Environment Configuration

**Required for Production:**
- `RAILS_MASTER_KEY` - Decryption key (injected by Kamal from `.kamal/secrets`)

**Optional (with defaults):**
- `RAILS_MAX_THREADS` (default: 5) - Max DB connections per Puma process
- `SOLID_QUEUE_IN_PUMA` (default: true) - Run Solid Queue inside Puma
- `JOB_CONCURRENCY` (default: 1) - Number of worker processes for Solid Queue
- `WEB_CONCURRENCY` (default: 1) - Number of Puma worker processes
- `PORT` (default: 3000) - HTTP port for Puma
- `RAILS_LOG_LEVEL` (optional) - Log verbosity (debug, info, warn, error, fatal)

**Secrets Location:**
- `.kamal/secrets` file (encrypted by Kamal; not committed to git)
- `config/credentials.yml.enc` (encrypted Rails credentials)
- Decrypted with `config/master.key` (NOT committed; secret in `.kamal/secrets`)

---

*Integration audit: 2026-07-05*
