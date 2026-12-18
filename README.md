# GEIGER: a robot-building real-time strategy game

**GEIGER is a free real-time strategy game where you build walking war machines part by part, seize
factories and fight three rival commanders.** It is an original game, inspired by childhood memories
of ZX Spectrum strategy such as [Nether Earth](https://en.wikipedia.org/wiki/Nether_Earth) (1987).
Made with Godot 4 for Android, iOS, macOS, Windows, Linux and the web browser.

[**Download for Android (APK)**](https://github.com/appspell/GEIGER/releases/latest/download/GEIGER.apk)
· [**Play in the browser**](https://appspell.github.io/GEIGER/)
· [**All downloads**](https://github.com/appspell/GEIGER/releases/latest)
· [**Watch gameplay (35 s)**](docs/screenshots/54-gameplay-trailer.mp4)

[![GEIGER gameplay: assembling a robot, then battles between four factions](docs/screenshots/55-gameplay-preview.webp)](docs/screenshots/54-gameplay-trailer.mp4)

| | |
|---|---|
| ![Robots marching through snow](docs/screenshots/50-winter-march.png) | ![Assembly bay: chassis, weapons and modules with a 3D preview](docs/screenshots/51-assembly-bay.png) |
| ![Robots gathered around a base](docs/screenshots/52-base-siege.png) | ![Capturing a fusion factory](docs/screenshots/53-factory-capture.png) |

All pictures and video are captured from the game engine. The battles are AI against AI.

> GEIGER is an independent project. It is not a port or an official remake or sequel of Nether Earth,
> and it is not affiliated with, endorsed by or connected to its authors, publishers or rights
> holders. It contains no code, graphics, text or sound from that game. "Nether Earth" is mentioned
> only to say what inspired this project; the name belongs to its owner.

## Download and play

| Platform | How to play | Status |
|---|---|---|
| **Android** | [Download GEIGER.apk](https://github.com/appspell/GEIGER/releases/latest/download/GEIGER.apk) | Android 7.0 or newer, 64-bit ARM |
| **Web** | [Play in the browser](https://appspell.github.io/GEIGER/), about 62 MB to load | Needs WebGL 2; simpler graphics than the apps |
| **macOS** | [GEIGER-macOS.zip](https://github.com/appspell/GEIGER/releases/latest/download/GEIGER-macOS.zip) | Apple silicon and Intel |
| **Windows** | [GEIGER-Windows.exe](https://github.com/appspell/GEIGER/releases/latest/download/GEIGER-Windows.exe) | 64-bit; builds, not tested yet |
| **Linux** | [GEIGER-Linux.x86_64](https://github.com/appspell/GEIGER/releases/latest/download/GEIGER-Linux.x86_64) | 64-bit; builds, not tested yet |
| **iPhone, iPad** | [Build it from source](#build-from-source) with Xcode | No public download |

**Installing the APK:** open the link on your phone, tap the downloaded file, and allow your browser
to install unknown apps when Android asks. The game is not on Google Play.

**First start on macOS:** the app is not notarized, so macOS blocks it once. Open it, then choose
**Open Anyway** in System Settings → Privacy & Security.

Version 0.3 adds sound effects. There is no music yet.

## Controls

| Action | Touch | Mouse and keyboard |
|---|---|---|
| Build a robot | tap your glowing base | click your glowing base |
| Select a robot | tap it, or **All** for every robot | click it, or **All** |
| Move, attack or capture | tap the ground, an enemy or a building | click the ground, an enemy or a building |
| Move the camera | drag, or tap the minimap | drag, WASD or arrow keys, or click the minimap |
| Zoom | pinch | mouse wheel |
| Rotate | twist two fingers | right-drag, or Q and E |
| Mute | use the device volume | M |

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

![Walkers of the four factions](docs/screenshots/56-four-factions.png)

Every faction can build every chassis, each with its own hull and running gear.

| Faction | Season | Machines | Architecture |
|---|---|---|---|
| Hoarfrost Pact | winter | low, wide sealed hulls, broad feet | insulated bunkers, steep roofs |
| Stiltborn | spring | survey cabins on long articulated legs | raised timber/steel platforms |
| Ironmark Union | summer | upright tractor-like bipeds, radiators | brick engine works, gantry cranes |
| Kettle Clans | autumn | hunched boilers, reverse-knee legs, copper pipes | copper boilers, round tanks, flues |

Team colours: you cyan, rivals red, violet and amber.

# For developers

There are two builds in this repository. The Godot one is the game; the other is kept for reference.

| | Godot 4 (`godot/`) | Web prototype (`src/`) |
|---|---|---|
| Status | main line, playable | first prototype, frozen |
| Players | you + 3 AI, free-for-all | you + 1 AI |
| Renderer | Godot 4.8: Forward+ on desktop, Mobile on phones, Compatibility in the browser | three.js in a Capacitor WebView |

## Build from source

Install [Godot 4.8](https://godotengine.org/download) (standard build) and clone the repository:

```bash
git clone https://github.com/appspell/GEIGER.git && cd GEIGER
```

The commands below call Godot as `godot`. On macOS, with the app in `~/Applications`:

```bash
alias godot=~/Applications/Godot.app/Contents/MacOS/Godot
```

Import the assets once after cloning, and again after adding a file with a new `class_name`:

```bash
godot --headless --path godot --import
```

Run, with optional debug flags after `--`:

```bash
godot --path godot                                   # start menu, then a match
godot --path godot -- --demo                         # AI vs AI, fast-forwarded 75 s (--demo-time=N)
godot --path godot -- --shot=out.png --shot-after=6 --look=base
godot --path godot -- --ui=bay --shot=out.png        # also: orders, pause, menu, bay2, playtest, tracks
godot --path godot -- --ui=storm                     # force a hazard: storm, tremor, blizzard
godot --path godot -- --demo --dist=60               # far view of the map centre
godot --path godot res://scenes/art_gallery.tscn     # robot and building gallery
```

Test:

```bash
godot --headless --path godot --script res://tests/sim_test.gd -- 20 4   # 20 maps, 4 four-AI matches
godot --headless --path godot --script res://tests/art_test.gd           # 360 robot builds, triangle budgets
godot --headless --path godot --script res://tests/fx_test.gd            # effect textures, caps, lifetimes
godot --headless --path godot --script res://tests/sfx_test.gd           # sounds and symbol font
godot --headless --path godot --script res://tests/ffa_diag.gd           # one four-AI match, status every 2 min
```

Export (needs the Godot 4.8 export templates; create the output folder first):

```bash
mkdir -p build/web build/macos build/windows build/linux build/android build/ios
```

```bash
godot --headless --path godot --export-release Web ../build/web/index.html
```

```bash
godot --headless --path godot --export-release macOS ../build/macos/GEIGER-macOS.zip
```

```bash
godot --headless --path godot --export-release Windows ../build/windows/GEIGER-Windows.exe
```

```bash
godot --headless --path godot --export-release Linux ../build/linux/GEIGER-Linux.x86_64
```

Android (Godot's editor settings point to the Android SDK, a JDK such as Android Studio's JBR, and
`~/.android/debug.keystore`):

```bash
godot --headless --path godot --export-debug Android ../build/android/GEIGER.apk
```

iPhone (set your own signing team in `godot/export_presets.cfg`):

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer godot --headless --path godot --export-debug iOS ../build/ios/GEIGER.ipa
```

```bash
xcrun devicectl device install app --device <device-id> build/ios/GEIGER.ipa
```

## Project layout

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

## Art and assets

- Surfaces use AI-generated texture sheets (`godot/assets/textures/generated/`), sliced into albedo,
  normal, height and roughness maps by `godot/tools/extract_texture_sheets.gd`. No procedural textures.
- Smoke, fire, flashes and snowflakes are [Kenney](https://kenney.nl) CC0 art; sources and licences
  are in [fx/README.md](godot/assets/textures/fx/README.md).
- Sounds are synthesized by `godot/tools/make_sfx.gd`; no recordings are used. The small symbol font is
  drawn by `godot/tools/make_symbol_font.py`.
- Models are built from primitives in code (`godot/scripts/render/`) and merged per material.
- Texture provenance and HDR notes: [TEXTURES.md](docs/art/TEXTURES.md). Change history:
  [WORK_LOG.md](docs/art/WORK_LOG.md). Agent guidelines: [AGENTS.md](AGENTS.md).
- Screenshots and clips of every milestone: [docs/screenshots](docs/screenshots).

## Licence

The code is open source under the [MIT licence](LICENSE), copyright © 2026 Alexey Glukharev. This
covers the game, its shaders, tools and tests, the generated sounds, the symbol font and the web
prototype.

The MIT licence does not cover the AI-generated textures (`godot/assets/textures/`, except `fx/`),
the icon and splash images, or the screenshots and videos in `docs/`. All rights to those are
reserved. You may download, play, stream and review the published builds for free.

Third-party parts keep their own licences: Godot Engine (MIT) and its components, and Kenney's
effect textures (CC0). The full notices are in
[THIRD_PARTY_NOTICES.txt](godot/THIRD_PARTY_NOTICES.txt) and are packed into every build. The web
prototype also uses three.js and Capacitor (both MIT), installed through npm.

Rights holders with a question or concern can
[open an issue](https://github.com/appspell/GEIGER/issues).
