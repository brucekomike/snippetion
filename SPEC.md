# Snippetion — Rails 8 Migration Specification

## 1. Purpose

Snippetion is a lightweight snippet-composition web service designed for **bootstrap and recovery environments** (no SSH, no remote execution, no easy copy-paste) where only HTTP (`curl` / `wget`) is available, paired with a **web editor and viewer** for composing snippets on a workstation.

Given a snippet with required (`must`) and optional (`opt`) sections, a short base-36 (`0-9a-z`) bitmask token in the URL selects which optional sections are concatenated into the plain-text response:

```text
https://<short-domain>/s/<id>/<toggles>
```

---

## 2. Architecture & Stack

- **Framework:** Ruby on Rails 8 (Ruby 3.2+)
- **Database:** SQLite3 (ActiveRecord)
- **Frontend:** Hotwire (Turbo + Stimulus) + Importmap (no Node build step), CodeMirror 6 (via CDN/importmap) for the source editor
- **Testing:** Minitest (`rails test`)
- **Legacy compatibility:** Preserves `projects/<group>/<project>.snippet` import and `/:group/:project(/:choice)` routes

---

## 3. Data Model

### `Snippet` (`snippets` table)

| Column | Type | Constraints | Notes |
| --- | --- | --- | --- |
| `id` | integer | PK | |
| `slug` | string | unique, not null, `[a-z0-9_-]+` | Short ID for `/s/:slug/:choice` |
| `group_name` | string | nullable, `[a-z0-9_-]+` | Optional namespace for `/:group/:project` |
| `project_name` | string | nullable, `[a-z0-9_-]+` | Optional name for `/:group/:project` |
| `title` | string | nullable | Human-friendly display title |
| `source` | text | not null | Fenced `.snippet` source |
| `created_at` / `updated_at` | datetime | not null | |

Unique index on `[:group_name, :project_name]` (where both are present).

---

## 4. Snippet Format & Parser (`Snippetion::Parser`)

Source files remain human-readable fenced blocks:

````text
```header must
#!/bin/bash
```

```docker opt Install Docker
curl -fsSL https://get.docker.com | sh
```
````

### Rules & Upgrades from v1
1. **`must` parts** are always included in file order.
2. **`opt` parts** are mapped to bits `0..N-1` (LSB to MSB) in file order.
3. **Optional aliases:** Any text after `must|opt` on the header line (quotes optional, e.g., `opt Install Docker`) is used as the display alias in the UI and TUI; falls back to the part name.
4. **Fence-length tracking:** Opening a part with `N` backticks (3+) closes only on a matching `N`-backtick fence, so ```` ``` ```` inside a snippet body does not terminate the part early.
5. **Arbitrary-precision bitmasks:** `Snippetion::Choice.decode` uses Ruby `Integer`; browser JS uses `BigInt` so snippets with >31 optional parts do not overflow 32-bit bitwise ops.

---

## 5. HTTP Routes

### Plain-Text Bootstrapper (for `curl` / `wget`)
- `GET /s/:slug(/:choice)` → `200 text/plain; charset=utf-8` (defaults `choice` to `"0"`)
- `GET /:group/:project(/:choice)` → `200 text/plain; charset=utf-8` (legacy route)
- Errors: `400` on invalid choice token, `404` on missing snippet, `422` on parse error.

### Interactive TUI
- `GET /tui` → Pure-Bash (3.2+) + `dialog` TUI with group/name navigation, checklist toggles, preview with **Back**, and **Run** / **Print** actions.
- `GET /i/:slug` → Single-snippet `dialog --checklist` runner.

### Web Viewer & Editor
- `GET /` → Kanban dashboard grouped by `group/name`, with search and **Copy TUI** button.
- `GET /v/:group/:project(/:choice)` (and `/p/:slug(/:choice)`, `/preview/:group/:project(/:choice)`) → Left-right interactive viewer:
  - Left panel: section toggles (`w/s` or `↑/↓` nav, `a/d` off/on, `Space` toggle, `q/e` project, `1/3` group, `0` clear) and collapsed `curl` / `wget` / `dialog` download commands.
  - Right panel: full preview with unselected lines dimmed and **Copy script** button.
- `GET /e/:group/:project` (and `/s/:slug/edit`, `/edit/:group/:project`) → Split-pane editor:
  - Left pane: `slug`, `title`, `group_name`, `project_name`, `source` editor.
  - Right pane: line-by-line annotated preview showing `# <clip_name> (must|opt)` behind each line.
  - Saving redirects to the viewer (`/v/:group/:project/0` or `/p/:slug/0`).

### Local Upload API
- `POST /api/snippets` → Upserts a snippet from JSON (`group`, `name`, `source`) or multipart `file` upload (`?group=<g>&name=<n>`), with optional `ACCESS_TOKEN` auth.

### Auth & `.netrc`
- `ACCESS_TOKEN` env var (optional): when set, all routes require `Authorization: Bearer <token>` or `?token=<token>`, verified with `ActiveSupport::SecurityUtils.secure_compare`.
- `GET /.netrc` → Returns a `.netrc` entry (`machine`, `login`, `password`) when `ACCESS_TOKEN` is configured and valid.

---

## 6. Migration Plan

1. **Toolchain setup:** Ensure Ruby 3.2+ and Rails 8 are installed (see `vibe-station` Rails dev workflow).
2. **Rails 8 scaffold:** Initialize Rails 8 with SQLite, Hotwire, Importmap, and Minitest while keeping `projects/` and `SPEC.md`.
3. **Core port & persistence:** Port `Choice` and `Parser` into `app/lib/snippetion/`, create `Snippet` model + migration, and add `bin/rails snippetion:import` to seed existing `projects/**/*.snippet`.
4. **Controllers & auth:** Implement `SnippetsController`, `RenderController` (`/s/...`, `/:group/:project/...`), `NetrcController`, and `ACCESS_TOKEN` concern.
5. **Editor & viewer UI:** Build split-pane editor/viewer with Stimulus (`BigInt` bitmask controller, clipboard controller) and CodeMirror 6.
6. **Verification:** Port all existing tests from `test/snippetion_test.rb` into `test/` and add model/controller/system tests; verify `bin/rails test`.
