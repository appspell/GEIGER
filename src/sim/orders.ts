import type { Robot, Structure, Vec2 } from '../core/types';
import { nearestPassable } from '../map/grid';
import { nearestEnemy } from './combat';
import { captureRadius } from './economy';
import { setGoal } from './robots';
import type { World } from './world';

/** Re-evaluates a robot's order and sets its navigation goal. */
export function think(w: World, r: Robot) {
  const o = r.order;
  switch (o.kind) {
    case 'hold':
      setGoal(r, null);
      r.goalStructure = -1;
      return;
    case 'move': {
      if (Math.hypot(o.x! - r.x, o.z! - r.z) < 0.5) {
        r.order = { kind: 'hold' };
        setGoal(r, null);
      } else setGoal(r, { x: o.x!, z: o.z! });
      return;
    }
    case 'capture':
      return thinkCapture(w, r, false);
    case 'assault':
      return thinkCapture(w, r, true);
    case 'hunt':
      return thinkHunt(w, r);
    case 'guard':
      return thinkGuard(w, r);
  }
}

function thinkHunt(w: World, r: Robot) {
  let t = r.order.targetId !== undefined ? w.robot(r.order.targetId) : undefined;
  if (!t) {
    r.order.targetId = undefined;
    t = nearestEnemy(w, r);
  }
  if (!t) {
    r.order = { kind: 'assault' };
    return thinkCapture(w, r, true);
  }
  r.goalStructure = -1;
  setGoal(r, { x: t.x, z: t.z });
}

function thinkGuard(w: World, r: Robot) {
  if (r.order.x === undefined) {
    const own = w.structures.filter((s) => s.kind === 'base' && s.owner === r.side);
    const b = closest(own, r);
    if (!b) {
      r.order = { kind: 'hunt' };
      return;
    }
    r.order.x = b.tx + 0.5;
    r.order.z = b.ty + 0.5;
  }
  const ax = r.order.x!;
  const az = r.order.z!;
  const threat = w.robots.filter((e) => e.alive && e.side !== r.side && Math.hypot(e.x - ax, e.z - az) < 8);
  if (threat.length) {
    threat.sort((a, b) => Math.hypot(a.x - r.x, a.z - r.z) - Math.hypot(b.x - r.x, b.z - r.z));
    setGoal(r, { x: threat[0].x, z: threat[0].z });
    return;
  }
  if (Math.hypot(ax - r.x, az - r.z) > 3.5) {
    const a = (r.id * 2.399) % (Math.PI * 2);
    const p = nearestPassable(w.map, Math.floor(ax + Math.cos(a) * 2.5), Math.floor(az + Math.sin(a) * 2.5), r.design.chassis, 3);
    setGoal(r, p ? { x: p.x + 0.5, z: p.y + 0.5 } : null);
  } else setGoal(r, null);
}

function thinkCapture(w: World, r: Robot, assault: boolean) {
  const enemy = (1 - r.side) as 0 | 1;
  let s = r.order.targetId !== undefined ? w.structure(r.order.targetId) : undefined;
  if (s && s.owner === r.side) {
    r.order.targetId = undefined;
    s = undefined;
  }
  if (!s) {
    const cur = r.goalStructure >= 0 ? w.structure(r.goalStructure) : undefined;
    if (cur && cur.owner !== r.side && isNear(r, cur)) s = cur; // keep at it while on the pad
    else s = chooseStructure(w, r, assault, enemy);
  }
  if (!s) {
    // nothing left to take: hunt if any enemy, else guard
    r.order = nearestEnemy(w, r) ? { kind: 'hunt' } : { kind: 'guard' };
    return;
  }
  if (r.goalStructure !== s.id) {
    r.goalStructure = s.id;
    setGoal(r, padPoint(w, r, s));
  } else if (isNear(r, s)) setGoal(r, null);
  else if (!r.goal) setGoal(r, padPoint(w, r, s));
}

function isNear(r: Robot, s: Structure) {
  return Math.hypot(s.tx + 0.5 - r.x, s.ty + 0.5 - r.z) < captureRadius(s) * 0.95;
}

function chooseStructure(w: World, r: Robot, assault: boolean, enemy: 0 | 1): Structure | undefined {
  let best: Structure | undefined;
  let bs = Infinity;
  for (const s of w.structures) {
    if (s.owner === r.side) continue;
    if (w.spared[r.side].has(s.id)) continue;
    if (assault && s.owner !== enemy) continue;
    let score = Math.hypot(s.tx + 0.5 - r.x, s.ty + 0.5 - r.z);
    if (assault) score *= s.kind === 'base' ? 0.6 : 1;
    else score *= s.kind === 'base' ? (s.owner === -1 ? 1.1 : 1.6) : 1;
    // spread out: penalise targets other allies already claimed
    for (const a of w.robots) if (a.alive && a.side === r.side && a.id !== r.id && a.goalStructure === s.id) score += 6;
    if (score < bs) {
      bs = score;
      best = s;
    }
  }
  if (!best && assault) return chooseStructure(w, r, false, enemy);
  return best;
}

function padPoint(w: World, r: Robot, s: Structure): Vec2 | null {
  const R = captureRadius(s) * 0.55;
  const a = Math.atan2(r.z - (s.ty + 0.5), r.x - (s.tx + 0.5)) + ((r.id % 5) - 2) * 0.5;
  const p = nearestPassable(w.map, Math.floor(s.tx + 0.5 + Math.cos(a) * R), Math.floor(s.ty + 0.5 + Math.sin(a) * R), r.design.chassis, 2);
  return p ? { x: p.x + 0.5, z: p.y + 0.5 } : null;
}

function closest<T extends Structure>(arr: T[], r: Robot): T | undefined {
  let best: T | undefined;
  let bd = Infinity;
  for (const s of arr) {
    const d = Math.hypot(s.tx + 0.5 - r.x, s.ty + 0.5 - r.z);
    if (d < bd) {
      bd = d;
      best = s;
    }
  }
  return best;
}
