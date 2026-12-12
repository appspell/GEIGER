import { CHASSIS, designTotal } from '../core/config';
import type { World } from './world';

/** Knobs the enemy commander reads every think. */
export interface Tuning {
  income: number; // enemy income multiplier
  think: number; // seconds between commander decisions
  aggression: number; // share of new robots sent to attack (vs hunt nearby)
  cap: number; // max enemy robots alive
  maxTier: number; // how many robot templates (weakest first) it may use
  captureBots: number; // robots kept busy capturing
  peaceful: boolean; // early grace period: capture only, no attacks
  spareHome: boolean; // leave the player's home base alone while they are struggling
}

export function tuningFor(skill: number, day: number): Tuning {
  const s = Math.max(0, Math.min(1, skill));
  return {
    income: 0.35 + 1.05 * s,
    think: 4.2 - 3.2 * s,
    aggression: 0.05 + 0.6 * s,
    cap: Math.round(3 + 13 * s),
    maxTier: 2 + Math.round(7 * s),
    captureBots: 2 + Math.round(3 * s),
    peaceful: day < 24 - 17 * s, // ~3 min of peace for a newcomer, ~1 min for a veteran
    spareHome: s < 0.15,
  };
}

const CHEAPEST = CHASSIS.walker.cost + 5;

/**
 * Adaptive difficulty. Watches how the player is doing and moves `skill`
 * (0 = gentle, 1 = brutal): it eases fast when the player is losing or seems
 * stuck, and ramps up slowly while the player is comfortably ahead.
 */
export class Director {
  skill: number;
  /** -1 easing, 0 steady, +1 ramping: for the HUD threat meter. */
  trend = 0;
  stuck = false;
  private t = 0;
  private lastBuilt = 0;
  private lastBuildTime = 0;

  constructor(private w: World, readonly adaptive: boolean, fixed = 0.25) {
    this.skill = adaptive ? 0.2 : fixed;
  }

  tuning(): Tuning {
    return tuningFor(this.skill, this.w.day);
  }

  /** Player performance in 0..1 (0.5 = even). */
  performance(): number {
    const w = this.w;
    let p = 0;
    let e = 0;
    for (const s of w.structures) {
      const v = s.kind === 'base' ? 3 : 1;
      if (s.owner === 0) p += v;
      else if (s.owner === 1) e += v;
    }
    const share = p / (p + e || 1);
    let ap = 0;
    let ae = 0;
    for (const r of w.robots) {
      if (!r.alive) continue;
      if (r.side === 0) ap += designTotal(r.design);
      else ae += designTotal(r.design);
    }
    const army = (ap + 10) / (ap + ae + 20);
    const kills = (w.stats.lost[1] + 1) / (w.stats.lost[0] + w.stats.lost[1] + 2);
    return share * 0.5 + army * 0.3 + kills * 0.2;
  }

  update(dt: number) {
    if (!this.adaptive) return;
    const w = this.w;
    if (w.stats.built[0] !== this.lastBuilt) {
      this.lastBuilt = w.stats.built[0];
      this.lastBuildTime = w.time;
    }
    this.t -= dt;
    if (this.t > 0) return;
    this.t = 2;
    // stuck: no robots in the field for a while although they could afford one
    const idle = w.time - this.lastBuildTime;
    this.stuck = w.aliveCount(0) === 0 && w.res[0].general >= CHEAPEST && idle > 20;
    const perf = this.performance();
    let d = 0;
    if (this.stuck) d = -0.06;
    else if (perf < 0.38) d = -0.05 * (1 + (0.38 - perf) * 4);
    else if (perf < 0.48) d = -0.015;
    else if (perf > 0.62) d = 0.03 * (1 + (perf - 0.62) * 4);
    else if (perf > 0.53) d = 0.012;
    // never get brutal in the first days, whatever happens
    const ceiling = Math.min(1, 0.35 + w.day * 0.04);
    this.skill = Math.max(0, Math.min(ceiling, this.skill + d));
    this.trend = d > 0.004 ? 1 : d < -0.004 ? -1 : 0;
  }
}
