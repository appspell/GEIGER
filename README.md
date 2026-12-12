# GEIGER

Real-time robot strategy for iPhone, Android and macOS, set in a retro-atomic wasteland.
Build robots part by part, seize factories, take every enemy base.

## How it plays

- **Assembly bay**: tap your base, pick a chassis (legs, tracks, hover jets), any mix of weapons
  (autocannon, rockets, lance) and optional modules (fusion charge, targeting computer). A live 3D
  preview shows the robot before you build it.
- **Economy**: every captured factory pays out each day: general credits plus its own part type.
- **Orders**: capture, hunt, assault, guard; tap the ground to move, an enemy to attack, a structure to capture.
- **Win** by holding every base.
- **Difficulty**: *Calm*, or *Normal*, which adapts to the player: it eases off when you struggle or get
  stuck and ramps up while you are winning (see `src/sim/director.ts`).
- **Maps are generated every match** with 180° rotational symmetry: home bases in opposite corners, one
  factory of every kind in each backyard, neutral bases and bonus factories in the contested middle,
  mesas and toxic pools that split the field into lanes (see `src/map/`).

## Architecture

All game code is shared TypeScript in `src/`; the native shells only host a full-screen WebView.

| Path | What |
|---|---|
| `src/core` | types, balance numbers, seeded RNG |
| `src/map` | procedural map generator, placement rules, A* pathfinding |
| `src/sim` | deterministic simulation: robots, combat, capture, economy, enemy AI, adaptive director |
| `src/render` | three.js scene, terrain/sludge shaders, PBR robot models, effects, post-processing |
| `src/ui` | HUD, assembly bay, menus (retro terminal style) |
| `src/audio` | procedural old-radio swing music and sound effects (WebAudio) |
| `ios/` | Capacitor iOS project; the same target builds for macOS via Mac Catalyst |
| `android/` | Capacitor Android project |
| `tests/` | headless checks: map invariants, AI-vs-AI matches, adaptive difficulty |

Platform-specific code is limited to orientation/full-screen settings (`Info.plist`,
`AndroidManifest.xml`, `MainActivity.java`).

## Develop

```bash
npm install
npm run dev            # browser at http://localhost:5173
npm run simtest        # map + AI-vs-AI checks
npx tsx tests/adaptive.ts
```

## Build

```bash
npm run build && npx cap sync
# iOS / macOS (Mac Catalyst): open ios/App/App.xcworkspace in Xcode
# Android: cd android && ./gradlew assembleDebug
```

`pod install` needs a UTF-8 locale: `LANG=en_US.UTF-8 pod install`.
