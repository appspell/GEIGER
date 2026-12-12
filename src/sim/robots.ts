import type { Robot, Vec2 } from '../core/types';
import { nearestPassable, passableWorld, speedMul } from '../map/grid';
import { findPath } from '../map/pathfind';
import { fireWeapons, detonate } from './combat';
import { think } from './orders';
import type { World } from './world';

export function setGoal(r: Robot, g: Vec2 | null) {
  if (!g) {
    r.goal = null;
    r.path = [];
    return;
  }
  if (!r.goal || Math.hypot(g.x - r.goal.x, g.z - r.goal.z) > 0.9) {
    r.goal = { x: g.x, z: g.z };
    r.path = [];
    r.repathT = 0;
  }
}

export function updateRobot(w: World, r: Robot, dt: number) {
  fireWeapons(w, r, dt);
  if (r.design.core && shouldDetonate(w, r)) {
    detonate(w, r);
    return;
  }
  r.thinkT -= dt;
  if (r.thinkT <= 0) {
    r.thinkT = 0.4 + w.rng.next() * 0.3;
    think(w, r);
  }
  const k = r.order.kind;
  const engaged = r.target !== -1 && (k === 'hunt' || k === 'guard' || k === 'hold');
  if (r.goal && !engaged) move(w, r, dt);
  // aim
  let aim = r.heading;
  const t = r.target !== -1 ? w.robot(r.target) : undefined;
  if (t) aim = Math.atan2(t.z - r.z, t.x - r.x);
  r.turret = turn(r.turret, aim, 6 * dt);
  // stuck detection
  r.stuckT += dt;
  if (r.stuckT > 1.5) {
    const moved = Math.hypot(r.x - r.lastX, r.z - r.lastZ);
    if (r.goal && !engaged && moved < 0.2) {
      r.path = [];
      r.repathT = 0;
      // nudge to a random neighbour to break deadlocks
      const a = w.rng.next() * Math.PI * 2;
      const nx = r.x + Math.cos(a) * 0.3;
      const nz = r.z + Math.sin(a) * 0.3;
      if (passableWorld(w.map, nx, nz, r.design.chassis)) {
        r.x = nx;
        r.z = nz;
      }
    }
    r.stuckT = 0;
    r.lastX = r.x;
    r.lastZ = r.z;
  }
}

function shouldDetonate(w: World, r: Robot): boolean {
  if (r.detonate) return true;
  let near = 0;
  for (const e of w.robots) if (e.alive && e.side !== r.side && Math.hypot(e.x - r.x, e.z - r.z) < 2.6) near++;
  if (near >= 3) return true;
  if (near >= 1 && r.hp < r.maxHp * 0.4) return true;
  const s = r.goalStructure >= 0 ? w.structure(r.goalStructure) : undefined;
  if (s && s.owner !== -1 && s.owner !== r.side && Math.hypot(s.tx + 0.5 - r.x, s.ty + 0.5 - r.z) < 2.2) return true;
  return false;
}

function move(w: World, r: Robot, dt: number) {
  const g = r.goal!;
  const m = w.map;
  const ch = r.design.chassis;
  if (Math.hypot(g.x - r.x, g.z - r.z) < 0.25) {
    setGoal(r, null);
    return;
  }
  r.repathT -= dt;
  if (!r.path.length || r.repathT <= 0) {
    let p = findPath(m, r, g, ch);
    if (!p) {
      const alt = nearestPassable(m, Math.floor(g.x), Math.floor(g.z), ch, 4);
      if (alt) {
        r.goal = { x: alt.x + 0.5, z: alt.y + 0.5 };
        p = findPath(m, r, r.goal, ch);
      }
    }
    if (!p || !p.length) {
      setGoal(r, null);
      return;
    }
    r.path = p;
    r.pathIdx = 0;
    r.repathT = 4 + w.rng.next() * 2;
  }
  let wp = r.path[r.pathIdx];
  while (wp && Math.hypot(wp.x - r.x, wp.z - r.z) < 0.2) {
    r.pathIdx++;
    wp = r.path[r.pathIdx];
  }
  if (!wp) {
    setGoal(r, null);
    return;
  }
  const dx = wp.x - r.x;
  const dz = wp.z - r.z;
  const d = Math.hypot(dx, dz);
  const want = Math.atan2(dz, dx);
  r.heading = turn(r.heading, want, (ch === 'tracks' ? 4 : 8) * dt);
  // slow down while turning sharply (tracks pivot in place)
  const align = Math.max(0, Math.cos(angDiff(r.heading, want)));
  const v = r.speed * speedMul(m, r.x, r.z, ch) * (ch === 'tracks' ? align * align : 0.4 + 0.6 * align);
  const step = Math.min(d, v * dt);
  const nx = r.x + (dx / d) * step;
  const nz = r.z + (dz / d) * step;
  if (passableWorld(m, nx, nz, ch)) {
    r.x = nx;
    r.z = nz;
  } else if (passableWorld(m, nx, r.z, ch)) r.x = nx;
  else if (passableWorld(m, r.x, nz, ch)) r.z = nz;
  else r.repathT = 0;
}

export function angDiff(a: number, b: number) {
  let d = b - a;
  while (d > Math.PI) d -= Math.PI * 2;
  while (d < -Math.PI) d += Math.PI * 2;
  return d;
}

function turn(a: number, b: number, maxStep: number) {
  const d = angDiff(a, b);
  return a + Math.max(-maxStep, Math.min(maxStep, d));
}
