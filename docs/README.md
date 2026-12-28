# FunnyGoon Game UI — Documentation

Flutter client for the FunnyGoon party-game framework. The backend
(`funnygoon-game-api`, separate repo) owns all game logic; this client renders
Server-Driven UI over WebSocket and calls the REST content API.

| Doc                              | Contents                                        |
|----------------------------------|-------------------------------------------------|
| [architecture.md](architecture.md) | Client architecture, roles, state, data flow   |
| [api-coverage.md](api-coverage.md) | Every backend endpoint / WS message → UI feature |
| [theme.md](theme.md)               | New Year visual theme: palette, typography, motion |
| [roadmap.md](roadmap.md)           | Implementation stages and status               |

Backend contracts (source of truth, in the API repo):
`docs/api.md` (REST), `docs/protocol.md` (WebSocket + SDUI),
`docs/architecture.md`, `docs/deploy.md`.

Contributor guidance: [../AGENTS.md](../AGENTS.md).