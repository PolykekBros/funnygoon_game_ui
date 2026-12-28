# New Year Theme

Night of December 31st: a dark winter sky, warm garland lights, Santa red,
fir-tree green, gold tinsel and snow. The theme is festive but readable —
this is a party game played in a dim room on a big TV and small phones.

## Palette

Centralized in `lib/theme/` (`AppPalette`), exposed via a dark `ColorScheme`
+ a `ThemeExtension<FestiveColors>` for the extras.

| Token            | Hex       | Role                                                        |
|------------------|-----------|-------------------------------------------------------------|
| `night`          | `#0B0F1A` | Scaffold background — near-black winter night               |
| `nightSurface`   | `#141A2A` | Cards, dialogs, panels                                      |
| `nightOutline`   | `#2A3350` | Borders, dividers (frost blue)                              |
| `santaRed`       | `#E53935` | Primary: main buttons, active states, Santa clothes         |
| `santaRedDeep`   | `#B71C1C` | Pressed/gradient end, destructive actions                   |
| `firGreen`       | `#2E7D32` | Secondary: success, «правда», confirm, Christmas tree       |
| `firGreenBright` | `#66BB6A` | Highlights on green, timer «safe» zone                      |
| `gold`           | `#FFC94D` | Tertiary: scores, stars, winner podium, tinsel              |
| `snow`           | `#F4F7FB` | Primary text on dark                                        |
| `snowMuted`      | `#AAB4C8` | Secondary text, hints                                       |
| `iceBlue`        | `#7EC8E3` | Info accents, snowflakes, links                             |
| `garlandPink`    | `#FF6FA5` | Decorative garland bulb (decoration only)                   |
| `danger`         | `#FF5252` | Errors, kick, «ложь», timer critical                        |

Semantic mapping (Material 3, dark):
`primary = santaRed`, `secondary = firGreen`, `tertiary = gold`,
`error = danger`, `surface = nightSurface`, `onSurface = snow`.

Role accents: Screen = gold ambience, Host = santaRed chrome, Player =
firGreen chrome — so the three devices are instantly distinguishable.

## Typography

- Display/headlines: a rounded festive face (e.g. *Rubik* / *Nunito* ExtraBold;
  Cyrillic support required — all UI text is Russian).
- Body: same family regular/medium for coherence.
- Screen role scales headlines ×1.6–2.0 (TV distance); Player keeps compact
  16–18 sp body with big touch targets (≥48 dp).

## Decorations & motion (cheap, GPU-friendly)

- **Snowfall**: light particle overlay on landing + screen role (CustomPainter,
  ~60 flakes, pauses when app is backgrounded; off on player phones by default).
- **Garland**: a string of glowing bulbs along the top of the screen shell;
  bulbs softly pulse between red/gold/green/iceBlue. Static on low-end.
- **Winner moment**: gold confetti burst + podium on `round.finished`.
- **Timer**: circular ring, green → gold → red as seconds run out; pulse on
  last 5 s synced with `tick` sound.
- Buttons: subtle glow shadow in primary color; pressed = deeper red.
- All motion respects «Уменьшить анимации» setting (and OS reduce-motion).

## Iconography & imagery

- Material icons + emoji avatars (players already pick emoji on join).
- Festive emoji accents: 🎄 🎅 ❄️ ✨ 🎁 used sparingly in titles/empty states.
- Default player emoji suggestions: 🎅 🤶 🦌 ⛄ 🎄 🦊 🐧 🎁.

## Sound

Bundled short effects mapped from server `sound` messages: `tick`, `fail`,
`win`, `reveal`, `story`, `timeout`. Mute toggle in settings; screen role
defaults to sound on, player phones to vibrate+quiet.

## Accessibility

- Contrast: all text tokens ≥ 4.5:1 on their surfaces (snow on night ≈ 15:1).
- Never encode meaning by color alone (truth/lie buttons also carry labels/icons).
- Respect text scaling; screen role layout tested at 1080p and 720p.