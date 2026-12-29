# Implementation Roadmap

Client-side stages. Backend stages 1–5 are done (REST, rooms, Lua engine, all
five rounds, hardening, web hosting) — see the API repo's `docs/roadmap.md`.

## Stage 0 — Setup ✅ (done)

- [x] Flutter scaffold verified (`flutter analyze`, `flutter test` green).
- [x] AGENTS.md + docs (architecture, API coverage, theme, roadmap).
- [x] Git repo initialized.

## Stage 1 — Foundation: theme + API client + landing ✅ (done)

- [x] `lib/theme/`: New Year palette, dark ColorScheme, FestiveColors
      extension, typography (Rubik, Cyrillic-capable), snow/garland decorations.
- [x] REST client (`http`): base URL via `--dart-define`, auth header,
      `ApiException` mapping; models for Host/Game/Session/Player.
- [x] `SessionStore` with `shared_preferences` (host token, player identity).
- [x] Landing / role picker (Screen / Host / Player) + server health chip
      (Screen/Player cards are placeholders until Stages 3–4).
- [x] Host onboarding: `POST /api/hosts`, token storage, `GET /api/hosts/me`
      validation on startup (revoked token is cleared).
- [x] Tests: API client (mock http), store persistence, landing + host auth
      widgets — 23 tests green.

## Stage 2 — Host content: games + rooms

- [ ] Game library: `GET /api/games` (public + own), details view.
- [ ] Game editor: create/patch/delete; rounds playlist builder (module
      picker, per-round config: timers, question overrides), `is_public`.
- [ ] Open room: `POST /api/sessions` (with game or free-play), room code
      display (big, shareable), lobby roster via `GET /api/sessions/{code}`.
- [ ] Lobby controls: start, abort, kick, manual ± score.
- [ ] Session history: `GET /api/sessions` + final scores view.
- [ ] Tests: editor validation, lobby flows against mocked API.

## Stage 3 — Realtime core: WS + SDUI registry

- [ ] WS client (`web_socket_channel`): role connect, heartbeat ping/pong,
      exponential-backoff reconnect, connection banner.
- [ ] Message models (sealed classes) for all 8 server / 3 client types.
- [ ] `RoomStore`: state snapshot rebuild, render/scores/round/timer handling.
- [ ] SDUI registry + all 7 widgets (text_display, text_input, button_grid,
      betting_control, timer, player_list, leaderboard) + unknown-type fallback.
- [ ] Sound player: 6 bundled effects, mute setting.
- [ ] Tests: message parsing, registry rendering per primitive, reconnect
      rebuild, fake-server WS integration.

## Stage 4 — Three roles end-to-end

- [ ] **Player**: join form (code + name + emoji, preflight GET), controller
      shell, reconnect after lock/kill (persisted token), kicked handling.
- [ ] **Screen**: TV shell (scaled typography, garland, snow), lobby roster,
      round banner (index/total), between-round leaderboard from `scores`,
      final podium on `finished`.
- [ ] **Host remote**: live `button_grid` forwarding, betting flow (`side:<id>`
      buttons → host `text_input` → `resolve {text}`), manual score/kick
      mid-game, finish flow on `round.completed`.
- [ ] End-to-end manual script: all five rounds played through with 3+ phones.
- [ ] Tests: role flows with a fake WS server; widget tests per role shell.

## Stage 5 — Polish + deploy

- [ ] Error/edge polish: 409 full room, 429 rate limit, offline banners,
      empty states, reduce-motion setting.
- [ ] Web release build → backend `WEB_DIR`; verify SPA fallback + WS through
      the Rust binary; update backend deploy docs if needed.
- [ ] Android/iOS smoke builds (LAN `API_BASE_URL`), app icons + splash in theme.
- [ ] Optional: host «Диагностика» page (`/metrics`), QR code for room join.
- [ ] Performance pass: snow particle budget, TV 720p/1080p layout check.

## Decisions (confirmed)

- **Platform**: Web first (Chrome), mobile later.
- **State**: `provider` + ChangeNotifier.
- **Backend gaps**: fixed directly in `funnygoon-game-api` (commit `6145090`:
  lobby snapshot + betting side/number flow).
- **Sounds**: generate simple placeholder effects, replace later.
- **Font**: Rubik (Cyrillic-capable, rounded).

## Later / depends on backend

- [ ] Accounts/moderation UI when backend adds them.
- [ ] Optional: backend emits `leaderboard` views directly (client already
      renders `scores` as a leaderboard).