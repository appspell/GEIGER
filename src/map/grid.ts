import { CHASSIS } from '../core/config';
import { Tile, type ChassisKind, type MapData } from '../core/types';

export function tileAt(m: MapData, x: number, y: number): Tile {
  if (x < 0 || y < 0 || x >= m.w || y >= m.h) return Tile.Wall;
  return m.tiles[y * m.w + x] as Tile;
}

export function passable(m: MapData, x: number, y: number, ch: ChassisKind): boolean {
  if (x < 0 || y < 0 || x >= m.w || y >= m.h) return false;
  const i = y * m.w + x;
  if (m.blocked[i]) return false;
  const t = m.tiles[i];
  if (t === Tile.Wall) return false;
  if (t === Tile.Chasm) return CHASSIS[ch].crossesChasm;
  return true;
}

/** Cost of entering a tile (inverse of speed multiplier). */
export function tileCost(m: MapData, x: number, y: number, ch: ChassisKind): number {
  return tileAt(m, x, y) === Tile.Rough ? 1 / CHASSIS[ch].rough : 1;
}

export function speedMul(m: MapData, wx: number, wz: number, ch: ChassisKind): number {
  return tileAt(m, Math.floor(wx), Math.floor(wz)) === Tile.Rough ? CHASSIS[ch].rough : 1;
}

export function passableWorld(m: MapData, wx: number, wz: number, ch: ChassisKind): boolean {
  return passable(m, Math.floor(wx), Math.floor(wz), ch);
}

/** Nearest passable tile centre to (x,y), searching rings up to maxR. */
export function nearestPassable(m: MapData, x: number, y: number, ch: ChassisKind, maxR = 6): { x: number; y: number } | null {
  if (passable(m, x, y, ch)) return { x, y };
  for (let r = 1; r <= maxR; r++) {
    let best: { x: number; y: number } | null = null;
    let bd = Infinity;
    for (let dy = -r; dy <= r; dy++) {
      for (let dx = -r; dx <= r; dx++) {
        if (Math.max(Math.abs(dx), Math.abs(dy)) !== r) continue;
        if (!passable(m, x + dx, y + dy, ch)) continue;
        const d = dx * dx + dy * dy;
        if (d < bd) {
          bd = d;
          best = { x: x + dx, y: y + dy };
        }
      }
    }
    if (best) return best;
  }
  return null;
}

/** Flood fill reachability for a chassis from a start tile. */
export function reachable(m: MapData, sx: number, sy: number, ch: ChassisKind): Uint8Array {
  const seen = new Uint8Array(m.w * m.h);
  const q: number[] = [];
  if (!passable(m, sx, sy, ch)) return seen;
  seen[sy * m.w + sx] = 1;
  q.push(sy * m.w + sx);
  while (q.length) {
    const i = q.pop()!;
    const x = i % m.w;
    const y = (i - x) / m.w;
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const nx = x + dx;
      const ny = y + dy;
      if (!passable(m, nx, ny, ch)) continue;
      const j = ny * m.w + nx;
      if (seen[j]) continue;
      seen[j] = 1;
      q.push(j);
    }
  }
  return seen;
}
