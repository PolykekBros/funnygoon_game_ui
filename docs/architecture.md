# Client Architecture

## Principle: the client is a renderer

The backend is game-agnostic (rounds are Lua scripts) and pushes **Server-Driven
UI**: JSON `view` objects describing one of seven primitives. The client ships
a fixed widget registry for those primitives and knows **nothing** about round
rules, scoring, or phase sequencing. New rounds on the server never require a
client rebuild.

```mermaid
flowchart LR
    subgraph Client["Flutter app (this repo)"]
        ROUTER["Role routing\nscreen / host / player"]
        REST["REST client\nhosts · games · sessions"]
        WS["WS client\nreconnect + heartbeat"]
        STORE["Room state\nscores · round · timer · current view"]
        SDUI["SDUI registry\n7 view widgets"]
        AUDIO["Sound player\ntick · fail · win · …"]
        THEME["New Year theme"]
    end

    API["funnygoon-game-api\nhttp://localhost:8090"]

    ROUTER --> REST
    ROUTER --> WS
    REST -- "Bearer host token /\nreconnect token" --> API
    WS -- "player_action / host_action / ping" --> API
    API -- "state · render · scores · round · timer · sound · error · pong" --> WS
    WS --> STORE
    STORE --> SDUI
    WS --> AUDIO
    THEME --> SDUI
```

## One app, three roles

The app opens with a role picker (New Year landing):

| Role   | Entry flow                                                        | Auth                          |
|--------|-------------------------------------------------------------------|-------------------------------|
| Screen | «Экран» → enter room code → full-screen TV view                    | none                          |
| Host   | «Ведущий» → register/login (display name → token) → dashboard      | host bearer token             |
| Player | «Игрок» → room code + name + emoji → join → phone controller       | player reconnect token        |

All three roles share the same WS client, SDUI registry, and theme; they
differ only in entry flow, chrome (layout scale), and which messages they act
on (`render.target` filtering is done server-side, but the client also guards).

## Layers

```
lib/
  main.dart          # MaterialApp + theme + role routing
  theme/             # palette, TextTheme, decorations (snow, garlands)
  api/
    api_client.dart  # base URL, JSON, auth header, ApiError mapping
    hosts_api.dart   # POST /api/hosts, GET /api/hosts/me
    games_api.dart   # game CRUD
    sessions_api.dart# room lifecycle, join, score, kick
    models.dart      # Host, Game, RoundSpec, Session, Player, ScoreEntry
  ws/
    ws_client.dart   # connect(role, code, token…), auto-reconnect, ping
    messages.dart    # sealed ServerMessage / ClientMessage (de)serialization
  state/
    session_store.dart # host token, current session, player identity (persisted)
    room_store.dart    # live room: view per target, scores, round info, timer
  sdui/
    view.dart        # SduiView parsing (type + fields, tolerant of unknowns)
    registry.dart    # type -> widget builder, fallback card
    widgets/         # text_display, text_input, button_grid, betting_control,
                     # timer, player_list, leaderboard
  features/
    landing/         # role picker
    host/            # auth, games list/editor, lobby control, history, remote
    player/          # join form, controller shell
    screen/          # TV shell (big typography, ambient snow)
  audio/
    sound_player.dart# name -> bundled asset, volume/mute setting
```

### State management

`provider` + `ChangeNotifier`, two stores:

- **SessionStore** (persistent): host token + profile, player identity
  (`player_id`, reconnect token, room code, name, emoji), settings (sound,
  API URL override). Backed by `shared_preferences`.
- **RoomStore** (live, per connection): latest `render` view for my role,
  `scores` list, current `round` info (module, index/total, event), countdown
  derived from the last `timer` message, connection status. Rebuilt from the
  `state` snapshot on (re)connect.

### WebSocket lifecycle

1. Connect `ws://…/ws/{code}?role=…[&token=…][&player_id=…]`.
2. On open: server sends a `state` snapshot → RoomStore rebuild.
3. Heartbeat: send `ping` every ~20 s; expect `pong`; otherwise reconnect.
4. On drop: exponential backoff (1s → 2s → 4s … cap 15s), reuse the same
   credentials; UI shows a «Переподключение…» banner, keeps last known state.
5. Outgoing actions are throttled client-side below the server limit
   (10 msg/s sustained) — debounce text submits, disable buttons while pending.

### Timers

The server is authoritative (`timer` message = seconds remaining, round ends
server-side). The client renders a local cosmetic countdown from the last
`timer` value; it never ends rounds or submits on timeout by itself.

### Error handling

- REST: `{error:{code,message}}` → typed `ApiException`; UI maps codes to
  Russian messages (`not_found`, `conflict` room full / already started,
  `rate_limited`, `unauthorized`).
- WS `error` message → non-blocking toast/snackbar; `kicked by host` →
  return the player to the landing with a notice.

## Deployment

Primary target is **Flutter Web**:
`flutter build web --release --no-web-resources-cdn`, copy `build/web/` into
the backend's `WEB_DIR` — the Rust binary serves it with SPA fallback (single
container). `--no-web-resources-cdn` bundles CanvasKit locally so LAN/offline
parties don't depend on gstatic.com. Android/iOS builds use the same code
with a reachable `API_BASE_URL` (LAN IP or public host).

**QR join**: the host room card and TV lobby show a QR encoding
`<page origin>/?join=CODE`. On startup `main.dart` reads the `?join=` query
parameter and the landing page pushes the join form with the code prefilled,
so guests scan → land straight on «Войти в комнату».