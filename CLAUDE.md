# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

CloudLib is a Rails 8.1 web application for managing and reading EPUB eBooks. It automatically discovers EPUB files from the `/books` directory, extracts metadata and covers, and provides an in-browser epub.js reader with progress tracking and bookmarks.

**Key Technologies:**
- Ruby 3.3.6 (managed with rbenv)
- Rails 8.1.1 with Turbo + Stimulus
- SQLite3 database
- epub.js 0.3.93 (loaded as global script, not ES module)
- Tailwind CSS 4.x
- Solid Queue for background jobs

## Development Setup

### Starting the Server

**Local Development:**
```bash
# Initialize rbenv in shell
eval "$(rbenv init - zsh)"

# Start Rails server with Tailwind live reload
bin/dev

# Or Rails only (without Tailwind watch)
eval "$(rbenv init - zsh)" && bin/rails server
```

**Important:** The system Ruby (2.6.10) is not compatible. Always initialize rbenv before running Rails commands.

**Docker Development:**
```bash
# See DOCKER.md for full guide
docker-compose up -d

# Access running container
docker-compose exec web bin/rails console
```

### Running Background Jobs

Book discovery runs automatically on server startup (via `config/initializers/book_discovery.rb`) and every 5 minutes via Solid Queue recurring jobs.

To manually trigger book discovery:
```bash
eval "$(rbenv init - zsh)" && bin/rails runner "BookDiscoveryJob.perform_now"
```

### Database Operations

```bash
# Run migrations
bin/rails db:migrate

# Console access
bin/rails console

# Create test user
bin/rails runner 'User.create(email_address: "test@example.com", password: "password123", password_confirmation: "password123")'
```

## Architecture Overview

### EPUB Discovery Flow

1. **Entry Points:**
   - On server startup: `config/initializers/book_discovery.rb` triggers scan in background thread
   - Every 5 minutes: Solid Queue recurring job (configured in `config/recurring.yml`)
   - Manual trigger: "↻ Neu scannen" button in library header

2. **Processing Pipeline:**
   ```
   BookDiscoveryJob → BookDiscoveryService → EpubMetadataExtractor
                                          ↓
                              Creates Book record with metadata
                                          ↓
                          Extracts cover to public/covers/
   ```

3. **Deduplication:** Books are identified by SHA256 hash of EPUB file to prevent duplicates

4. **Corrupted EPUB Handling:**
   - Primary: `epub-parser` gem extracts metadata from EPUB structure
   - Fallback 1: Parse filename for "Author - Title" or "Author, Title" pattern
   - Fallback 2: Extract cover using `rubyzip` directly from ZIP structure
   - Covers extracted from corrupted EPUBs are saved with file hash as filename

5. **Cover Extraction Strategy:**
   - **Primary:** Use `epub-parser` gem's `@epub.cover_image` method
   - **Fallback (manual extraction):** Parse `content.opf` file to find cover:
     - Look for `<item id="cover-image">` or `<item properties="cover-image">`
     - Alternative: Find `<meta name="cover">` and lookup corresponding item by ID
     - Last resort: Search for common cover filenames (cover.jpg, Cover.png, etc.)
     - Final fallback: Use first image file in EPUB
   - This ensures correct cover extraction even when epub-parser fails or EPUBs have corrupt metadata
   - Cover files saved to `public/covers/` with SHA256 hash as filename

### EPUB Reader Architecture

**Critical: epub.js is loaded as global script, not ES module**

The reader is implemented in `app/javascript/controllers/epub_reader_controller.js` as a Stimulus controller.

**Loading flow:**
1. Layout loads JSZip and epub.js from CDN as `<script>` tags (not importmap)
2. Reader controller accesses via `window.ePub`
3. EPUB file fetched as ArrayBuffer (not direct URL) to avoid 404s on internal structure
4. epub.js unpacks and renders in continuous scroll mode

**Location caching for performance:**
- First open: epub.js generates locations (slow, ~1-2 seconds)
- Locations saved to `books.locations_json` column via AJAX
- Subsequent opens: Load cached locations (instant)

**Reading position tracking:**
- Position stored as CFI (Canonical Fragment Identifier) in `reading_sessions.cfi_location`
- Progress percentage calculated from CFI location index
- Auto-saves every navigation via `relocated` event
- ReadingSession auto-marks completed when progress hits 100%

### Data Model

**User ↔ Book relationship:**
- Each user has one ReadingSession per book (unique constraint on user_id + book_id)
- ReadingSession stores: CFI location, progress %, completion status, last read timestamp
- Bookmarks are 1:N (user can have multiple bookmarks per book)

**Book deduplication:**
- `file_hash` column stores SHA256 of EPUB file
- Unique constraint prevents duplicate entries
- Moving or renaming file breaks association (identified by path, not hash lookup)

### Frontend JavaScript

**epub.js integration quirks:**
- Must use `window.ePub(arrayBuffer)` not `ePub.default` (not an ES module)
- JSZip must be loaded before epub.js
- Use `flow: "scrolled"` + `manager: "continuous"` for web-like scroll reading
- Locations must be generated/loaded BEFORE calling `rendition.display()`

**Typography overrides:**
- Applied via `rendition.themes.default()` in `applyTypography()`
- Do NOT use `!important` on color property (prevents dark mode override)
- Dark mode uses `rendition.themes.override()` to change colors

**Font size controls:**
- Track size in controller with `this.currentFontSize` variable
- Set via `rendition.themes.fontSize()`
- Apply AFTER `applyTypography()` to prevent reset

## Common Tasks

### Adding a New EPUB Processing Feature

1. Modify `EpubMetadataExtractor` to extract new field
2. Add migration to add column to `books` table
3. Update `BookDiscoveryService` to pass new field to `Book.create!`
4. Update views to display new field

### Debugging EPUB Loading Issues

1. Check browser console (F12) for JavaScript errors
2. Verify epub.js and JSZip loaded: `console.log(window.ePub, window.JSZip)`
3. Check Rails logs for EPUB parsing errors
4. Verify EPUB file exists at original path in `books/` directory

### Modifying Reader Behavior

All reader logic is in `epub_reader_controller.js` Stimulus controller:
- Navigation: `nextPage()`, `prevPage()`, keyboard/touch handlers
- Progress: `saveProgress()` called on `relocated` event
- Themes: `toggleTheme()`, `applyTypography()`
- Font size: `increaseFontSize()`, `decreaseFontSize()`

### Working with Background Jobs

Solid Queue (Rails 8 built-in) manages jobs. No Redis required.

View job status in console:
```ruby
SolidQueue::Job.last(10)
SolidQueue::RecurringTask.all
```

Recurring jobs configured in `config/recurring.yml`.

## Important Files

- `app/services/book_discovery_service.rb` - EPUB discovery, corrupted file handling, and OPF-based cover extraction
- `app/services/epub_metadata_extractor.rb` - EPUB metadata parsing with fallback cover extraction
- `app/javascript/controllers/epub_reader_controller.js` - epub.js integration
- `app/views/layouts/application.html.erb` - Global script tags for epub.js/JSZip
- `app/views/books/index.html.erb` - Library view with "↻ Neu scannen" button
- `config/initializers/book_discovery.rb` - Startup scan trigger
- `config/recurring.yml` - Solid Queue job schedule
- `Dockerfile` - Production container with ImageMagick for cover processing
- `docker-compose.yml` - Docker setup with mountable `/books` directory
- `DOCKER.md` - Complete Docker deployment guide

## Testing Notes

Users are managed with Rails 8 Authentication generator (email + bcrypt password).

To test multi-user reading progress:
```ruby
user1 = User.create(email_address: "user1@test.com", password: "password", password_confirmation: "password")
user2 = User.create(email_address: "user2@test.com", password: "password", password_confirmation: "password")

book = Book.first
ReadingSession.create(user: user1, book: book, progress_percentage: 25)
ReadingSession.create(user: user2, book: book, progress_percentage: 75)
```

## Known Quirks

1. **Ruby version critical:** System Ruby 2.6 causes Gemfile parsing errors. Always use rbenv.

2. **epub.js must be global script:** ES module imports fail with "does not provide an export named 'default'". Load via `<script>` tag and access as `window.ePub`.

3. **Location generation blocks:** epub.js location generation can take 1-2 seconds for large books. Always check for cached locations first.

4. **File path dependencies:** Books are identified by `file_path`, not `file_hash`. Moving EPUB files breaks reading sessions.

5. **Typography !important flags:** Using `!important` on color CSS prevents theme override. Only use on layout properties, not colors.

6. **Tailwind CSS changes:** May require clearing `tmp/cache` and `public/assets` to see updates. Server restart alone sometimes insufficient.

7. **Cover extraction uses REXML:** The improved cover extraction parses `content.opf` XML using Ruby's built-in REXML library to find the correct cover image marked in EPUB metadata, rather than just taking the first image.

## Docker Deployment

CloudLib includes full Docker support with a mountable `/books` directory:

```bash
# Quick start
docker-compose up -d

# Your EPUB files go in ./books/ and are mounted into container
mkdir -p books
cp /path/to/*.epub books/

# Manual book discovery
docker-compose exec web bin/rails runner "BookDiscoveryJob.perform_now"
```

**Key Docker details:**
- Books directory mounted from host: `./books:/rails/books`
- SQLite database stored inside container (ephemeral by default)
- ImageMagick included for cover extraction
- Runs on port 3000 (mapped from internal port 80)
- See `DOCKER.md` for complete deployment guide

**Production considerations:**
- Generate proper `SECRET_KEY_BASE` with `bin/rails secret`
- Optionally add volume for SQLite persistence
- Use read-only mount for books: `./books:/rails/books:ro`
- Configure reverse proxy for SSL/TLS
