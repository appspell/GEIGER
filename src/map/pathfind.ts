import type { ChassisKind, MapData, Vec2 } from '../core/types';
import { passable, tileCost } from './grid';

const SQ2 = Math.SQRT2;
const DIRS = [
  [1, 0, 1], [-1, 0, 1], [0, 1, 1], [0, -1, 1],
  [1, 1, SQ2], [1, -1, SQ2], [-1, 1, SQ2], [-1, -1, SQ2],
] as const;

/** Binary min-heap keyed by f-score. */
class Heap {
  ids: number[] = [];
  keys: number[] = [];
  push(id: number, k: number) {
    const a = this.ids;
    const b = this.keys;
    let i = a.length;
    a.push(id);
    b.push(k);
    while (i > 0) {
      const p = (i - 1) >> 1;
      if (b[p] <= k) break;
      a[i] = a[p];
      b[i] = b[p];
      i = p;
    }
    a[i] = id;
    b[i] = k;
  }
  pop(): number {
    const a = this.ids;
    const b = this.keys;
    const top = a[0];
    const lid = a.pop()!;
    const lk = b.pop()!;
    const n = a.length;
    if (n > 0) {
      let i = 0;
      for (;;) {
        let c = 2 * i + 1;
        if (c >= n) break;
        if (c + 1 < n && b[c + 1] < b[c]) c++;
        if (b[c] >= lk) break;
        a[i] = a[c];
        b[i] = b[c];
        i = c;
      }
      a[i] = lid;
      b[i] = lk;
    }
    return top;
  }
  get size() {
    return this.ids.length;
  }
}

export type CostFn = (x: number, y: number) => number; // Infinity = impassable

/** Generic 8-way A* on the tile grid. Returns tile indices from start to goal or null. */
export function astar(m: MapData, sx: number, sy: number, gx: number, gy: number, cost: CostFn, maxNodes = 20000): number[] | null {
  const W = m.w;
  const N = m.w * m.h;
  const g = new Float32Array(N).fill(Infinity);
  const came = new Int32Array(N).fill(-1);
  const closed = new Uint8Array(N);
  const start = sy * W + sx;
  const goal = gy * W + gx;
  const h = (x: number, y: number) => {
    const dx = Math.abs(x - gx);
    const dy = Math.abs(y - gy);
    return (dx + dy) + (SQ2 - 2) * Math.min(dx, dy);
  };
  const open = new Heap();
  g[start] = 0;
  open.push(start, h(sx, sy));
  let expanded = 0;
  while (open.size) {
    const cur = open.pop();
    if (cur === goal) break;
    if (closed[cur]) continue;
    closed[cur] = 1;
    if (++expanded > maxNodes) return null;
    const cx = cur % W;
    const cy = (cur - cx) / W;
    for (const [dx, dy, len] of DIRS) {
      const nx = cx + dx;
      const ny = cy + dy;
      if (nx < 0 || ny < 0 || nx >= W || ny >= m.h) continue;
      const c = cost(nx, ny);
      if (c === Infinity) continue;
      if (dx !== 0 && dy !== 0 && (cost(cx + dx, cy) === Infinity || cost(cx, cy + dy) === Infinity)) continue;
      const j = ny * W + nx;
      const ng = g[cur] + c * len;
      if (ng < g[j]) {
        g[j] = ng;
        came[j] = cur;
        open.push(j, ng + h(nx, ny));
      }
    }
  }
  if (came[goal] === -1 && goal !== start) return null;
  const out: number[] = [];
  for (let c = goal; c !== -1; c = came[c]) out.push(c);
  return out.reverse();
}

function lineClear(m: MapData, ax: number, az: number, bx: number, bz: number, ch: ChassisKind, maxCost: number): boolean {
  const dx = bx - ax;
  const dz = bz - az;
  const steps = Math.ceil(Math.hypot(dx, dz) / 0.2);
  for (let i = 1; i <= steps; i++) {
    const t = i / steps;
    // check a small footprint either side of the line so robots don't clip corners
    for (const o of [-0.3, 0, 0.3]) {
      const len = Math.hypot(dx, dz) || 1;
      const x = ax + dx * t + (-dz / len) * o;
      const z = az + dz * t + (dx / len) * o;
      const tx = Math.floor(x);
      const tz = Math.floor(z);
      if (!passable(m, tx, tz, ch)) return false;
      if (tileCost(m, tx, tz, ch) > maxCost) return false;
    }
  }
  return true;
}

/** Chassis-aware path from world pos to world goal; returns waypoints (world coords). */
export function findPath(m: MapData, from: Vec2, to: Vec2, ch: ChassisKind): Vec2[] | null {
  const sx = Math.floor(from.x);
  const sy = Math.floor(from.z);
  const gx = Math.floor(to.x);
  const gy = Math.floor(to.z);
  const cost: CostFn = (x, y) => (passable(m, x, y, ch) || (x === sx && y === sy) ? tileCost(m, x, y, ch) : Infinity);
  if (!passable(m, gx, gy, ch)) return null;
  const tiles = astar(m, sx, sy, gx, gy, cost);
  if (!tiles) return null;
  const pts: Vec2[] = tiles.map((i) => ({ x: (i % m.w) + 0.5, z: Math.floor(i / m.w) + 0.5 }));
  pts[pts.length - 1] = { x: to.x, z: to.z };
  // string-pull smoothing
  const out: Vec2[] = [];
  let anchor: Vec2 = { x: from.x, z: from.z };
  let i = 0;
  while (i < pts.length) {
    let j = pts.length - 1;
    while (j > i) {
      const maxC = Math.max(tileCost(m, Math.floor(anchor.x), Math.floor(anchor.z), ch), tileCost(m, Math.floor(pts[j].x), Math.floor(pts[j].z), ch));
      if (lineClear(m, anchor.x, anchor.z, pts[j].x, pts[j].z, ch, maxC)) break;
      j--;
    }
    out.push(pts[j]);
    anchor = pts[j];
    i = j + 1;
  }
  return out;
}
