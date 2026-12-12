import { ROBOT_CAP, canAfford, designTotal } from '../core/config';
import type { Design, OrderKind, Robot, Structure } from '../core/types';
import { Director } from './director';
import type { World } from './world';

interface Template {
  d: Design;
  minDay: number;
  weight: number;
}

const T = (chassis: Design['chassis'], weapons: Design['weapons'], core = false, circuit = false): Design => ({ chassis, weapons, core, circuit });

const TEMPLATES: Template[] = [
  { d: T('walker', ['cannon']), minDay: 0, weight: 3 },
  { d: T('hover', ['cannon']), minDay: 0, weight: 2 },
  { d: T('walker', ['rocket']), minDay: 2, weight: 2 },
  { d: T('tracks', ['cannon', 'rocket']), minDay: 4, weight: 3 },
  { d: T('hover', ['laser']), minDay: 5, weight: 2 },
  { d: T('tracks', ['laser', 'rocket'], false, true), minDay: 8, weight: 3 },
  { d: T('walker', ['cannon', 'laser'], false, true), minDay: 7, weight: 2 },
  { d: T('tracks', ['cannon', 'rocket', 'laser'], false, true), minDay: 12, weight: 2 },
  { d: T('hover', [], true), minDay: 10, weight: 1 },
];

export type Difficulty = 'adaptive' | 'easy' | 'normal' | 'hard';

const FIXED_SKILL = { easy: 0.08, normal: 0.5, hard: 0.95, adaptive: 0.2 };

/** Computer commander: builds robots and hands out orders. */
export class Commander {
  private t = 0;
  private planned: Design | null = null;
  private waited = 0;
  private reviewT = 0;
  readonly director: Director;
  constructor(private w: World, readonly side: 0 | 1, readonly level: Difficulty = 'normal') {
    this.director = new Director(w, level === 'adaptive', FIXED_SKILL[level]);
  }

  private get tune() {
    return this.director.tuning();
  }

  update(dt: number) {
    this.director.update(dt);
    this.t -= dt;
    this.reviewT -= dt;
    if (this.t > 0) return;
    const tune = this.tune;
    this.w.incomeMul[this.side] = tune.income;
    const spared = this.w.spared[this.side];
    spared.clear();
    if (tune.spareHome || this.director.stuck) for (const s of this.w.structures) if (s.home === 1 - this.side) spared.add(s.id);
    const think = tune.think;
    this.t = think;
    this.waited += think;
    this.tryBuild();
    if (this.reviewT <= 0) {
      this.reviewT = 6;
      this.review();
    }
  }

  private mine(): Robot[] {
    return this.w.robots.filter((r) => r.alive && r.side === this.side);
  }

  private tryBuild() {
    const w = this.w;
    const bases = w.basesOf(this.side);
    const tune = this.tune;
    if (!bases.length || w.aliveCount(this.side) >= Math.min(ROBOT_CAP, tune.cap)) return;
    const res = w.res[this.side];
    if (!this.planned) {
      const pool = TEMPLATES.slice(0, tune.maxTier).filter((t) => t.minDay <= w.day && (tune.maxTier > 7 || !t.d.core));
      let sum = pool.reduce((s, t) => s + t.weight, 0);
      let roll = w.rng.next() * sum;
      this.planned = pool[0].d;
      for (const t of pool) {
        roll -= t.weight;
        if (roll <= 0) {
          this.planned = t.d;
          break;
        }
      }
      this.waited = 0;
    }
    let d = this.planned;
    if (!canAfford(res, d)) {
      // don't save forever: fall back to the best affordable design
      if (this.waited < 25 && this.mine().length >= 2) return;
      const ok = TEMPLATES.slice(0, tune.maxTier).filter((t) => t.minDay <= w.day && canAfford(res, t.d)).sort((a, b) => designTotal(b.d) - designTotal(a.d));
      if (!ok.length) return;
      d = ok[0].d;
    }
    const base = this.pickBase(bases);
    const r = w.build(this.side, d, base.id);
    if (typeof r === 'string') return;
    this.planned = null;
    w.setOrder(r, { kind: this.orderFor(r) });
  }

  private pickBase(bases: Structure[]): Structure {
    const enemyHome = this.w.structures.find((s) => s.home === 1 - this.side)!;
    let best = bases[0];
    let bd = Infinity;
    for (const b of bases) {
      const d = Math.hypot(b.tx - enemyHome.tx, b.ty - enemyHome.ty);
      if (d < bd) {
        bd = d;
        best = b;
      }
    }
    return best;
  }

  private threatened(): Structure | undefined {
    const w = this.w;
    return w.basesOf(this.side).find((b) => w.robots.some((e) => e.alive && e.side !== this.side && Math.hypot(e.x - b.tx - 0.5, e.z - b.ty - 0.5) < 9));
  }

  private orderFor(r: Robot): OrderKind {
    const tune = this.tune;
    if (r.design.core) return tune.peaceful ? 'guard' : 'assault';
    const mine = this.mine();
    const count = (k: OrderKind) => mine.filter((m) => m.id !== r.id && m.order.kind === k).length;
    // neutral structures first; during the grace period never go after the player's
    const open = this.w.structures.filter((s) => s.owner === -1 || (!tune.peaceful && s.owner !== this.side)).length;
    if (count('capture') < Math.min(open, tune.captureBots)) return 'capture';
    if (this.threatened() && count('guard') < 3) return 'guard';
    if (tune.peaceful) return 'guard';
    return this.w.rng.next() < tune.aggression ? 'assault' : 'hunt';
  }

  /** Re-task idle robots and pull defenders back when a base is attacked. */
  private review() {
    const w = this.w;
    const mine = this.mine();
    for (const r of mine) if (r.order.kind === 'hold') w.setOrder(r, { kind: this.orderFor(r) });
    const b = this.threatened();
    if (b) {
      const guards = mine.filter((r) => r.order.kind === 'guard').length;
      const helpers = mine
        .filter((r) => r.order.kind === 'hunt' && !r.design.core)
        .sort((a, c) => Math.hypot(a.x - b.tx - 0.5, a.z - b.ty - 0.5) - Math.hypot(c.x - b.tx - 0.5, c.z - b.ty - 0.5))
        .slice(0, Math.max(0, 2 - guards));
      for (const r of helpers) w.setOrder(r, { kind: 'guard', x: b.tx + 0.5, z: b.ty + 0.5 });
    }
    // late game: if we hold a big army, push everyone on the offensive
    if (!this.tune.peaceful && mine.length >= ROBOT_CAP - 3) {
      for (const r of mine) if (r.order.kind === 'guard' && !this.threatened()) w.setOrder(r, { kind: 'assault' });
    }
  }
}
