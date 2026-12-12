---
name: geiger-mobile-ui
description: Design or implement GEIGER touch-first HUD, assembly bay and menus in Godot while preserving legacy construction and order behaviour.
---

# GEIGER mobile interface

This repository skill was authored for the native Godot game because the curated skill catalog inspected on 2026-12-12 offered no dedicated native game mobile-UX skill. It is not an imported third-party UI framework. Use it when UI work is requested; it does not expand an art-only task into a UI migration.

Read [geiger-construction](../geiger-construction/SKILL.md) for assembly rules, and inspect the working legacy UI in `src/ui/` and order handling in `src/game.ts` before porting behaviour.

## Product flow

- Battlefield: readable resources, selected robot/building state and contextual orders. Leave the centre clear for targeting. Separate camera drags from taps issuing orders.
- Assembly bay: preview, chassis choice, weapon toggles, optional charge/computer, itemised cost, affordability and Build. The chosen design must persist while viewing parts. Explain a disabled Build action.
- Use the same `RobotFactory.build` for preview and live units. Do not create mock models or a second construction rules implementation.
- Prefer a compact sheet/drawer on phones and a side panel on tablets. Keep primary action within thumb reach. Test landscape safe areas, narrow phone widths and tablet aspect ratios, not only a 1600×900 desktop capture.
- Show icon plus text for critical actions; do not make ownership, affordability or selected state depend on colour alone. No hover-only help. Support press feedback, selected, disabled and loading states.
- Preserve camera state and selection when opening/closing the bay. Destructive charge detonation needs a clear deliberate action, distinct from normal orders.

## Native touch and rendering

- Aim for at least 44×44 pt on iOS and 48×48 dp on Android; these are logical platform units, not raw Godot viewport pixels. Validate the actual physical/scale result. Use spacing so adjacent targets do not overlap.
- Apply safe-area insets through Godot DisplayServer and viewport coordinate conversion; recompute when window size/orientation changes.
- Build with Control/Container anchors, a shared Theme, scalable fonts and consistent spacing tokens. Do not stretch a fixed desktop layout until its text becomes tiny.
- Keep HUD rendering resolution independent of reduced 3D resolution. Avoid full-screen blur and constantly redrawn expensive previews on mobile. Suspend preview animation when hidden.
- Validate touch hit areas, gesture arbitration, text clipping, navigation/back behaviour and construction state. A static screenshot alone does not prove interaction quality.

## Checked primary references

- [Apple: designing for games](https://developer.apple.com/design/human-interface-guidelines/designing-for-games)
- [Android: accessible touch targets](https://developer.android.com/guide/topics/ui/accessibility/apps)
- [Godot: multiple resolutions](https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html)
- [Godot: DisplayServer safe area](https://docs.godotengine.org/en/stable/classes/class_displayserver.html)
