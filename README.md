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

## Auth (Multi-user, Casdoor OIDC & TOTP)

- **Browser:** Sign in at `/login` using username/password (`/signup` to register) or **Casdoor OIDC** (set `CASDOOR_ENDPOINT`, `CASDOOR_CLIENT_ID`, `CASDOOR_CLIENT_SECRET`). Sessions are stored in encrypted `HttpOnly` cookies.
- **Private snippets:** Set visibility to `private` in the editor to require login to view/edit/run, or pass a one-time 6-digit TOTP code as a bare suffix (`?123456`), `?totp=123456`, or `X-TOTP: 123456` on `/s/:slug/:choice`.
- **User API token:** Copy or rotate your per-user `api_token` in `/settings` and pass `Authorization: Bearer <api_token>` to `POST /api/snippets` or private `/s/` routes.
- **Legacy single-token mode:** Setting `ACCESS_TOKEN` in the environment remains supported as an optional global gate.

## Test

```bash
bin/rails test
```
