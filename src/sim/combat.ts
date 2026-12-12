import { BASE_ACCURACY, BASE_GUN, CIRCUIT, CORE, WEAPONS } from '../core/config';
import type { Robot } from '../core/types';
import type { World } from './world';

export function weaponRange(r: Robot, i: number) {
  return WEAPONS[r.design.weapons[i]].range + (r.design.circuit ? CIRCUIT.rangeBonus : 0);
}

export function maxRange(r: Robot) {
  let m = 0;
  for (let i = 0; i < r.design.weapons.length; i++) m = Math.max(m, weaponRange(r, i));
  return m;
}

/** Nearest (or, with tactical AI, weakest) enemy within `range`. */
export function pickTarget(w: World, r: Robot, range: number): Robot | undefined {
  let best: Robot | undefined;
  let bestScore = Infinity;
  for (const e of w.robots) {
    if (!e.alive || e.side === r.side) continue;
    const d = Math.hypot(e.x - r.x, e.z - r.z);
    if (d > range) continue;
    const score = r.design.circuit ? e.hp / e.maxHp + d * 0.05 : d;
    if (score < bestScore) {
      bestScore = score;
      best = e;
    }
  }
  return best;
}

export function nearestEnemy(w: World, r: Robot, within = Infinity): Robot | undefined {
  let best: Robot | undefined;
  let bd = within;
  for (const e of w.robots) {
    if (!e.alive || e.side === r.side) continue;
    const d = Math.hypot(e.x - r.x, e.z - r.z);
    if (d < bd) {
      bd = d;
      best = e;
    }
  }
  return best;
}

export function fireWeapons(w: World, r: Robot, dt: number) {
  const acc = BASE_ACCURACY + (r.design.circuit ? CIRCUIT.accBonus : 0);
  r.target = -1;
  for (let i = 0; i < r.design.weapons.length; i++) {
    r.cooldowns[i] -= dt;
    const kind = r.design.weapons[i];
    const spec = WEAPONS[kind];
    const t = pickTarget(w, r, weaponRange(r, i));
    if (!t) continue;
    r.target = t.id;
    if (r.cooldowns[i] > 0) continue;
    r.cooldowns[i] = spec.cooldown * (0.9 + w.rng.next() * 0.2);
    const moving = Math.hypot(t.x - t.px, t.z - t.pz) > 0.01;
    const hit = w.rng.next() < acc - (moving && t.design.chassis === 'hover' ? 0.1 : 0);
    if (spec.projSpeed === 0) {
      w.events.push({ type: 'shot', weapon: kind, from: r.id, x: r.x, z: r.z, tx: t.x, tz: t.z, hit, side: r.side });
      if (hit) damage(w, t, spec.dmg);
      continue;
    }
    const d = Math.hypot(t.x - r.x, t.z - r.z);
    const dur = d / spec.projSpeed;
    const steps = dur * 30;
    let tx = t.x + (t.x - t.px) * steps;
    let tz = t.z + (t.z - t.pz) * steps;
    if (!hit) {
      const a = w.rng.next() * Math.PI * 2;
      const off = 0.7 + w.rng.next() * 0.6;
      tx += Math.cos(a) * off;
      tz += Math.sin(a) * off;
    }
    w.projectiles.push({ id: 0, side: r.side, weapon: kind, x: r.x, z: r.z, sx: r.x, sz: r.z, tx, tz, t: 0, dur: Math.max(0.05, dur), target: t.id, hit, dmg: spec.dmg });
    w.events.push({ type: 'shot', weapon: kind, from: r.id, x: r.x, z: r.z, tx, tz, hit, side: r.side });
  }
}

export function damage(w: World, r: Robot, dmg: number) {
  if (!r.alive) return;
  r.hp -= dmg;
  if (r.hp <= 0) w.kill(r);
}

export function updateProjectiles(w: World, dt: number) {
  const keep = [];
  for (const p of w.projectiles) {
    p.t += dt;
    const k = Math.min(1, p.t / p.dur);
    p.x = p.sx + (p.tx - p.sx) * k;
    p.z = p.sz + (p.tz - p.sz) * k;
    if (k < 1) {
      keep.push(p);
      continue;
    }
    w.events.push({ type: 'impact', weapon: p.weapon, x: p.x, z: p.z, hit: p.hit });
    const t = w.robot(p.target);
    if (p.hit && t && Math.hypot(t.x - p.x, t.z - p.z) < 1.0) damage(w, t, p.dmg);
    const splash = WEAPONS[p.weapon].splash;
    if (splash > 0) {
      for (const e of w.robots) {
        if (!e.alive || e.side === p.side || e.id === p.target) continue;
        if (Math.hypot(e.x - p.x, e.z - p.z) <= splash) damage(w, e, p.dmg * 0.5);
      }
    }
  }
  w.projectiles = keep;
}

/** Fusion core blast: wipes every robot nearby (both sides) and neutralises structures. */
export function detonate(w: World, r: Robot) {
  const R = CORE.radius;
  w.events.push({ type: 'blast', x: r.x, z: r.z, r: R });
  for (const e of w.robots) {
    if (e.alive && Math.hypot(e.x - r.x, e.z - r.z) <= R) w.kill(e);
  }
  w.kill(r);
  for (const s of w.structures) {
    if (s.owner === -1) continue;
    if (Math.hypot(s.tx + 0.5 - r.x, s.ty + 0.5 - r.z) > R + 0.5) continue;
    const prev = s.owner;
    s.owner = -1;
    s.progress = 0;
    s.capSide = -1;
    w.events.push({ type: 'capture', id: s.id, owner: -1, prev });
  }
}

/** Owned bases carry a light defence turret so a lone robot cannot walk in. */
export function baseDefense(w: World, dt: number, cds: Map<number, number>) {
  for (const s of w.structures) {
    if (s.kind !== 'base' || s.owner === -1) continue;
    const cd = (cds.get(s.id) ?? 0) - dt;
    cds.set(s.id, cd);
    if (cd > 0) continue;
    const x = s.tx + 0.5;
    const z = s.ty + 0.5;
    let best: Robot | undefined;
    let bd = BASE_GUN.range;
    for (const e of w.robots) {
      if (!e.alive || e.side === s.owner) continue;
      const d = Math.hypot(e.x - x, e.z - z);
      if (d < bd) {
        bd = d;
        best = e;
      }
    }
    if (!best) continue;
    cds.set(s.id, BASE_GUN.cooldown);
    const hit = w.rng.next() < BASE_ACCURACY;
    w.events.push({ type: 'shot', weapon: 'laser', from: -s.id, x, z, tx: best.x, tz: best.z, hit, side: s.owner });
    if (hit) damage(w, best, BASE_GUN.dmg);
  }
}
