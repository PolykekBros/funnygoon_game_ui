# API Coverage

Every backend endpoint and WS message mapped to a client feature. Source of
truth: `funnygoon-game-api/docs/api.md` and `docs/protocol.md` (verified
against `src/api/mod.rs`). Base URL `http://localhost:8090`.

Legend: 🔒 host bearer token · opt = optional auth · S/H/P = screen/host/player.

## REST

### Health & observability

| Endpoint      | Auth | Client feature                                                        |
|---------------|------|-----------------------------------------------------------------------|
| `GET /healthz`| —    | Landing «сервер доступен» indicator; connection preflight             |
| `GET /metrics`| —    | Host dashboard → «Диагностика» (optional, dev-only raw Prometheus view) |

### Hosts

| Endpoint          | Auth | Client feature                                                     |
|-------------------|------|--------------------------------------------------------------------|
| `POST /api/hosts` | —    | Host onboarding: display name → token shown once, stored locally    |
| `GET /api/hosts/me`| 🔒  | Validate stored token on app start; profile chip in host dashboard  |

### Games (content CRUD)

| Endpoint               | Auth | Client feature                                                  |
|------------------------|------|-----------------------------------------------------------------|
| `GET /api/games`       | opt  | Host: game library (public + own); picker when opening a room    |
| `GET /api/games/{id}`  | opt  | Game details / editor preload; lobby shows playlist              |
| `POST /api/games`      | 🔒   | Game editor: slug, title, description, is_public, rounds playlist (module picker + per-round form: questions, timers, scoring, toggles) |
| `PATCH /api/games/{id}`| 🔒   | Edit own game (subset of fields)                                 |
| `DELETE /api/games/{id}`| 🔒  | Delete own game (confirm dialog)                                 |

Known round modules for the picker: `funniest_answer`, `guess_the_answer`,
`betting`, `truth_or_lie`, `word_blitz` (+ `ping_pong` test round). Each known
module gets typed form controls (see `lib/features/host/round_modules.dart`),
including a custom question list built into `config.questions: [{text}]`.
Untouched defaults are omitted from the payload — the server owns them.
The picker is a convenience — the editor must also accept an arbitrary
module id (raw JSON config fallback with inline validation).

### Sessions (rooms & history)

| Endpoint                                        | Auth | Client feature                                            |
|-------------------------------------------------|------|-----------------------------------------------------------|
| `POST /api/sessions`                            | 🔒   | Host: «Открыть комнату» (game or free-play lobby) → room code |
| `GET /api/sessions`                             | 🔒   | Host: session history with status + final scores           |
| `GET /api/sessions/{code}`                      | —    | Player join preflight (room exists, status, roster); screen lobby |
| `POST /api/sessions/{code}/join`                | —    | Player join: name + emoji → `player_id` + reconnect token (persisted) |
| `POST /api/sessions/{code}/start`               | 🔒   | Host lobby: «Начать игру»                                  |
| `POST /api/sessions/{code}/finish`              | 🔒   | Host: «Завершить игру» (after `round.completed` or anytime) → persist scores |
| `DELETE /api/sessions/{code}`                   | 🔒   | Host: abort room (confirm)                                 |
| `POST /api/sessions/{code}/players/{pid}/score` | 🔒   | Host lobby/remote: manual ± score (`{delta}`); works mid-game |
| `DELETE /api/sessions/{code}/players/{pid}`     | 🔒   | Host: kick player (204)                                    |

Status flow: `lobby → running → finished | aborted`. Join is allowed in
`lobby` and `running` (late join); capacity 12 → 409 «Комната заполнена».

## WebSocket

`GET /ws/{code}?role=screen|host|player[&token=…][&player_id=…]`

### Client → server

| Message         | Sent by | UI trigger                                                        |
|-----------------|---------|-------------------------------------------------------------------|
| `player_action` | P       | SDUI controls: text submit `{text}`, vote/choice `{choice}`, bet `{stake, guess}` |
| `host_action`   | H       | `button_grid` ids forwarded verbatim (`show`, `next`, `vote`, `end_vote`, `reveal`, `award:<pid>`, `stake`, `resolve`, `truth`, `lie`, `plus:<pid>`, `minus:<pid>`, `out:<pid>`, `reset`, `finish`) |
| `ping`          | all     | Heartbeat every ~20 s                                             |

### Server → client

| Message  | Audience        | Client handling                                                  |
|----------|-----------------|------------------------------------------------------------------|
| `state`  | reconnecting client | Rebuild RoomStore. Lobby: `{status: "lobby", scores[]}`. Running/finished: `{status, round_index, total_rounds, module, scores[], view}` — `view` is the cached last SDUI view for my role (null between rounds) |
| `render` | per `target`    | Replace current SDUI view for my role                             |
| `scores` | everyone        | Update roster/leaderboard (lobby joins, between rounds, adjustments) |
| `round`  | everyone        | `started` (module, index, total) → round banner; `completed` → leaderboard + host «Завершить игру»; `finished` → final screen |
| `timer`  | everyone        | Cosmetic countdown (server authoritative)                        |
| `sound`  | everyone        | Play bundled asset by name                                       |
| `error`  | everyone/targeted | Toast; `kicked by host` → exit to landing                       |
| `pong`   | everyone        | Heartbeat ack                                                    |

## SDUI primitives → widgets

| `view.type`       | Fields (as emitted by shipped rounds)                          | Widget / action                                     |
|-------------------|----------------------------------------------------------------|-----------------------------------------------------|
| `text_display`    | `title`, `text`                                                 | Card; no action                                     |
| `text_input`      | `prompt`, `max_length`                                          | TextField + submit → `player_action {text}`         |
| `button_grid`     | `buttons: [{id, label}]`                                        | Grid; tap → `player_action {choice: id}` (P) or `host_action id` (H) |
| `betting_control` | `min`, `max`, `bank`, `max_number`, `prompt`                    | Stake slider + number picker → `player_action {stake, guess}` |
| `timer`           | `seconds`                                                       | Countdown ring (also driven by top-level `timer` msg) |
| `player_list`     | `title?`, `players: [{id, name, emoji, is_active}]`             | Avatar grid, inactive dimmed                        |
| `leaderboard`     | `scores: [{player_id, name, score}]`                            | Ranked podium list                                  |

Unknown `view.type` → fallback card with title/text if present (never crash).

### Per-round flows (rendered generically, listed for test plans)

| Module             | Player payloads                              | Host actions (button ids)                          |
|--------------------|----------------------------------------------|----------------------------------------------------|
| `funniest_answer`  | `{text}`; `{choice: owner_id}`               | `show`, `next`, `vote`, `end_vote`, `finish`        |
| `guess_the_answer` | `{text}`                                     | `show`, `reveal`, `award:<pid>`, `next`, `finish`   |
| `betting`          | `{choice: "a"\|"b"}`; `{stake, guess}`       | `stake`, `side:<id>` → host `text_input` → `resolve {text}`, `finish` (direct `resolve {number, side}` also supported) |
| `truth_or_lie`     | `{choice: "truth"\|"lie"}`                   | `vote`, `truth`, `lie`, `plus:<pid>`, `minus:<pid>`, `next`, `finish` |
| `word_blitz`       | — (idle phone)                               | `out:<pid>`, `reset`, `finish`                      |

## Sounds

Server emits `sound {name}`; client bundles assets for: `tick`, `fail`, `win`,
`reveal`, `story`, `timeout` (docs list all six; shipped Lua currently uses
`tick`, `fail`, `win`, `story`, `timeout`). Unknown names are ignored silently.

## Known gaps / questions

1. ~~**Lobby snapshot missing**~~ — **fixed in backend** (`6145090`): the WS
   handler now sends `{status: "lobby", scores}` on connect for all roles.
2. ~~**Betting `resolve` payload**~~ — **fixed in backend** (`6145090`): the
   host gets «Победило: <сторона» buttons (`side:<id>`), then a `text_input`
   for the actual number; the client submits `resolve {text}`. Direct
   `resolve {number, side}` remains supported.
3. **`leaderboard` primitive never emitted** by shipped rounds (results come
   as `text_display` + `scores` messages). Client renders the `scores`
   message as a leaderboard between rounds; the primitive is still supported.
4. **No room-list endpoint for players** — join is by code only (by design).
5. **`round.completed` on empty playlist**: free-play lobby (`game_id: null`)
   starts with zero rounds → immediately `completed`. Host UI should warn
   when starting without a game.