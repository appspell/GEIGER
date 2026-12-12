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
- The Godot gameplay assembly UI is not yet ported as of 2026-12-12. An art gallery/preview is not that UI. Do not report that the gameplay port is complete.

## Preserve these invariants

- Choose exactly one chassis: `walker`, `tracks`, `hover`. Every faction supports all three; faction determines appearance, not a chassis restriction.
- Weapons are a selectable subset of `cannon`, `rocket`, `laser`. Legacy UI toggles each type once and sorts the array; there are at most three distinct choices from the UI. It does not offer unlimited duplicate weapon slots, although the data type is an array. Do not silently change this rule.
- `core` (fusion charge) and `circuit` (targeting computer) are independent optional modules.
- A valid design has a weapon **or** a core. Core-only robots must still render and build. A bare chassis or circuit-only design is invalid.
- Gameplay costs, health, speed, range, pathfinding and income belong to simulation. An art task must not rebalance them.
- Walkers tolerate rubble, tracks favour open ground, hover crosses chasms. A walking chassis can have two, four or six legs; visible leg count does not change the chassis key.
- The first two selected weapons occupy side mounts; the third has a top mount. All modules must remain visible without intersecting the faction hull. Core and circuit need their own visible locations.
- Reuse the same model builder for preview and battlefield; do not keep divergent duplicate robot implementations.

Example: `hover + cannon + laser + core + circuit` is available to all four factions, while each renders its own hull, running gear and housings. A winter faction must not be forced to use hexapod legs when `tracks` was selected.

When changing construction, compare both implementations and test optional modules and weapon combinations. Document discrepancies and remaining migration work instead of inventing missing features.
