# GEIGER

Real-time robot strategy for iPhone, Android and macOS. Dieselpunk countryside split into four
seasons, four factions of walking machines. Build robots part by part, seize factories, take every
enemy base.

![Godot build](docs/screenshots/29-godot-generated-materials.png)

## Two builds, one game

| | Godot 4 (`godot/`) | Web prototype (`src/`) |
|---|---|---|
| Status | main line, playable | first prototype, playable |
| Renderer | Godot 4.8 Forward+ (desktop), Mobile (phones) | three.js in a Capacitor WebView |
| Player controls | touch and mouse: assembly bay with 3D preview, selection, orders, minimap, menus | same |
| Platforms | iOS and Android presets (debug-signed); macOS preset pending | iOS, Android, macOS (Mac Catalyst) |
| Not yet ported | sound and music | — |

The Godot build replaces the web prototype.

## How it plays

- **Assembly bay**: pick a chassis (legs, tracks, hover jets), any mix of weapons (autocannon,
  rockets, lance) and optional modules (fusion charge, targeting computer). A live 3D preview shows
  the robot before you build it.
- **Economy**: every captured factory pays out each day: general credits plus its own part type.
- **Orders**: capture, hunt, assault, guard; tap the ground to move, an enemy to attack, a
  structure to capture.
- **Win** by holding every base.
- **Difficulty**: *Calm*, or *Normal*, which adapts to the player: it eases off when you struggle
  or get stuck and ramps up while you are winning.
- **Maps are generated every match** with 180° rotational symmetry: home bases in opposite corners,
  one factory of every kind in each backyard, neutral bases and bonus factories in the contested
  middle, mountains that split the field into lanes.

## Factions and seasons

Each match picks a random faction for the player. The map has four season quadrants; each faction's
home sits in its own season. Every faction can build every chassis, each with its own hull.

| Faction | Season | Machines | Architecture |
|---|---|---|---|
| Hoarfrost Pact | winter | low, wide sealed hulls, broad feet | insulated bunkers, steep roofs |
| Stiltborn | spring | survey cabins on long articulated legs | raised timber/steel platforms |
| Ironmark Union | summer | upright tractor-like bipeds, radiators | brick engine works, gantry cranes |
| Kettle Clans | autumn | hunched boilers, reverse-knee legs, copper pipes | copper boilers, round tanks, flues |

## Art rules

- **No procedural textures.** Surfaces come from AI-generated texture sheets
  (`godot/assets/textures/generated/*_atlas.png`), sliced losslessly into albedo, normal, height and
  roughness maps by `godot/tools/extract_texture_sheets.gd`. A few older materials still use noise
  and are being replaced.
- Models are built from primitives in code (`godot/scripts/render/`) and merged per material.
- Agent guidelines for art, construction parity and mobile UI: `AGENTS.md`, `.agents/skills/`.

## Godot layout

| Path | What |
|---|---|
| `godot/scripts/core` | config and balance, seeded RNG, data types, robot designs, factions |
| `godot/scripts/map` | map generator, placement, A* pathfinding per chassis |
| `godot/scripts/sim` | deterministic 30 Hz simulation: robots, combat, economy, orders, commander AI, adaptive director |
| `godot/scripts/game` | one match (`match.gd`), tap picking and the player's orders (`command.gd`) |
| `godot/scripts/ui` | HUD, minimap, assembly bay and 3D preview, order panel, menus, shared theme |
| `godot/scripts/render` | terrain heightfield, seasons, vegetation, robots, buildings, materials, camera, environment |
| `godot/shaders` | terrain, water/ice, grass, foliage, flag |
| `godot/scripts/art_gallery.gd` | turntable of every faction robot and building |
| `godot/tests` | headless simulation and art-budget tests |

## Godot: run and test

Godot 4.8 is expected at `~/Applications/Godot.app`.

```bash
alias godot=~/Applications/Godot.app/Contents/MacOS/Godot
```

```bash
godot --path godot                                   # open a match
godot --path godot -- --demo                         # AI vs AI, fast-forward
godot --path godot -- --shot=out.png --shot-after=90 --look=base
godot --path godot -- --ui=bay --shot=out.png        # open the bay (also: orders, pause, menu)
godot --path godot -- --ui=playtest                  # plays the opening through real taps
godot --path godot res://scenes/art_gallery.tscn     # robot and building gallery
```

```bash
godot --headless --path godot --script res://tests/sim_test.gd -- 20 2   # 20 maps, 2 matches
godot --headless --path godot --script res://tests/art_test.gd           # 360 robot builds, triangle budgets
```

iOS build and install on a connected iPhone (signing team set in `godot/export_presets.cfg`):

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer godot --headless --path godot --export-debug iOS ../build/ios/GEIGER.ipa
```

```bash
xcrun devicectl device install app --device <device-id> build/ios/GEIGER.ipa
```

Android APK (needs the SDK, Android Studio's JBR and `~/.android/debug.keystore` in Godot's editor settings):

```bash
godot --headless --path godot --export-debug Android ../build/android/GEIGER.apk
```

After adding a file with a new `class_name`, run `godot --headless --path godot --import` once.

## Web prototype

All code is shared TypeScript in `src/`; the native shells only host a full-screen WebView
(`ios/`, `android/`).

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

Screenshots of every milestone: `docs/screenshots/`.
