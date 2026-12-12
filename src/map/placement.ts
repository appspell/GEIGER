import type { Rng } from '../core/rng';
import { FACTORY_KINDS, type FactoryKind, type MapData, type Side, type Structure } from '../core/types';

interface P {
  x: number;
  y: number;
}

/**
 * Places structures in mirrored pairs (180° rotation). Player home sits in the
 * bottom-left area, the enemy home mirrors it. Each factory kind appears once
 * in each side's "backyard"; neutral bases and bonus factories go to the
 * contested middle where both homes are roughly equidistant.
 */
export function placeStructures(m: MapData, rng: Rng): Structure[] | null {
  const { w, h } = m;
  const mir = (p: P): P => ({ x: w - 1 - p.x, y: h - 1 - p.y });
  const placed: { p: P; r: number }[] = [];
  const out: Structure[] = [];
  let id = 1;

  const free = (p: P, r: number) => {
    const q = mir(p);
    if (Math.hypot(p.x - q.x, p.y - q.y) < r * 2) return false;
    return placed.every((o) => Math.hypot(o.p.x - p.x, o.p.y - p.y) >= Math.max(r, o.r) && Math.hypot(o.p.x - q.x, o.p.y - q.y) >= Math.max(r, o.r));
  };
  const add = (p: P, r: number, kind: 'base' | 'factory', owner: [Side, Side], home: [Side, Side], ftype?: FactoryKind) => {
    const q = mir(p);
    placed.push({ p, r }, { p: q, r });
    out.push({ id: id++, kind, ftype, tx: p.x, ty: p.y, owner: owner[0], capSide: -1, progress: 0, home: home[0] });
    out.push({ id: id++, kind, ftype, tx: q.x, ty: q.y, owner: owner[1], capSide: -1, progress: 0, home: home[1] });
  };
  const sample = (test: (p: P) => boolean, r: number): P | null => {
    for (let i = 0; i < 500; i++) {
      const p = { x: rng.int(4, w - 5), y: rng.int(4, h - 5) };
      if (test(p) && free(p, r)) return p;
    }
    return null;
  };

  // home bases
  const home = sample((p) => p.x <= w * 0.3 && p.y >= h * 0.7 && p.y <= h - 6 && p.x >= 5, 10);
  if (!home) return null;
  add(home, 10, 'base', [0, 1], [0, 1]);
  const enemy = mir(home);
  const D = Math.hypot(home.x - enemy.x, home.y - enemy.y);
  const dP = (p: P) => Math.hypot(p.x - home.x, p.y - home.y);
  const dE = (p: P) => Math.hypot(p.x - enemy.x, p.y - enemy.y);

  // neutral bases in the contested band
  const neutralPairs = rng.int(1, 2);
  for (let i = 0; i < neutralPairs; i++) {
    const p = sample((q) => dP(q) >= D * 0.33 && dE(q) / dP(q) > 0.85 && dE(q) / dP(q) < 1.35, 9);
    if (!p) return null;
    add(p, 9, 'base', [-1, -1], [-1, -1]);
  }

  // one of each factory kind in each backyard
  const kinds = [...FACTORY_KINDS].sort(() => rng.next() - 0.5);
  for (const k of kinds) {
    const p = sample((q) => dP(q) >= 5 && dP(q) <= D * 0.5 && dP(q) < dE(q) * 0.72, 5.5);
    if (!p) return null;
    add(p, 5.5, 'factory', [-1, -1], [-1, -1], k);
  }

  // bonus contested factories
  const extra = rng.int(2, 3);
  for (let i = 0; i < extra; i++) {
    const p = sample((q) => dP(q) >= D * 0.3 && dP(q) / dE(q) > 0.72 && dP(q) / dE(q) < 1.0, 5.5);
    if (!p) return null;
    add(p, 5.5, 'factory', [-1, -1], [-1, -1], rng.pick(FACTORY_KINDS));
  }
  return out;
}
