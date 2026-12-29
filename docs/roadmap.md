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

## Stage 2 — Host content: games + rooms ✅ (done)

- [x] Host dashboard: profile greeting, shortcuts (games / open room /
      history / new game), logout.
- [x] Game library: `GET /api/games` (public + own badges), playlist chips,
      edit/delete own games with confirm, empty/error/retry states.
- [x] Game editor: create/patch; rounds playlist builder (module picker with
      config hints, arbitrary module id, reorder/remove, per-round config
      JSON validation), `is_public`; slug locked on edit.
- [x] Open room: `POST /api/sessions` (game picker or free-play), big
      shareable room code + copy, lobby roster via `GET /api/sessions/{code}`
      (REST polling until WS lands in Stage 3).
- [x] Lobby controls: start, finish, abort (confirm), kick (confirm),
      manual ±100 score.
- [x] Session history: `GET /api/sessions` + sorted final scores (medals)
      from `state.final_scores`.
- [x] Tests: editor validation, library CRUD, lobby flows, history —
      42 tests green.

## Stage 3 — Realtime core: WS + SDUI registry ✅

- [x] WS client (`web_socket_channel`): role connect URL, heartbeat ping
      every 20 s, jittered exponential-backoff reconnect (0.5–30 s),
      connection status stream; rejected upgrades stop retrying.
- [x] Message models (sealed classes) for all 8 server / 3 client types;
      unknown types and malformed frames decode to a safe fallback.
- [x] `RoomStore`: state snapshot rebuild (incl. cached `view` — backend
      patched to replay the last SDUI view per audience on reconnect),
      render/scores/round/timer/sound/error handling, kick flag.
- [x] SDUI registry + all 7 widgets (text_display, text_input, button_grid,
      betting_control, timer, player_list, leaderboard) + unknown-type fallback.
- [x] Sound player: 6 bundled placeholder effects (ffmpeg tones), honours
      mute setting, failures never break the UI.
- [x] Tests: message parsing, registry rendering per primitive, reconnect
      rebuild, fake-server WS integration — 78 tests green.
- Connection banner widget lands with the role shells in Stage 4.

## Stage 4 — Three roles end-to-end ✅

- [x] **Player**: join form (code + name + emoji, preflight GET), controller
      shell, reconnect after lock/kill (persisted token), kicked handling,
      rejoin card on the landing.
- [x] **Screen**: TV shell (scaled typography, garland, snow), lobby roster,
      round banner (index/total), between-round leaderboard from `scores`,
      final podium on `finished`.
- [x] **Host remote**: REST polling replaced by the live WS connection;
      `button_grid` ids forwarded verbatim as `host_action`, betting flow
      (`side:<id>` buttons → host `text_input` → `resolve {text}`), manual
      score/kick mid-game, finish flow on `round.completed`.
- [x] Shared role shell: connection banner, transient-error snackbars,
      kick / room-closed exit overlays. Backend now broadcasts
      `room closed by host` on abort (backend commit `81c3397`).
- [x] Tests: role flows against a fake WS server (`test/ws/fake_ws_server.dart`
      + real-IO helpers), widget tests per role shell — 99 tests green.
- [ ] End-to-end manual script: all five rounds played through with 3+ phones
      (manual check against a running backend).

## Stage 5 — Polish + deploy

- [x] Error/edge polish: 409 full room, 429 rate limit, offline banners,
      empty states; settings sheet (sounds + reduce motion) on landing and
      host dashboard.
- [x] Web release build (`--no-web-resources-cdn` — CanvasKit served locally,
      no gstatic dependency on LAN) → backend `WEB_DIR`; SPA fallback, WS
      upgrade, `/metrics` and QR join verified through the Rust binary;
      backend deploy docs updated.
- [x] App icons + splash in theme (web favicon/manifest, Android adaptive
      icon + launch theme, iOS asset catalog + launch screen); app label
      «FunnyGoon». Android debug APK builds with LAN `API_BASE_URL`.
      iOS build blocked: full Xcode is not installed on this machine
      (`xcode-select` points at Command Line Tools) — run
      `flutter build ipa` after installing Xcode.
- [x] Host «Диагностика» page (`/metrics` parsed into friendly tiles);
      QR join code on host room card and TV lobby → `/?join=CODE` deep link
      opens the join form with the code prefilled.
- [x] Performance pass: snow particle budget (60/80 flakes, disabled by
      reduce-motion), TV layout checked at 1280×720 in Chrome.
- [ ] Manual party test: full game with 3+ real phones on LAN (see Stage 4
      manual script).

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