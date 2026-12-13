---
name: geiger-construction
description: Preserve GEIGER robot construction rules and WebGL-to-Godot parity when changing robot modules, assembly UI or model sockets.
---

# Modular robot construction

The user describes the gameplay as inspired by the ZX Spectrum construction strategy Nether Earth (also written Neither Earth in conversation). The source of truth for implemented behaviour is repository code, not assumptions about that game.

## Where the rules exist

- Legacy types: `src/core/types.ts` (`Design`). Balance/validity/cost/stats: `src/core/config.ts`.
- Legacy working assembly UI: `src/ui/buildPanel.ts`; 3D preview: `src/ui/robotPreview.ts`; model assembly: `src/render/robotModel.ts`.
- Godot counterparts: `godot/scripts/core/design.gd`, `core/cfg.gd`, `sim/world.gd`, `render/robot_factory.gd`, `render/unit_views.gd`.
- Claude ported the Godot gameplay assembly UI on 2026-12-12: `godot/scripts/ui/build_bay.gd` and `robot_preview.gd`, coordinated by `game_ui.gd`. The separate art gallery remains a review scene, not the gameplay bay. Check current Godot code for rules added since the earlier WebGL version.

## Preserve these invariants

- Choose exactly one chassis: `walker`, `tracks`, `hover`. Every faction supports all three; faction determines appearance, not a chassis restriction.
- Chassis decide speed and terrain (user decision, 2026-12-12; `Cfg.CHASSIS`, `GameMap.terrain_speed`): legs are slowest, wade through water, cannot enter rocky ground; tracks are faster, cross rocks slowly, cannot enter water; hover is fastest and crosses rocks and water. Mountains stop all. The map generator carves flat corridors so both legs and tracks reach every structure.
- Economy (Godot build, 2026-12-12): parts come from factory stock first; missing parts cost credits at `Cfg.PART_MARKUP` (1.5x). Lance, fusion charge and targeting computer also need a licence: owning at least one factory of that type (`Cfg.LICENSED`, `World.licences`). The web prototype does not have these rules.
- Four commanders (player + 3 AI, free-for-all) on a 4-fold symmetric map; citadel turrets upgrade to Mk III; towers only on own factories, max 3, lost with the factory (2026-12-12).
- Veterancy: robots rank up (1-3, thresholds `Cfg.RANK_AT`) by finished captures (faster capture) and kills (more damage and accuracy). Same rules for both sides.
- Weapons are a selectable subset of `cannon`, `rocket`, `laser`. Legacy UI toggles each type once and sorts the array; there are at most three distinct choices from the UI. It does not offer unlimited duplicate weapon slots, although the data type is an array. Do not silently change this rule.
- `core` (fusion charge) and `circuit` (targeting computer) are independent optional modules.
- A valid design has a weapon **or** a core. Core-only robots must still render and build. A bare chassis or circuit-only design is invalid.
- Gameplay costs, health, speed, range, pathfinding and income belong to simulation. An art task must not rebalance them.
- See the chassis terrain rule above (it replaced "walkers tolerate rubble"). A walking chassis can have two, four or six legs; visible leg count does not change the chassis key.
- The first two selected weapons occupy side mounts; the third has a top mount. All modules must remain visible without intersecting the faction hull. Core and circuit need their own visible locations.
- Reuse the same model builder for preview and battlefield; do not keep divergent duplicate robot implementations.

Example: `hover + cannon + laser + core + circuit` is available to all four factions, while each renders its own hull, running gear and housings. A winter faction must not be forced to use hexapod legs when `tracks` was selected.

When changing construction, compare both implementations and test optional modules and weapon combinations. Document discrepancies and remaining migration work instead of inventing missing features.
