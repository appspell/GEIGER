import { DAY_SECONDS, ROBOT_CAP, START_GENERAL, TICK, canAfford, isValidDesign, pay, robotStats } from '../core/config';
import type { FactionId } from '../core/factions';
import { Rng } from '../core/rng';
import { RES_KINDS, type Design, type MapData, type Order, type Projectile, type Resources, type Robot, type SimEvent, type Structure } from '../core/types';
import { nearestPassable, passableWorld as passableAt } from '../map/grid';
import { updateCapture, payIncome } from './economy';
import { baseDefense, updateProjectiles } from './combat';
import { updateRobot } from './robots';

const emptyRes = (): Resources => Object.fromEntries(RES_KINDS.map((k) => [k, 0])) as Resources;

export class World {
  readonly map: MapData;
  readonly rng: Rng;
  robots: Robot[] = [];
  projectiles: Projectile[] = [];
  res: [Resources, Resources] = [emptyRes(), emptyRes()];
  incomeMul: [number, number] = [1, 1];
  time = 0;
  day = 1;
  winner: 0 | 1 | -1 = -1;
  /** Cosmetic faction of each side (player, enemy). */
  factions: [FactionId, FactionId] = ['ironmark', 'stiltborn'];
  /** Structure ids each side's robots must not target (adaptive mercy). */
  spared: [Set<number>, Set<number>] = [new Set(), new Set()];
  events: SimEvent[] = [];
  stats = { built: [0, 0], lost: [0, 0] };
  private nextId = 1000;
  private dayT = 0;
  private byId = new Map<number, Robot>();
  private baseCd = new Map<number, number>();

  constructor(map: MapData, seed: number) {
    this.map = map;
    this.rng = new Rng(seed ^ 0x9e3779b9);
    this.res[0].general = START_GENERAL;
    this.res[1].general = START_GENERAL;
  }

  get structures(): Structure[] {
    return this.map.structures;
  }

  robot(id: number): Robot | undefined {
    const r = this.byId.get(id);
    return r && r.alive ? r : undefined;
  }

  structure(id: number): Structure | undefined {
    return this.map.structures.find((s) => s.id === id);
  }

  aliveCount(side: 0 | 1): number {
    let n = 0;
    for (const r of this.robots) if (r.alive && r.side === side) n++;
    return n;
  }

  basesOf(side: 0 | 1): Structure[] {
    return this.map.structures.filter((s) => s.kind === 'base' && s.owner === side);
  }

  /** Build a robot at one of `side`'s bases. Returns the robot or a reason string. */
  build(side: 0 | 1, d: Design, baseId: number): Robot | string {
    if (this.winner !== -1) return 'Game over';
    if (!isValidDesign(d)) return 'Needs a weapon';
    const base = this.structure(baseId);
    if (!base || base.owner !== side || base.kind !== 'base') return 'Not your base';
    if (this.aliveCount(side) >= ROBOT_CAP) return `Unit cap (${ROBOT_CAP})`;
    if (!canAfford(this.res[side], d)) return 'Not enough resources';
    const spot = this.spawnSpot(base, d);
    if (!spot) return 'Base exit blocked';
    pay(this.res[side], d);
    const st = robotStats(d);
    const r: Robot = {
      id: this.nextId++, side, design: { ...d, weapons: [...d.weapons] },
      x: spot.x, z: spot.z, px: spot.x, pz: spot.z, heading: side === 0 ? -Math.PI / 2 : Math.PI / 2, turret: 0,
      hp: st.maxHp, maxHp: st.maxHp, speed: st.speed,
      order: { kind: 'hold' }, goal: null, goalStructure: -1, path: [], pathIdx: 0, repathT: 0, thinkT: 0,
      cooldowns: d.weapons.map(() => 0.5), target: -1, stuckT: 0, lastX: spot.x, lastZ: spot.z,
      alive: true, bornAt: this.time, detonate: false, kills: 0,
    };
    r.turret = r.heading;
    this.robots.push(r);
    this.byId.set(r.id, r);
    this.stats.built[side]++;
    this.events.push({ type: 'built', id: r.id, side });
    return r;
  }

  private spawnSpot(base: Structure, d: Design) {
    const cand: { x: number; z: number }[] = [];
    for (let dy = -2; dy <= 2; dy++)
      for (let dx = -2; dx <= 2; dx++) {
        if (Math.max(Math.abs(dx), Math.abs(dy)) < 1) continue;
        const t = nearestPassable(this.map, base.tx + dx, base.ty + dy, d.chassis, 0);
        if (t) cand.push({ x: t.x + 0.5, z: t.y + 0.5 });
      }
    if (!cand.length) return null;
    // least crowded spot
    let best = cand[0];
    let bestScore = -Infinity;
    for (const c of cand) {
      let near = Infinity;
      for (const r of this.robots) if (r.alive) near = Math.min(near, Math.hypot(r.x - c.x, r.z - c.z));
      const score = near + this.rng.next() * 0.1;
      if (score > bestScore) {
        bestScore = score;
        best = c;
      }
    }
    return best;
  }

  setOrder(r: Robot, o: Order) {
    if (!r.alive) return;
    r.order = { ...o };
    r.goal = null;
    r.goalStructure = -1;
    r.path = [];
    r.thinkT = 0;
    r.repathT = 0;
  }

  kill(r: Robot) {
    if (!r.alive) return;
    r.alive = false;
    r.hp = 0;
    this.stats.lost[r.side]++;
    this.events.push({ type: 'death', id: r.id, x: r.x, z: r.z, side: r.side });
  }

  step() {
    if (this.winner !== -1) return;
    const dt = TICK;
    this.time += dt;
    this.dayT += dt;
    if (this.dayT >= DAY_SECONDS) {
      this.dayT -= DAY_SECONDS;
      this.day++;
      payIncome(this);
      this.events.push({ type: 'day', day: this.day });
    }
    for (const r of this.robots) {
      r.px = r.x;
      r.pz = r.z;
    }
    for (const r of this.robots) if (r.alive) updateRobot(this, r, dt);
    separate(this);
    updateProjectiles(this, dt);
    baseDefense(this, dt, this.baseCd);
    updateCapture(this, dt);
    // prune dead robots occasionally
    if (this.robots.length > 64) {
      this.robots = this.robots.filter((r) => r.alive);
      for (const [id, r] of this.byId) if (!r.alive) this.byId.delete(id);
    }
    const b0 = this.basesOf(0).length;
    const b1 = this.basesOf(1).length;
    if (b0 === 0) this.winner = 1;
    else if (b1 === 0) this.winner = 0;
  }

  dayProgress() {
    return this.dayT / DAY_SECONDS;
  }
}

/** Soft separation so robots don't stack; never pushes into impassable tiles. */
function separate(w: World) {
  const rs = w.robots.filter((r) => r.alive);
  const R = 0.62;
  for (let i = 0; i < rs.length; i++) {
    for (let j = i + 1; j < rs.length; j++) {
      const a = rs[i];
      const b = rs[j];
      let dx = b.x - a.x;
      let dz = b.z - a.z;
      const d2 = dx * dx + dz * dz;
      if (d2 >= R * R) continue;
      let d = Math.sqrt(d2);
      if (d < 1e-4) {
        dx = Math.cos(a.id);
        dz = Math.sin(a.id);
        d = 1;
      }
      const push = (R - Math.min(d, R)) * 0.25;
      const nx = (dx / d) * push;
      const nz = (dz / d) * push;
      tryMove(w, a, -nx, -nz);
      tryMove(w, b, nx, nz);
    }
  }
}

function tryMove(w: World, r: Robot, dx: number, dz: number) {
  const ch = r.design.chassis;
  const m = w.map;
  const nx = r.x + dx;
  const nz = r.z + dz;
  if (passableAt(m, nx, nz, ch)) {
    r.x = nx;
    r.z = nz;
  }
}
