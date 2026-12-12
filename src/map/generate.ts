import { Rng, makeNoise } from '../core/rng';
import { Tile, type FactoryKind, type MapData, type Side, type Structure } from '../core/types';
import { reachable } from './grid';
import { astar } from './pathfind';
import { placeStructures } from './placement';

/**
 * Procedural battlefield. Design principles (derived from the classic
 * "robots + factories" RTS layout):
 *  - two home bases at opposite ends, neutral bases in the contested middle;
 *  - every factory type exists on both halves so each side has a fair, nearby
 *    supply, plus extra factories in the middle worth fighting over;
 *  - impassable ridges and chasms split the field into lanes; rough ground
 *    rewards fast-but-fragile hover chassis that can also cross chasms.
 * Fairness: the map is point-symmetric (180° rotation around the centre).
 */
export function generateMap(seed: number): MapData {
  for (let attempt = 0; attempt < 20; attempt++) {
    const m = tryGenerate(seed + attempt * 7919);
    if (m) return { ...m, seed };
  }
  throw new Error('map generation failed for seed ' + seed);
}

function tryGenerate(seed: number): MapData | null {
  const rng = new Rng(seed);
  const w = 2 * rng.int(26, 32);
  const h = w;
  const N = w * h;
  const tiles = new Uint8Array(N);
  const height = new Float32Array(N);
  const noise = makeNoise(rng);
  const rough = makeNoise(rng);
  const scale = rng.range(0.07, 0.11);
  const wallT = rng.range(0.64, 0.7);
  const chasmT = rng.range(0.27, 0.33);
  const mirror = (i: number) => N - 1 - i;

  for (let i = 0; i < N; i++) {
    const j = Math.min(i, mirror(i)); // canonical half -> symmetric result
    const x = j % w;
    const y = (j - x) / w;
    const n = noise(x * scale, y * scale, 4);
    const r = rough(x * 0.18, y * 0.18, 2);
    let t: Tile = Tile.Flat;
    if (x === 0 || y === 0 || x === w - 1 || y === h - 1) t = Tile.Wall;
    else if (n > wallT) t = Tile.Wall;
    else if (n < chasmT) t = Tile.Chasm;
    else if (n > wallT - 0.06 || r > 0.68) t = Tile.Rough;
    tiles[i] = t;
    height[i] = t === Tile.Wall ? 0.9 + (n - wallT) * 4 : t === Tile.Chasm ? -1.2 : t === Tile.Rough ? 0.12 : 0;
  }

  const m: MapData = { seed, w, h, tiles, blocked: new Uint8Array(N), height, structures: [] };
  const structures = placeStructures(m, rng);
  if (!structures) return null;
  m.structures = structures;

  // clear ground around every structure (mirrored placement keeps symmetry)
  for (const s of structures) clearDisk(m, s.tx, s.ty, s.kind === 'base' ? 3.2 : 2.2);
  for (const s of structures) m.blocked[s.ty * w + s.tx] = 1;

  if (!connect(m)) return null;
  return m;
}

function clearDisk(m: MapData, cx: number, cy: number, r: number) {
  for (let y = Math.floor(cy - r); y <= cy + r; y++) {
    for (let x = Math.floor(cx - r); x <= cx + r; x++) {
      if (x <= 0 || y <= 0 || x >= m.w - 1 || y >= m.h - 1) continue;
      if ((x - cx) ** 2 + (y - cy) ** 2 > r * r) continue;
      m.tiles[y * m.w + x] = Tile.Flat;
      m.height[y * m.w + x] = 0;
    }
  }
}

/** Ensure every structure is reachable on foot from the player home; carve symmetric corridors if not. */
function connect(m: MapData): boolean {
  const home = m.structures.find((s) => s.home === 0)!;
  const N = m.w * m.h;
  for (let pass = 0; pass < 12; pass++) {
    const seen = reachable(m, home.tx + 1, home.ty, 'walker');
    const missing = m.structures.filter((s) => !padReachable(m, s, seen));
    if (!missing.length) return true;
    const s = missing[0];
    const carveCost = (x: number, y: number) => {
      if (x <= 0 || y <= 0 || x >= m.w - 1 || y >= m.h - 1) return Infinity;
      const i = y * m.w + x;
      if (m.blocked[i]) return Infinity;
      const t = m.tiles[i];
      return t === Tile.Wall ? 6 : t === Tile.Chasm ? 4 : 1;
    };
    const path = astar(m, home.tx + 1, home.ty, s.tx + 1, s.ty, carveCost, N * 4);
    if (!path) return false;
    for (const i of path) {
      for (const k of [i, N - 1 - i]) {
        if (m.blocked[k]) continue;
        if (m.tiles[k] === Tile.Wall || m.tiles[k] === Tile.Chasm) {
          m.tiles[k] = Tile.Rough;
          m.height[k] = 0.12;
        }
      }
    }
  }
  return false;
}

function padReachable(m: MapData, s: Structure, seen: Uint8Array): boolean {
  for (let dy = -1; dy <= 1; dy++)
    for (let dx = -1; dx <= 1; dx++) {
      if (!dx && !dy) continue;
      if (seen[(s.ty + dy) * m.w + s.tx + dx]) return true;
    }
  return false;
}

export function makeStructure(id: number, kind: 'base' | 'factory', tx: number, ty: number, owner: Side, home: Side, ftype?: FactoryKind): Structure {
  return { id, kind, ftype, tx, ty, owner, capSide: -1, progress: 0, home };
}
