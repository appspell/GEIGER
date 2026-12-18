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

## 2026-12-12 — Claude: four commanders, bigger map, citadel turret marks, towers, harder AI

User requests: bigger map and three enemies; upgradable citadel gun; a few towers without turning into tower defence; the player wins too often.

### Rules

- `Cfg.SIDES = 4`. Side 0 is the player (bottom-left), sides 1–3 follow clockwise by 90° turns. `Cfg.TEAM_COLORS` cyan, red, violet, amber. Free-for-all; all four factions on every map, shuffled (`Factions.draw`), each home in its own season corner (`Factions.quadrant_seasons(factions)`).
- Map: 80–92 tiles (was 52–64), 4-fold rotational symmetry (`GameMap.rot`, canonical orbit sampling in `MapGen`). `Placement` adds structures in groups of four: 4 homes, 4 neutral bases, 24 backyard factories, 4–8 bonus factories. Corridor carving rotates by 90°.
- Victory (`World._check_winner`): one side holds every remaining base, or the player has lost all bases (then the side with most bases is reported as winner).
- Citadel turret: `Cfg.GUN_LEVELS` Mk I–III (range 5.5/6.5/7.5, damage 2.5/3.5/4.5, faster reload), upgrades cost 20 and 35 credits, stay with the building. Button in the assembly bay. Label "TURRET MK II/III" over upgraded bases.
- Towers (`Cfg.TOWER`, `World.build_tower/tower_block`): only on your own factory, one per factory, max 3 per side, 15 credits + 5 cannon parts (missing cannon parts at the 1.5x markup), range 4.5 / damage 2 / 1.4 s — weaker than any citadel. Lost when the factory is captured or blasted. Own-factory card has the Build tower button.
- AI (`Commander`): `_pick_focus` chooses one enemy side (strength / distance, extra weight on the player, more when the player is ahead) and stores it in `World.focus`; assault orders go for that side's buildings first. `_defend` buys turret marks when threatened (or rich) and towers at contested factories. Mercy (`spared`) now protects only the human player's home.
- Difficulty (`Director`): player compared with the average rival; adaptive starts at 0.35 (was 0.2), ramps faster above 0.52 performance, ceiling 0.5 + 0.05/day (was 0.35 + 0.04/day). Kill ratio uses the player's own kills (`stats.kills`).
- Phones: grass density scaled by 3600 / map area so the total stays as before.

### Debug

- `--dist=60` frames the map centre from far away; camera zoom limit raised to 60.

### Balance pass after four-AI tests (same day)

First four-AI runs all hit the 35-minute limit. `tests/ffa_diag.gd` (status every 2 min, late-game view of the weakest side's bases) showed why, and each fix was re-measured:

1. Adaptive mercy shrank every AI to 3 robots, so AIs could not beat each other → `cap` 10 + 6·skill, `max_tier` 3 + 6·skill; mercy now only lowers pressure on the human (focus weight, `peaceful` applies only when the focus is side 0).
2. Mk III turrets killed lone attackers every ~3 s → marks softened (Mk II 6.0/3.0/1.15 s, Mk III 6.5/3.5/1.0 s).
3. Robots trickled in one by one → AI stages new robots as guards and sends a wave of 4–8 (`tune.wave`) together; if a base is threatened two stay behind.
4. Contested pads froze forever with three armies around → the side with the most robots on a pad captures; a tie freezes. Base capture alone 22 s (was 30).
5. Equal rivals held each other in check → AI focus picks the weakest nearby rival (vultures), a leading human still draws fire; eliminated sides lose their robots and their factories fall neutral.
6. Assault waves went for nearby factories and churned → assaults target bases only (factories are for capture orders).
7. Duels of equal AIs still stalled → dominance victory: hold 65% of all structures for 150 s (`Cfg.DOMINANCE_*`), HUD countdown and toasts.

Result (`sim_test.gd -- 10 6`): 5 of 6 four-AI matches decided in 9–27 minutes; one near-even AI duel (20 vs 16 structures) ran to the limit.

## 2026-12-12 — Codex: visual audit after Claude's four-faction gameplay work

Baseline: `06d9190`. Scope is art/rendering only; keep Claude's economy, AI, construction rules and UI interactions intact.

### Fixed and verified

- Found the actual missing-roof/armour cause: `SurfaceTool.append_from` combined indexed primitives and unindexed authored geometry; once indices existed, earlier unindexed triangles were not drawn. Normalize each input to an unindexed stream, concatenate, then index the result. Restores Ironmark gable/sawtooth roofs, watchtower roofs, robot shoulder plates, hull panels and weapon housings. Correct winding alone had not fixed this. New regression verifies triangle conservation in both input orders.
- PNG previews were saving linear HDR viewport pixels as if sRGB, causing crushed shadows and clipped neon. Screenshot mode now requests SDR and converts linear pixels before PNG output; interactive HDR remains enabled. Fixed single-model framing too.
- Enabled mipmaps for the four new faction sets and sky; explicit normal-map import for faction normals. New raster VFX also have mipmaps.
- Replaced sphere puffs / procedural radial chimney smoke / shader-drawn snow dots with licensed raster smoke, fire, flashes and flakes. Source and licence records in `godot/assets/textures/fx/README.md`; these are Kenney CC0, not AI images. Image generation remains quota-limited.
- Cosmetic effects capped at 80 Mobile / 160 Forward+, beams at 48, temporary lights at 4. Tactical strike-warning rings remain visible even at the cosmetic cap. Delayed smoke starts hidden; expired instances are removed. Rocket trails use alpha-blended smoke instead of additive grey spheres.
- Replaced noise-generated water surface detail with moving bitmap normal samples and static frost; canopy snow now samples generated colour/normal maps. Spring grass has a greener material tint, distinct from summer.
- Reduced factory label footprint so names do not cover roofs. Reduced small sandbag tessellation: HQs now 8,198–9,044 triangles versus roughly 26k; factories 1,658–2,492. No change to their collision/gameplay.
- `art_test.gd`: all 360 valid designs pass. Corrected geometry budget now peaks at 11,412 triangles / 39 surfaces per full robot (previous 10,444 count omitted invisible panels).
- `fx_test.gd`: texture alpha/mipmaps, delayed smoke, caps, mandatory warning visibility and lifetime cleanup pass.
- Forward+ and Mobile scene captures checked on Apple M3 Max. No physical-device FPS certification in this pass. Earlier work-log note about procedural `BuildingMats` / `RobotParts.paint` was stale: both already use generated bitmap maps.

### Review and handoff

- See `TEXTURES.md` for map provenance, HDR/capture distinctions and current constraints.
- Final scene captures and a short updated gameplay clip are being recorded; record their filenames in the next checkpoint. PNGs are real Godot renders, not generated concepts.
- Headless editor may log `p_image.is_null()` while displaying its unsupported-HDR warning; the graphical editor import and game runs have no corresponding runtime material errors.
- Follow-up during snow review: atlas extraction now excludes a 2-pixel boundary, avoiding neighbouring-map pixels in tiled normal/albedo textures. Re-extracted the existing source sheets; no regenerated or painted surface data. This removes the thin grid lines visible in the earlier winter screenshot.

### Captured review evidence

- `349cac0` contains the merge/material/VFX corrections. Follow-up corrects movie-mode detection to the actual `--write-movie` command-line flag (the attempted Engine helper is unavailable in this 4.8 build). Main scene subsequently rendered successfully in Forward+ and Mobile.
- `42-restored-faction-models.png`, `43-faction-tracks.png`, `44-faction-hover.png`: four factions, three chassis, full weapon/core/circuit loadouts, equal review lighting.
- `45-restored-faction-buildings.png`: actual restored roofs and four architecture variants.
- `46-gameplay-materials.png`: live four-faction match after 360 simulated seconds, seed 894345.
- `47-winter-mobile-materials.png`: Mobile renderer, snow and chimney sprites, bitmap ground; removed atlas seams confirmed visually.
- `48-bay-materials.png`: actual gameplay assembly UI with the shared, repaired model builder.
- Re-ran art and effect tests after texture extraction: 360 designs, no failures; particle lifecycle/limits/alpha tests, no failures. Graphical game logs for the final captures contain no script/shader errors.
- `49-gameplay-art-review.mp4`: 20.0 s, 1600×900, 24 FPS, H.264 SDR, seed 894345 after 180 simulated seconds. Recorded by Godot Movie Maker, then lossily encoded to MP4 (4.7 MB). Checked an exported mid-clip frame for correct colours/materials. This is actual AI gameplay, not a concept animation. Recording speed is not a device-performance benchmark.
- Art review pass complete. Remaining limits: approximate generated PBR alignment, deliberately low-poly mobile silhouettes, no new physical-phone performance measurement; the new effects use documented CC0 raster artwork while image generation is quota-limited. No gameplay balancing or UI flow changes in this pass.

## 2026-12-18 — Claude: public README, new captures, desktop and web export presets

Docs, captures and export configuration only; no game code changed. Uncommitted UI edits in `godot/scripts/main.gd` and `godot/scripts/ui/` were already in the checkout and were left alone. All captures and builds below come from a clean copy of `e4ca0e6`, without those edits.

- `README.md` rewritten for players first: an original game inspired by Nether Earth, not a remake (user decision; keep the name out of titles and promo art), downloads per platform, controls, then developer sections. The download and browser links work only after a GitHub release and GitHub Pages are published.
- `godot/export_presets.cfg`: added Web (no threads, so it needs no special server headers), macOS (universal, ad-hoc signed), Windows and Linux presets. All four and Android export without script errors.
- Checked: web build in a browser (menu, match, assembly bay with 3D preview), macOS app, Android APK start screen on a Pixel 9 Pro emulator. Windows and Linux builds were not run. `art_test` and `fx_test` pass; `sim_test -- 5 1` finished with a winner.
- Known: in the web build the `✕` and `▼` glyphs show as boxes, because the browser has no system font fallback. Needs a bundled font or drawn icons.
- `50-winter-march.png`, `52-base-siege.png`, `53-factory-capture.png`: live AI-vs-AI matches, seeds 12345, 42, 2026. `51-assembly-bay.png`: assembly bay, seed 777, with credits raised to 60 for the capture.
- `54-gameplay-trailer.mp4`: 35 s, 1280×720, 30 FPS, H.264 SDR, Godot Movie Maker; assembly bay, then AI matches from seeds 42 and 12345. `55-gameplay-preview.webp` is an excerpt for the README. A temporary camera script outside the repository chose the shots.
- `56-four-factions.png`: crop of `42-restored-faction-models.png`. `docs/social-preview.jpg`: crop of 50 with a title added, so it is a promo image, not a plain screenshot.
- `godot/THIRD_PARTY_NOTICES.txt`: Godot and component licences, generated from the engine, plus Kenney. Every export preset packs it through `include_filter`; regenerate it when the engine version changes.
- User decision: everything on GitHub is in English only. Removed the Russian line from `README.md` and translated `docs/progress/index.html` (early web prototype report).

## 2026-12-18 — Claude: sound effects, symbol font, version 0.3

- `scripts/game/sfx.gd` (`Sfx`, added by `Match.setup`): 12 effects driven by `sim_events`, faded by distance from the camera target, 14 voices, 60 ms gap per sound. Button clicks are picked up through `node_added`, so UI scripts needed no change. `M` mutes. No on-screen mute button and no music yet.
- `tools/make_sfx.gd` synthesizes `assets/audio/*.wav`; no recordings used.
- `tools/make_symbol_font.py` draws `assets/fonts/symbols.ttf` (✕ ▲ ▼ → ☢); `SymbolFont.install()` adds it behind the engine font. Fixes the boxes in the web build.
- Checked: `sfx_test`, `fx_test`, `art_test` pass; web build (menu, match, bay symbols); Android emulator (match starts, audio player active); recorded gameplay audio peaks at -6.6 dB without clipping. Sounds were checked by measurement, not by ear.
- `54-gameplay-trailer.mp4` re-recorded with sound: same seeds and cuts, 35 s, 1280×720.
- Uncommitted UI edits from 2026-12-12 in `main.gd` and `scripts/ui/` are still in the checkout and not part of 0.3.
- User decision: code is MIT (`LICENSE`). Textures, icon, splash, screenshots and videos are outside it; see the README licence section.
