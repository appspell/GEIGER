# GEIGER art implementation log

## 2026-12-12 — seasonal faction models and generated textures (in progress)

User direction: use the supplied industrial walker / pastoral dieselpunk references for inspiration. Four factions must have distinct, non-interchangeable robot designs, each native to winter, spring, summer or autumn. Model work comes first, then textures for robots and faction buildings. Do not use procedural surface textures. Show actual rendered models, preserve a handoff log and push checked work to Git.

Active target: the Godot 4.8 project in `godot/`. The older Three.js/Capacitor implementation in `src/` is a separate legacy target; do not assume changes to Godot automatically reach those native wrappers.

### Art direction

| Faction | Season | Robot silhouette | Architecture |
|---|---|---|---|
| Hoarfrost Pact | winter | low, wide, sealed hexapod; icebreaker armour, broad feet | insulated bunker, steep roofs, heating plant |
| Stiltborn | spring | elevated survey cabin on four long articulated legs | raised timber/steel buildings, access platforms |
| Ironmark Union | summer | upright tractor/locomotive biped, radiator, twin exhausts | brick engine works, gantry crane, grain-country machinery |
| Kettle Clans | autumn | hunched tapered boiler, reverse-knee legs, copper pipework | copper boilers, round tanks, tall flues |

Chassis alternatives (tracks and hover) retain each faction's unique hull and distinct running gear. Team ownership lights remain separate from faction paint.

### Current work

- Generated three source sheets using the built-in image generation tool: construction, ground, machine surfaces. Each contains albedo, height, normal and roughness rows. These are generated approximations, not photogrammetry or a physically baked PBR set.
- Implementing four separate hulls with real armour bevels, sleeve/rod hydraulics and routed hoses.
- Replacing overly dense bolt spheres with hexagonal bolt geometry.
- Pending: material integration, faction architecture, gallery, model export, renderer validation, commit/push.

### Environment

Godot executable discovered at `/private/tmp/claude-501/s/275908518788/scratchpad/godot-dl/editor/Godot.app/Contents/MacOS/Godot` (4.8 stable). System developer tools path is broken; use `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` for Git/Python commands until the machine configuration is repaired. Do not change the machine-wide setting as part of art work.

### Construction audit (completed)

Read the legacy `src/core/types.ts`, `src/core/config.ts`, `src/ui/buildPanel.ts`, `src/ui/robotPreview.ts`, `src/render/robotModel.ts` and their Godot design/config/model counterparts. Both have walker/tracks/hover, cannon/rocket/laser and independent core/circuit. Legacy UI allows each weapon once, arbitrary subsets, max three distinct weapons. Validity is weapon OR core. Godot simulation already preserves those rules; the gameplay assembly UI has not been ported. Art changes keep stats/costs unchanged and preserve the existing model dictionary used by animation and unit views.

Added repository skills for art and construction parity, discoverable through `AGENTS.md`. Further user clarification: no faction is locked to a biped; all can construct all chassis variants.

### Mobile UI preparation

The curated skill catalog was inspected; it has Figma/web tooling but no native Godot mobile-UX skill. Created `geiger-mobile-ui` from project requirements and checked Apple, Android and Godot guidance. No unrelated Figma dependency installed. UI implementation remains outside the art milestone unless the user explicitly resumes it; current instruction is to show models/textures and stop.

### Model checkpoint (validated before the material revision)

- Four independent faction hulls; twelve faction/chassis combinations; distinct weapon housings; eight faction building variants. Added bevels, pistons, hoses and physical window frames; restored roof backface culling with verified outward normals.
- `art_test.gd`: 360 valid construction combinations, all passed. Largest full robot: 10,444 triangles / 39 surfaces. HQs currently ~26k triangles (sandbags dominate); factories ~1.6–2.5k. These are asset budgets, not on-device FPS measurements.
- Godot Forward+ screenshots and a short live AI demo captured. No simulation cost/stat changes.
- User feedback on first preview: materials look flat and insufficiently visible. Corrective work in progress: unique 512px weathered armour material sets for each faction; larger material features; fog/lighting/tonemapping and effects. Do not treat first preview as approved final art.
- User requested HDR. Distinguish HDR internal rendering/tonemapping from HDR monitor output and from true radiance HDRI files. Generated PNG sheets are LDR images.

## 2026-12-12 — Claude: playable Godot build on iOS and Android

Commits `3300655` (Codex's material revision finished and committed), `0233461` (UI port), and the follow-up commit with this entry.

### Done

- Codex's uncommitted second material pass was committed as is. The import error `p_image.is_null()` came from the editor log trying to draw a warning icon for `request_hdr_output`; `rendering/viewport/hdr_2d=true` silences it. Headless runs still warn that HDR output is unsupported; harmless.
- Gameplay UI ported from the web build (`src/game.ts`, `src/ui/*`), same rules, no rebalancing:
  - `scripts/game/match.gd` owns one battlefield and the fixed-step loop (moved out of `main.gd`); `main.gd` is now app flow plus debug flags.
  - `scripts/game/picker.gd` (ray vs heightfield, screen-space robot/structure pick), `scripts/game/command.gd` (tap → select / move / hunt / capture / guard, same as `Game.tap`).
  - `scripts/ui/`: `ui_theme.gd` (sizes in physical points: 44 pt taps on phones, fixed scale 1.2 on desktop), `hud.gd`, `minimap.gd`, `build_bay.gd` + `robot_preview.gd` (preview uses `RobotFactory.build`, own World3D, renders only while visible), `order_panel.gd` (Detonate needs a second tap), `menus.gd` (Calm/Normal start, pause, victory/defeat), `game_ui.gd` (one panel at a time, safe-area margins, `blocks()` so the camera ignores touches on panels).
  - `camera_rig.gd` ignores emulated mouse events (`DEVICE_ID_EMULATION`) so a touch is handled once; has `blocker` and `orbit`.
- Combat is now drawn: `scripts/render/fx_views.gd` (shells, rockets with smoke, lance beams, impacts, wreck explosions, fusion blast, short omni flashes capped at 4).
- `scripts/render/selection_views.gd` + `shaders/hp_bar.gdshader`: selection rings, health bars (instance uniforms), order markers.
- Snow: `shaders/snowflake.gdshader` — round soft flakes that fade near the camera (the old square billboard filled the screen when zoomed in).
- Footprints and treads: `scripts/render/track_marks.gd` — two ring-buffered MultiMeshes of flat geometry (no textures), tilted to the slope; walkers stamp one print per step, crawlers two strips, skimmers nothing; snow marks darker/bluer and last 45 s, earth 22 s.
- Walk animation: the gait now advances by distance walked divided by the model's stride (`RobotFactory._stride`, computed from hip height and swing), with smoothed speed; feet no longer slide or run faster than the robot moves.
- Export: `godot/export_presets.cfg` has iOS (team 27GHRLJJZ5, `com.appspell.geiger`, development) and Android (arm64, debug keystore `~/.android/debug.keystore`, no Gradle). Godot 4.8 demands Android build-tools 36.1.0; instead of downloading, Godot's editor settings point to `~/Library/Application Support/Godot/android-sdk-overlay`, symlinks to the real SDK where `build-tools/36.1.0 → 37.0.0`. Java: Android Studio's JBR.

### Verified

- `sim_test.gd -- 20 2` and `art_test.gd` (360 builds) pass.
- `--ui=playtest` plays the opening through real taps: open base → build → tap robot → tap factory → captured.
- `--ui=tracks` (robots of each chassis walking) checked on a winter map: tread marks visible.
- Android emulator Pixel 9 Pro (Vulkan Mobile): start menu, DEPLOY, tap base opens bay, BUILD, robot walks and captures. Found and fixed: threat bar glyphs missing from the Android font (now text "Threat n/5").
- iPhone 15 Pro Max: installed and launched; not yet played on device by Claude (no screen capture from devicectl).

### Pending

- Sound and music (none in Godot yet).
- macOS export preset.
- Footprints on grass are subtle at default zoom; consider larger prints for the biped factions.
- Remaining procedural materials (`building_mats.gd`, `RobotParts.paint` noise) still to replace with generated textures.

## 2026-12-12 — Claude: economy, capture time, veterancy, hazards, chassis terrain

User requests: factories must matter (not only credits), pictograms over factories, captures take time, robot upgrades from experience (balanced), rare random disasters; chassis decide speed and terrain (legs slow, any surface but rocks; tracks faster, rocks slowly; hover fastest, anywhere).

### Rules (all in simulation, same for both sides)

- `Cfg.quote/pay/can_afford`: stock first, missing parts × `PART_MARKUP` 1.5 in credits. `START_GENERAL` 25 → 30 to keep the first robot affordable.
- Licences: `Cfg.LICENSED = laser, core, circuit`; `World.build` refuses without a factory of that type; `Commander._pool` filters by licence.
- Capture: factory 10 s, base 30 s for one robot; `Economy.crew_power`: best robot counts 1, next two 0.5 each; decay slowed to 1/8 per s. Capture progress bar over structures.
- Veterancy (`GData.Robot.captures/kills`, `World.award`, event `rank`): ranks at 2/4/7. Capture rank +25% capture speed each; combat rank +12% damage and +3% hit chance each. Kill credit via `Combat.damage(..., src)` and `Projectile.owner`. Marks over robots: gold ▲ combat, green + capture. Order panel lists ranks; promotion toasts.
- Hazards (`scripts/sim/hazards.gd`, deterministic rng): first at 180 s, then every 120–240 s, 6 s warning, never within 12 tiles of a home base. Storm: bolts every ~1.2 s, each marked by a red ring 1.5 s before, 5 damage within 1.3; half seek a robot. Tremor: 8 s, robots in radius ×0.35 speed, captures in progress reset, camera shake. Blizzard: 28 s, all robots ×0.7 speed, weapon ranges ×0.75, fog ×4.
- Chassis terrain: `Cfg.CHASSIS` now has `rough` and `water` speed multipliers (0 = impassable); `GameMap.terrain_speed`. Map generator `_connect` checks both walker and tracks and carves FLAT corridors.

### Visuals

- `scripts/render/part_icons.gd`: floating, spinning geometry pictogram per factory type (wheel, twin barrels, finned rocket, lens rod, canister with orbit rings, dish) on a coloured disc with the name.
- `fx_views.gd`: strike warning ring, lightning bolt, tremor dust, promotion sparkle. `match.gd` weather fog; `camera_rig.gd` shake.

### Verified

- `sim_test.gd -- 40 6`: 40 maps reach every structure with all chassis; 6 AI matches finish (7–18 min; previously ~6 min).
- Screens: factory pictograms, storm warning rings, bay showing "Capture a Lance factory first".
- Debug flags: `--ui=storm|tremor|blizzard` forces a hazard at the nearest factory; `--ui=bay2` opens the bay with a locked Lance design.

### Open balance questions

- The fixed "normal" AI beats the "adaptive" one in AI-vs-AI tests (was so before these changes too); adaptive is tuned against humans.
- Match length grew with slower captures; watch whether 30 s base captures feel too slow on phones.
