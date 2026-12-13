---
name: geiger-art
description: Build or revise GEIGER faction robots, architecture, materials and mobile art previews in the Godot project.
---

# GEIGER art

Read [the work log](../../../docs/art/WORK_LOG.md) before changing art; record completed changes, commands, evidence and unfinished work there. The active art target is `godot/`; `src/` is the earlier Three.js version and useful reference, not an automatically updated build target.

## User requirements

- Four factions inhabit four seasons: Hoarfrost/winter, Stiltborn/spring, Ironmark/summer, Kettle/autumn. Preserve these mappings in `godot/scripts/core/factions.gd`.
- Every faction needs a distinct mechanical silhouette and architecture, including chassis alternatives. A shared torso with four recolours does not satisfy this. Shared hidden joints, materials and utility primitives are fine.
- Reference direction: heavy industrial agricultural walkers, armour plates, exposed pivots and hydraulics, weathered rural factories. Use references for visual language, not literal insignia or copied characters.
- The game is a modular construction strategy game. Do not turn faction designs into fixed two-legged heroes or remove tracks/hover options. Read the `geiger-construction` skill when altering sockets, chassis, weapons or model assembly.
- Build models first, then apply generated raster textures. Do not draw surface textures with noise, canvas, shaders or pixel loops. Map generation, geometry assembly, motion, team indicators and biome placement are separate from surface texture synthesis.
- Supply height/bump source maps and compatible OpenGL normal maps. Height maps need not be sampled on mobile: normal maps carry relief without expensive parallax. State that AI-generated maps are approximate, not physically baked scans.
- Use the available image-generation tool for image creation and creative editing. Keep generated source images and prompts; extraction/resizing of tiles is asset processing, not a substitute for generation.

## Technical decisions

- Robot forward is +X, weapon mounts are ±Z. Root positions follow the terrain; body yaw follows movement; turret yaw aims independently. Do not merge moving leg nodes into the hull.
- Bevel armour edges to catch highlights. Spend polygons on silhouette and joints, not tiny spherical rivets. Merge static parts per material; reuse bitmap resources. Validate actual triangle and draw counts rather than claiming mobile performance from appearance.
- Godot front faces use clockwise winding. Fix winding and explicit normals; do not hide a closed-mesh error by globally disabling culling.
- Texture space must move with robots. World-space mapping causes sliding paint. Preserve UVs/tangents when merging/exporting normal-mapped meshes.
- Normalize indexed and unindexed inputs before material merging. `SurfaceTool.append_from` does not supply missing indices for unindexed inputs; verify triangle conservation in both orders. Otherwise roofs and bevelled armour can disappear despite correct normals/winding.
- Screenshot PNGs must be SDR/sRGB: disable native HDR output only for capture, and convert the HDR 2D viewport's linear pixels before saving. Do not brighten scene materials to compensate for a broken screenshot pipeline.
- Keep runtime mipmaps enabled and normal-map imports explicit. Effects use imported alpha textures; retain source/licence records for CC0 fallback assets. Do not call downloaded assets AI-generated. Bound cosmetic effects on mobile without dropping gameplay warning markers.
- Keep ownership lights separate from faction colours; captured structures retain their physical architecture.
- Render all four factions on equal lighting and camera scale. Also check all three chassis and a full loadout, the core-only design, and buildings at gameplay zoom. Show real engine frames, not generated concept art as implementation evidence.
- Update the work log and commit checked work when requested. The skill itself does not grant new permission to publish; follow the session's actual Git authorization.
