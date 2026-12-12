import { Tile, type MapData } from '../core/types';

/**
 * Smooth visual elevation sampled from the tile grid. Units use the same
 * function so they sit on the ground they walk on.
 */
export class Heightfield {
  private h: Float32Array;
  constructor(private m: MapData) {
    this.h = new Float32Array(m.w * m.h);
    for (let i = 0; i < m.w * m.h; i++) {
      const t = m.tiles[i];
      this.h[i] = t === Tile.Wall ? 1.1 + Math.min(1.4, m.height[i]) * 0.9 : t === Tile.Chasm ? -1.3 : t === Tile.Rough ? 0.06 : 0;
    }
  }

  tileH(x: number, y: number): number {
    if (x < 0 || y < 0 || x >= this.m.w || y >= this.m.h) return 1.6;
    return this.h[y * this.m.w + x];
  }

  /** Bilinear blend between tile centres with a steep falloff so plateaus stay flat. */
  at(wx: number, wz: number): number {
    const fx = wx - 0.5;
    const fz = wz - 0.5;
    const x0 = Math.floor(fx);
    const z0 = Math.floor(fz);
    const tx = sharpen(fx - x0);
    const tz = sharpen(fz - z0);
    const a = this.tileH(x0, z0);
    const b = this.tileH(x0 + 1, z0);
    const c = this.tileH(x0, z0 + 1);
    const d = this.tileH(x0 + 1, z0 + 1);
    return (a * (1 - tx) + b * tx) * (1 - tz) + (c * (1 - tx) + d * tx) * tz;
  }

  /** Ground height for a unit: never below the walkable surface. */
  ground(wx: number, wz: number): number {
    // hover robots over a chasm float at ground level above the energy rift
    return Math.max(0, Math.min(this.at(wx, wz), 0.25));
  }
}

function sharpen(t: number) {
  // flat in the middle of tiles, steep across the boundary
  const k = Math.min(1, Math.max(0, (t - 0.28) / 0.44));
  return k * k * (3 - 2 * k);
}
