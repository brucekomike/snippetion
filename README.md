# snippetion

Ruby on Rails 8 service for composing bootstrap scripts from required (`must`) and optional (`opt`) parts, with ultra-short `curl` URLs and a live web editor/viewer.

## Routes

- `GET /tui` — pure-Bash + `dialog` interactive TUI (group/name navigation, toggles, preview)
- `GET /s/:slug/:choice` — plain-text composed script (defaults `choice` to `0`)
- `GET /v/:group/:project/:choice` — interactive web viewer (`/p/:slug/:choice` also supported)
- `GET /e/:group/:project` — split-pane online editor with annotated clip preview
- `GET /` — Kanban dashboard grouped by `group/name`
- `GET /:group/:project/:choice` — legacy plain-text route
- `GET /.netrc` — `.netrc` generator when `ACCESS_TOKEN` is set
- `POST /api/snippets` — upload/upsert a `.snippet` file from a local repo (`?group=<g>&name=<n>` + `-F file=@...` or JSON)

Choice tokens use lowercase base-36 (`0-9a-z`) bitmasks mapped to `opt` parts in file order (`BigInt` in browser JS, arbitrary-precision `Integer` in Ruby).

## Setup & Run

```bash
bundle install
bin/rails db:prepare
bin/rails snippetion:import   # optional: import projects/<group>/<project>.snippet
bin/rails server
```

Then fetch or open in a browser:

```bash
bash -c "$(curl -fsSL http://localhost:3000/tui)"   # pure-Bash + dialog TUI
curl -fsSL http://localhost:3000/s/bash-test/2
open http://localhost:3000/v/bash/test/2
open http://localhost:3000/e/bash/test
```

## Upload from local repo

```bash
curl -fsSL -X POST "http://localhost:3000/api/snippets?group=bash&name=test" \
  -F "file=@projects/bash/test.snippet"
```

## Access Token

Set `ACCESS_TOKEN` to require authentication (`Authorization: Bearer <token>` or `?token=<token>`):

```bash
ACCESS_TOKEN=preview-token bin/rails server
curl --oauth2-bearer preview-token http://localhost:3000/s/bash-test/2
```

## Test

```bash
bin/rails test
```
