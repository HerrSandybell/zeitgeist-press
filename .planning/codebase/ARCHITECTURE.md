<!-- refreshed: 2026-07-05 -->
# Architecture

**Analysis Date:** 2026-07-05

## System Overview

```text
┌─────────────────────────────────────────────────────────────────────┐
│                        Presentation Layer (Views)                    │
├─────────────────────────────────────────┬───────────────────────────┤
│   Edition/Story Views + Components      │   Client-Side Behavior    │
│  `app/views/editions/show.html.erb`     │   (Stimulus + Alpine.js)  │
│  `app/components/story_component.rb`    │  `app/javascript/ctrlrs/` │
└────────────┬─────────────────────────────┴──────────┬────────────────┘
             │ Turbo Drive / Turbo Frames / Streams  │
             │                                        │
┌────────────▼─────────────────────────────────────────▼──────────────┐
│                        Controllers Layer (Rails)                      │
│  `app/controllers/editions_controller.rb` (entry point: show_current) │
│  `app/controllers/stories_controller.rb`  (story overlay)             │
│  `app/controllers/comments_controller.rb` (comment streams)           │
└────────────┬──────────────────────────────────────────────────────────┘
             │ ActiveRecord relationships
             │
┌────────────▼──────────────────────────────────────────────────────────┐
│                        Models Layer (ActiveRecord)                     │
│  Newspaper  →  Edition  →  Story                                       │
│              →  Comment  →  Character                                  │
│  `app/models/*.rb`                                                     │
└────────────┬──────────────────────────────────────────────────────────┘
             │
┌────────────▼──────────────────────────────────────────────────────────┐
│                        Data Persistence Layer (SQLite)                 │
│  Primary DB: `storage/production.sqlite3`                              │
│  Cache/Queue/Cable: separate SQLite databases (Solid Stack)            │
└──────────────────────────────────────────────────────────────────────┘
```

## Component Responsibilities

| Component | Responsibility | File |
|-----------|----------------|------|
| `Newspaper` model | Top-level publication entity; owns editions | `app/models/newspaper.rb` |
| `Edition` model | A single published issue (volume, season, day); owns stories and comments | `app/models/edition.rb` |
| `Story` model | Individual article or advertisement within an edition; supports overflow detection | `app/models/story.rb` |
| `Comment` model | Reader comment on an edition; broadcasts new comments via Turbo Streams | `app/models/comment.rb` |
| `Character` model | User/persona posting a comment; associates emoji and name | `app/models/character.rb` |
| `EditionsController` | Routes requests to show current/specific edition; preloads related data | `app/controllers/editions_controller.rb` |
| `StoriesController` | Renders individual story in overlay (full story modal) | `app/controllers/stories_controller.rb` |
| `CommentsController` | Handles comment creation; broadcasts via Turbo Streams | `app/controllers/comments_controller.rb` |
| `ThemesController` | Manages theme preference (stored in session) | `app/controllers/themes_controller.rb` |
| `StoryComponent` | Renders a story card (article or ad); splits body into columns | `app/components/story_component.rb` |
| `NavbarComponent` | Top navigation bar with theme switcher | `app/components/navbar_component.rb` |
| `FooterComponent` | Page footer | `app/components/footer_component.rb` |

## Pattern Overview

**Overall:** Standard Rails MVC with Hotwire Turbo for SPA-like page updates.

**Key Characteristics:**
- **No full-page reloads**: Turbo Drive intercepts link clicks and form submissions; replaces `<body>` in place
- **Server-pushed updates**: Comments broadcast via Turbo Streams over WebSocket (Solid Cable) or form response
- **Story overflow modal**: Turbo Frame with dynamic content injection for "Continued on page #" overlay
- **Session-based persistence**: Theme preference stored in Rails session (no user auth required)
- **ViewComponent-based UI**: Encapsulated, testable view components (StoryComponent, NavbarComponent, etc.)
- **Client-side behavior**: Stimulus controllers for DOM interactivity (overlay management, comment character selection); Alpine.js available but minimal use

## Layers

**Presentation (Views):**
- Purpose: Render newspaper editions, stories, and comment threads; handle Turbo Frame/Stream responses
- Location: `app/views/`
- Contains: ERB templates (.html.erb, .turbo_stream.erb), ViewComponent classes, Alpine directives
- Depends on: Models (for data), Controllers (for action logic)
- Used by: Turbo Drive (intercepts link clicks), browser

**ViewComponent:**
- Purpose: Encapsulate reusable UI pieces (StoryComponent, NavbarComponent, FooterComponent, SelectMenuComponent)
- Location: `app/components/`
- Contains: Ruby classes inheriting from `ViewComponent::Base` + corresponding .html.erb templates
- Depends on: Models (Story, Character)
- Used by: Views for rendering isolated, testable components

**Controllers:**
- Purpose: Route HTTP requests, load data, orchestrate responses (HTML, Turbo Stream, JSON)
- Location: `app/controllers/`
- Contains: Rails controller classes with actions and before_action hooks
- Depends on: Models, Views
- Used by: Rails router (routes.rb), Turbo Drive

**Models:**
- Purpose: Define business logic, relationships, validations, and persistence
- Location: `app/models/`
- Contains: ActiveRecord models (Newspaper, Edition, Story, Comment, Character)
- Depends on: SQLite via ActiveRecord
- Used by: Controllers, Views

**Database:**
- Purpose: Persistent storage of newspapers, editions, stories, comments, characters
- Location: `storage/production.sqlite3` (plus cache/queue/cable SQLite databases for Solid Stack)
- Contains: 5 tables (newspapers, editions, stories, comments, characters) with foreign keys
- Depends on: None
- Used by: ActiveRecord models

**Client-Side (JavaScript):**
- Purpose: In-page interactivity without full reloads
- Location: `app/javascript/`
- Contains: Stimulus controllers (overlay_frame_controller, comment_thread_controller, etc.), Alpine.js initialization
- Depends on: Hotwire Turbo (Turbo Drive/Frames/Streams) for state updates
- Used by: Browser (attached via Importmap)

## Data Flow

### Primary Request Path: Display Newspaper Edition

1. User visits root or specific edition URL (`GET /` or `GET /newspapers/:newspaper_id/editions/:id`)
2. Rails router → `EditionsController#show_current` or `EditionsController#show` (`app/controllers/editions_controller.rb:8-13`)
3. Controller loads `Edition` with `:newspaper` association, sorts `Story` records by type/position
4. Turbo Drive intercepts link click (if internal navigation); otherwise full page render
5. View renders `app/views/editions/show.html.erb` with:
   - Masthead component (`app/views/editions/_masthead.html.erb`)
   - Story components (articles) via `StoryComponent` (`app/components/story_component.rb`)
   - Advertisement components (ads, limit 4) via `StoryComponent`
   - Comment section with Turbo Stream listener (`turbo_stream_from @edition, :comments`)
   - Story overlay frame (empty until clicked)
6. Browser renders page; Stimulus application initializes controllers (overlay_frame_controller, comment_thread_controller)

### Story Overflow (Continued on Page #) Flow

1. User clicks story link with `data-turbo-frame="story-overlay"`
2. Turbo Frame intercepts; issues `GET /stories/:id/full` (route: `stories#show_full`)
3. `StoriesController#show_full` renders `app/views/stories/show_full.html.erb` **without layout** (renders only the frame content)
4. Story content injected into `<turbo-frame id="story-overlay">` in the overlay div
5. Stimulus `overlay_frame_controller` detects `turbo:frame-load` event; shows darkened backdrop (adds `.overlay-frame--open` class)
6. User presses ESC or clicks backdrop → `overlay_frame_controller#close()` clears frame innerHTML, hides backdrop
7. On reopen, frame is refetched (cache cleared by step 6)

### Comment Creation & Broadcasting

1. User fills comment form (character select + body text) and submits
2. Form action: `POST /newspapers/:newspaper_id/editions/:edition_id/comments` → `CommentsController#create`
3. Controller builds `@comment` from params, validates, saves
4. `Comment#after_create_commit` hook triggers (`app/models/comment.rb:7-12`):
   - Calls `broadcast_append_to [edition, :comments]` (Turbo Streams)
   - Sends Turbo Stream directive over WebSocket (via Solid Cable) to all connected clients
   - Appends comment HTML to `#edition_{id}_comments` container
5. All clients viewing that edition see new comment appear instantly (no refresh)
6. If validation fails, controller renders Turbo Stream response updating `#comment-errors` div

**State Management:**
- **Request state**: Loaded in controller action (e.g., `@edition`, `@stories`, `@characters`)
- **Session state**: Theme preference (`session[:theme]`) persisted across requests
- **Client state**: Selected character ID for comment form stored in `localStorage` (via `comment_thread_controller`)
- **Broadcast state**: Comments broadcast from server to all connected clients in real-time via WebSocket

## Key Abstractions

**Edition:**
- Purpose: Represents a single newspaper issue (e.g., "5th of Spring, Year 815")
- Examples: `app/models/edition.rb`
- Pattern: Aggregates Story records; receives broadcasted Comment updates via Turbo Stream listener

**Story:**
- Purpose: Represents an article or advertisement within an edition
- Examples: `app/models/story.rb`
- Pattern: Enum for story_type (major/secondary/tertiary/advertisement); supports column-based rendering via StoryComponent

**Comment:**
- Purpose: Reader feedback on an edition
- Examples: `app/models/comment.rb`
- Pattern: Triggers Turbo Stream broadcast on creation; belongs to both Edition and Character

**StoryComponent:**
- Purpose: Renders a story card with two-column body layout
- Examples: `app/components/story_component.rb`
- Pattern: Splits body paragraphs at midpoint for newspaper-style layout

## Entry Points

**Root Route (Homepage):**
- Location: `config/routes.rb:26` → `GET /` maps to `editions#show_current`
- Triggers: Loads the most recent published Edition
- Responsibilities: Displays current newspaper edition with all stories and comments

**Edition Show (Specific Edition):**
- Location: `config/routes.rb:13` → `GET /newspapers/:newspaper_id/editions/:id` maps to `editions#show`
- Triggers: User navigates to a specific edition
- Responsibilities: Displays that edition's stories and comments

**Story Full (Overlay):**
- Location: `config/routes.rb:18-21` → `GET /stories/:id/full` maps to `stories#show_full`
- Triggers: User clicks "Continued on page N" link
- Responsibilities: Renders story in Turbo Frame overlay without page layout

**Comment Create (Turbo Stream):**
- Location: `config/routes.rb:14` → `POST /newspapers/:newspaper_id/editions/:edition_id/comments` maps to `comments#create`
- Triggers: User submits comment form
- Responsibilities: Validates and persists comment; broadcasts update to all connected clients

**Theme Update:**
- Location: `config/routes.rb:24` → `PATCH /theme` maps to `themes#update`
- Triggers: User clicks theme switcher in navbar
- Responsibilities: Updates session[:theme] and redirects back

## Architectural Constraints

- **Turbo Drive enabled by default**: All navigation triggers Turbo Drive unless explicitly opted out (affects page load behavior)
- **Single Newspaper scope**: Routes assume one newspaper; multi-publication would require scoping changes
- **Synchronous comment creation**: No background processing; comments saved immediately in request (sufficient for current scale)
- **No user authentication**: Characters are stateless; comment authorship determined by character_id only
- **Session-based theme storage**: Theme preference lost on session expiration; no persistence to database
- **SQLite only**: No PostgreSQL; limits concurrent Solid Queue/Cable throughput in production (acceptable for single-server Kamal deployment)

## Anti-Patterns

### Eager N+1 Query Risk in Comment Display

**What happens:** `app/views/editions/show.html.erb:27` renders all comments without explicit preloading of Character association:
```erb
<%= render @edition.comments.includes(:character).order(:created_at) %>
```
The `.includes(:character)` is correct, but if this line is removed or the association is accessed elsewhere without includes, it triggers N+1 queries.

**Why it's wrong:** Each comment render accesses `comment.character.name` and `comment.character.emoji`, causing one query per comment.

**Do this instead:** Always include Character in the relation: `@edition.comments.includes(:character).order(:created_at)`. This is already done in `EditionsController#load_stories` and the view, but maintainers should be aware of this coupling.

### Story Body Layout Magic String in StoryComponent

**What happens:** `app/components/story_component.rb:8-16` splits story body paragraphs by hardcoded regex `/\n\n+/` (double newline) and divides at midpoint:
```ruby
paragraphs = @story.body.split(/\n\n+/)
midpoint = (paragraphs.length / 2.0).ceil
```
This assumes editors format stories with explicit double newlines and that the content will split evenly. Malformed content (single newlines, very short/long paragraphs) breaks layout.

**Why it's wrong:** Layout fragility; relies on content discipline outside the codebase.

**Do this instead:** Consider character-count-based splitting (e.g., split at ~50% of text length) or validate paragraph structure in Story model. For now, document the newline requirement in Story creation UI.

## Error Handling

**Strategy:** Default Rails error handling (500 errors on unhandled exceptions; 422 on validation failures).

**Patterns:**
- **Validation errors**: Model-level validations raise `ActiveRecord::RecordInvalid` if `.save!` called; controller uses `.save` and checks result to return 422 with Turbo Stream update
- **Turbo Stream errors**: On comment create failure, controller renders `turbo_stream.update` with error message instead of redirect
- **Missing records**: `Edition.find()` and `Story.find()` raise `ActiveRecord::RecordNotFound` → Rails renders 404
- **Route mismatches**: Rails router raises 404 if no matching route

## Cross-Cutting Concerns

**Logging:** Default Rails logger (no custom configuration detected). Puma/Solid Queue emit request/job logs to stdout (captured by Docker container).

**Validation:** Performed at model layer via ActiveRecord validations (presence, numericality, length). No custom validator classes detected.

**Authentication:** None. No user model or session auth. All operations are anonymous or associated with a pre-defined Character from seed data.

---

*Architecture analysis: 2026-07-05*
