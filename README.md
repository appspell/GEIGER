# GEIGER

Real-time robot strategy for iPhone, Android and macOS. Dieselpunk countryside split into four
seasons, four factions of walking machines. You and three rival commanders build robots part by
part, seize factories and fight over every base.

![Four-faction match](docs/screenshots/46-gameplay-materials.png)

## Two builds, one game

| | Godot 4 (`godot/`) | Web prototype (`src/`) |
|---|---|---|
| Status | main line, playable | first prototype, frozen |
| Players | you + 3 AI, free-for-all | you + 1 AI |
| Renderer | Godot 4.8 Forward+ (desktop), Mobile (phones) | three.js in a Capacitor WebView |
| Controls | touch and mouse: assembly bay with 3D preview, selection, orders, minimap, menus | same |
| Platforms | iOS and Android presets (debug-signed); macOS preset pending | iOS, Android, macOS (Mac Catalyst) |
| Not yet in Godot | sound and music | — |

The Godot build replaces the web prototype; the rules below are the Godot ones.

## How it plays

- **Four commanders.** Each corner of the map is a faction's home and season. Factions are dealt at
  random every match; side 0 (bottom-left) is always you. Everyone fights everyone.
- **Assembly bay** (tap your base): one chassis, any mix of weapons, optional modules, first order.
  A live 3D preview shows the robot. The bay stays open after BUILD.
- **Chassis decide speed and terrain.**

  | Chassis | Speed | Rocks | Water | Armour |
  |---|---|---|---|---|
  | Strider legs | slow | no | wades (slow) | light |
  | Crawler tracks | medium | yes, slowly | no | heavy |
  | Skimmer hover | fast | yes | yes | thin |

  Mountains stop everything. Maps always leave a route for legs and for tracks to every building.
- **Factories matter.** Each makes 2 parts of its type a day (plus 1 credit). Parts in stock are
  used first; missing parts cost credits at 1.5×. Lance, fusion charge and targeting computer need
  a factory of that type to be fitted at all. A floating pictogram shows what each factory makes.
- **Capture takes time.** A robot alone takes a factory in 10 s, a base in 22 s; up to two helpers
  add half each. On a contested pad the side with more robots makes progress; a tie freezes it.
- **Veterans.** Robots rank up (I–III) by finished captures (capture faster, green +) and by kills
  (more damage and accuracy, gold ▲).
- **Defences.** Upgrade a citadel turret to Mk II / Mk III in the bay. Raise a tower on one of your
  factories (max 3, weaker than a citadel, lost if the factory falls) from the factory card.
- **Hazards.** Rare and announced, never at home bases: lightning storms (strikes marked by red
  rings), earth tremors (robots crawl, captures reset), blizzards (everyone slower, shorter range).
- **Win** by taking every base, or by holding 65% of all buildings for 150 s. Lose when your last
  base falls. Sides without bases drop out and their factories fall neutral.
- **Difficulty.** *Calm*: easy rivals. *Normal*: adapts to you, comparing you with the average
  rival; it eases off when you struggle and presses harder (all three turn on you) while you lead.
- **Maps are generated every match**, 80–92 tiles, symmetric under 90° turns so every corner is
  equally fair.

## Factions and seasons

Every faction can build every chassis, each with its own hull and running gear.

| Faction | Season | Machines | Architecture |
|---|---|---|---|
| Hoarfrost Pact | winter | low, wide sealed hulls, broad feet | insulated bunkers, steep roofs |
| Stiltborn | spring | survey cabins on long articulated legs | raised timber/steel platforms |
| Ironmark Union | summer | upright tractor-like bipeds, radiators | brick engine works, gantry cranes |
| Kettle Clans | autumn | hunched boilers, reverse-knee legs, copper pipes | copper boilers, round tanks, flues |

Team colours: you cyan, rivals red, violet and amber.

## Art rules

- **No procedural textures.** Surfaces come from AI-generated texture sheets
  (`godot/assets/textures/generated/`), sliced into albedo, normal, height and roughness maps by
  `godot/tools/extract_texture_sheets.gd`. Smoke, fire, flashes and snowflakes are Kenney CC0 raster
  art (`godot/assets/textures/fx/README.md`). Provenance and HDR notes: `docs/art/TEXTURES.md`.
- Models are built from primitives in code (`godot/scripts/render/`) and merged per material.
- Agent guidelines for art, construction rules and mobile UI: `AGENTS.md`, `.agents/skills/`.
- Change history for Claude and Codex: `docs/art/WORK_LOG.md`.

## Godot layout

| Path | What |
|---|---|
| `godot/scripts/core` | config and balance, seeded RNG, data types, robot designs, factions |
| `godot/scripts/map` | map generator (4-fold symmetric), placement, A* pathfinding per chassis |
| `godot/scripts/sim` | deterministic 30 Hz simulation: robots, combat, economy, orders, hazards, commander AI, adaptive director |
| `godot/scripts/game` | one match (`match.gd`), tap picking and the player's orders (`command.gd`) |
| `godot/scripts/ui` | HUD, minimap, assembly bay and 3D preview, order panel, menus, shared theme |
| `godot/scripts/render` | terrain, seasons, vegetation, robots, buildings, factory pictograms, effects, track marks, camera, environment |
| `godot/shaders` | terrain, water/ice, grass, foliage, flag, snowflakes, health bars |
| `godot/scripts/art_gallery.gd` | turntable of every faction robot and building |
| `godot/tests` | headless simulation, art-budget, effects and four-AI diagnostic tests |

## Godot: run and test

Godot 4.8 is expected at `~/Applications/Godot.app`.

```bash
alias godot=~/Applications/Godot.app/Contents/MacOS/Godot
```

```bash
godot --path godot                                   # start menu, then a match
godot --path godot -- --demo                         # AI vs AI, fast-forwarded 75 s (--demo-time=N)
godot --path godot -- --shot=out.png --shot-after=6 --look=base
godot --path godot -- --ui=bay --shot=out.png        # also: orders, pause, menu, bay2, playtest, tracks
godot --path godot -- --ui=storm                     # force a hazard: storm, tremor, blizzard
godot --path godot -- --demo --dist=60               # far view of the map centre
godot --path godot res://scenes/art_gallery.tscn     # robot and building gallery
```

```bash
godot --headless --path godot --script res://tests/sim_test.gd -- 20 4   # 20 maps, 4 four-AI matches
godot --headless --path godot --script res://tests/art_test.gd           # 360 robot builds, triangle budgets
godot --headless --path godot --script res://tests/fx_test.gd            # effect textures, caps, lifetimes
godot --headless --path godot --script res://tests/ffa_diag.gd           # one four-AI match, status every 2 min
```

iOS build and install on a connected iPhone (signing team set in `godot/export_presets.cfg`):

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer godot --headless --path godot --export-debug iOS ../build/ios/GEIGER.ipa
```

```bash
xcrun devicectl device install app --device <device-id> build/ios/GEIGER.ipa
```

Android APK (Godot's editor settings point to the Android SDK, Android Studio's JBR and
`~/.android/debug.keystore`):

```bash
godot --headless --path godot --export-debug Android ../build/android/GEIGER.apk
```

After adding a file with a new `class_name`, run `godot --headless --path godot --import` once.

## Web prototype

All code is shared TypeScript in `src/`; the native shells only host a full-screen WebView
(`ios/`, `android/`). It keeps the original two-player rules.

```bash
npm install
npm run dev            # browser at http://localhost:5173
npm run simtest        # map + AI-vs-AI checks
```

```bash
npm run build && npx cap sync
```

- iOS / macOS: open `ios/App/App.xcworkspace` in Xcode. `pod install` needs
  `LANG=en_US.UTF-8`, and Xcode tools need `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.
- Android: `cd android && ./gradlew assembleDebug`.

## Progress

Screenshots and clips of every milestone: `docs/screenshots/` (latest gameplay clip:
`49-gameplay-art-review.mp4`).
