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
