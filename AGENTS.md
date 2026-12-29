# AGENTS.md — FunnyGoon Game UI

Guidance for AI agents and contributors working in this repository.

## What this project is

Flutter client for **FunnyGoon**, a Jackbox-style party-game framework. The
backend lives in a separate repo (`~/Documents/funnygoon-game-api/`, Rust +
Lua + PostgreSQL). This client is a **dumb renderer of Server-Driven UI
(SDUI)**: the server decides what to show; the client renders JSON views and
sends back player/host actions. **No game rules live in this repo.**

One app, three roles (chosen at connect time):

- **Screen** — big TV/desktop display, read-only, no auth (`role=screen`).
- **Host** — remote control driving the game (host bearer token, `role=host`).
- **Player** — phone controller (room code + name → reconnect token,
  `role=player`).

## Tech stack

| Concern      | Choice                                                        |
|--------------|---------------------------------------------------------------|
| Framework    | Flutter (stable, Dart SDK `^3.14.4`)                          |
| UI toolkit   | `material_ui` (official Material library, ex `flutter/material`) |
| HTTP         | `package:http` (planned)                                      |
| WebSocket    | `package:web_socket_channel` (planned)                        |
| State        | `provider` + ChangeNotifier (planned; keep it boring)         |
| Storage      | `shared_preferences` for host/player tokens (planned)         |
| Audio        | `audioplayers` for sound triggers (planned)                   |
| Targets      | Web first (backend serves the build via `WEB_DIR`), then Android/iOS; desktop platforms kept from scaffold |

> Note: this project uses `package:material_ui/material_ui.dart`, **not**
> `package:flutter/material.dart` — the Material library was decoupled from
> the framework. Keep imports consistent.

## Repository layout (target)

```
lib/
  main.dart            # app entry, role picker / routing
  theme/               # New Year theme: colors, typography, decorations
  api/                 # REST client (hosts, games, sessions), error mapping
  ws/                  # WebSocket client: connect, reconnect, message models
  sdui/                # SDUI view models + widget registry (7 primitives)
  features/
    host/              # auth, game CRUD, session control, history
    player/            # join by code, phone controller
    screen/            # TV display
  audio/               # sound name -> asset mapping
assets/
  sounds/              # tick, fail, win, reveal, story, timeout
docs/                  # architecture, API coverage, theme, roadmap
test/                  # widget + unit tests
```

## Build / run / verify

```bash
flutter pub get
flutter analyze        # must be clean
flutter test           # widget/unit tests
flutter run -d chrome  # dev against local backend
flutter build web --release --no-web-resources-cdn   # → backend WEB_DIR
# --no-web-resources-cdn: CanvasKit served locally, LAN parties work offline

# Backend (separate repo) must be running:
#   cd ~/Documents/funnygoon-game-api
#   podman compose -f compose.yaml up -d && cargo run
# Local API: http://localhost:8090  (dev host token: dev-host-token)
```

Server base URL is configurable at build time:
`flutter run --dart-define=API_BASE_URL=http://localhost:8090` (default).

## Conventions

- **Docs and code in English; all user-facing UI strings in Russian** (the
  backend's Lua content is Russian too).
- The client never hardcodes round logic. Rounds are rendered purely from
  SDUI `view.type`; unknown view types must degrade gracefully (fallback
  card), never crash.
- Host actions are opaque strings from `button_grid` ids (e.g. `award:<pid>`,
  `out:<pid>`, `plus:<pid>`) — forward them verbatim, don't parse semantics
  beyond what a control needs.
- Errors from REST come as `{ "error": { "code", "message" } }`; map codes to
  friendly Russian messages (409 room full, 429 rate limited, …).
- Reconnect is a first-class feature: persist `player_id` + reconnect token,
  rebuild UI from the `state` snapshot on reconnect.
- Keep widgets small and testable; SDUI widgets get golden/widget tests.

## Git workflow

- Commit after each completed, verified unit of work; tree must be green
  (`flutter analyze` + `flutter test`).
- Concise imperative commit messages (`Add SDUI button_grid widget`).
- Never commit build output, `.dart_tool/`, or real tokens.

## Do / Don't

- ✅ Render every SDUI primitive the backend emits (see docs/api-coverage.md).
- ✅ Keep the New Year theme centralized in `lib/theme/` (see docs/theme.md).
- ✅ Test reconnect and error paths, not just happy paths.
- ❌ Don't put game rules, scoring, or timers logic in the client — the server
  owns them (client countdowns are cosmetic only).
- ❌ Don't add rounds/screens per game module; the SDUI registry is generic.
- ❌ Don't switch back to `flutter/material.dart` imports.