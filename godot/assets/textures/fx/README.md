# Raster effects — Kenney, CC0

Original collections: [Smoke Particles](https://kenney.nl/assets/smoke-particles) and [Particle Pack](https://kenney.nl/assets/particle-pack). Original licence files are included alongside the images.

The original download host returned HTTP 403 during this pass. Unmodified files were retrieved from the [asset mirror](https://github.com/GeorgeQLe/assets-vfx-particles/tree/57a85ec00d559a7fea1726530c163644efd8d4d3) at commit `57a85ec00d559a7fea1726530c163644efd8d4d3` on 2026-12-12.

| Runtime asset | Original path under `assets/kenney/` | Use |
| --- | --- | --- |
| smoke.png | smoke-particles/PNG/White puff/whitePuff12.png | Alpha-blended chimney, wreck and rocket smoke |
| explosion.png | smoke-particles/PNG/Explosion/explosion03.png | Additive fireball |
| flash.png | particle-pack/PNG (Transparent)/star_01.png | Short impact/muzzle light |
| snow.png | particle-pack/PNG (Transparent)/circle_05.png | Soft falling flake at subpixel/gameplay scale |

These four images are downloaded artwork, **not AI-generated**. The image-generation service hit its usage limit when the missing effect sheet was requested. No shader/noise/canvas substitute was used to synthesize their surfaces. Snow uses the imported alpha texture; its shader only faces the camera and fades near the lens. Mipmaps are enabled. The solid surface snow colour, normal and height maps remain AI-generated assets in the parent directory.
