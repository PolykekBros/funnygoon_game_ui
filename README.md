# FunnyGoon Game UI

Flutter client for **FunnyGoon**, a Jackbox-style party game. One app, three
roles: **Screen** (TV), **Host** (remote), **Player** (phone). The client is a
renderer of Server-Driven UI pushed by the backend (`funnygoon-game-api`,
separate repo: Rust + Lua + PostgreSQL); all game rules live on the server.

🎄 Visual theme: New Year night — dark sky, Santa red, fir green, gold lights.
See [docs/theme.md](docs/theme.md).

## Quick start

```bash
# 1. Run the backend (separate repo)
cd ~/Documents/funnygoon-game-api
podman compose -f compose.yaml up -d
cargo run                      # API on http://localhost:8090

# 2. Run the client
cd ~/Documents/funnygoon_game_ui
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8090

# Verify
flutter analyze
flutter test

# Release web build (served by the backend via WEB_DIR;
# CanvasKit bundled locally so LAN parties work without internet)
flutter build web --release --no-web-resources-cdn
```

## Documentation

- [docs/architecture.md](docs/architecture.md) — layers, roles, state, WS lifecycle
- [docs/api-coverage.md](docs/api-coverage.md) — every endpoint & message → UI feature
- [docs/theme.md](docs/theme.md) — New Year palette, typography, motion
- [docs/roadmap.md](docs/roadmap.md) — implementation stages
- [AGENTS.md](AGENTS.md) — contributor / AI-agent guidance

## Status

Stages 0–5 implemented: theme + API client → host content → realtime SDUI
core → three roles → polish + deploy (settings, QR join, diagnostics, themed
icons/splash). Remaining: a manual party test with real phones — see the
[roadmap](docs/roadmap.md).
