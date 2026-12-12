import type { ChassisKind, Design, FactoryKind, Resources, WeaponKind } from './types';

export const TICK = 1 / 30;
export const DAY_SECONDS = 8;
export const ROBOT_CAP = 16;
export const START_GENERAL = 25;

export const INCOME = {
  baseGeneral: 3,
  factoryGeneral: 1,
  factorySpecific: 2,
};

export const CAPTURE = {
  factoryRadius: 1.9,
  baseRadius: 2.4,
  factoryRate: 1 / 4, // progress per second per robot
  baseRate: 1 / 18,
  decay: 1 / 3,
};

export interface ChassisSpec {
  label: string;
  cost: number;
  hp: number;
  speed: number; // tiles per second on flat
  rough: number; // speed multiplier on rough tiles
  crossesChasm: boolean;
}

export const CHASSIS: Record<ChassisKind, ChassisSpec> = {
  walker: { label: 'Strider', cost: 4, hp: 10, speed: 1.15, rough: 0.85, crossesChasm: false },
  tracks: { label: 'Crawler', cost: 7, hp: 17, speed: 1.5, rough: 0.45, crossesChasm: false },
  hover: { label: 'Skimmer', cost: 11, hp: 8, speed: 2.3, rough: 1, crossesChasm: true },
};

export interface WeaponSpec {
  label: string;
  cost: number;
  range: number;
  dmg: number;
  cooldown: number;
  projSpeed: number; // 0 = instant beam
  splash: number;
}

export const WEAPONS: Record<WeaponKind, WeaponSpec> = {
  cannon: { label: 'Autocannon', cost: 5, range: 4, dmg: 2, cooldown: 1.0, projSpeed: 11, splash: 0 },
  rocket: { label: 'Rockets', cost: 9, range: 6.5, dmg: 4, cooldown: 2.4, projSpeed: 7, splash: 0.9 },
  laser: { label: 'Lance', cost: 13, range: 5, dmg: 3.4, cooldown: 1.1, projSpeed: 0, splash: 0 },
};

export const BASE_GUN = { range: 5.5, dmg: 2.5, cooldown: 1.3 };
export const CORE = { label: 'Fusion charge', cost: 22, radius: 3.6 };
export const CIRCUIT = { label: 'Targeting computer', cost: 10, accBonus: 0.25, rangeBonus: 0.5 };
export const BASE_ACCURACY = 0.68;

export const PART_COLORS: Record<FactoryKind, string> = {
  chassis: '#9be15d',
  cannon: '#ffd166',
  rocket: '#ff8c42',
  laser: '#ff4fd8',
  core: '#7cf7ff',
  circuit: '#a28bff',
};

export const PART_LABELS: Record<FactoryKind, string> = {
  chassis: 'Chassis',
  cannon: 'Cannon',
  rocket: 'Rockets',
  laser: 'Lance',
  core: 'Fusion',
  circuit: 'Circuits',
};

/** Itemised cost of a design: list of [resource kind, amount]. */
export function designParts(d: Design): [FactoryKind, number][] {
  const parts: [FactoryKind, number][] = [['chassis', CHASSIS[d.chassis].cost]];
  for (const w of d.weapons) parts.push([w, WEAPONS[w].cost]);
  if (d.core) parts.push(['core', CORE.cost]);
  if (d.circuit) parts.push(['circuit', CIRCUIT.cost]);
  return parts;
}

export function designTotal(d: Design): number {
  return designParts(d).reduce((s, [, c]) => s + c, 0);
}

export function isValidDesign(d: Design): boolean {
  return d.weapons.length > 0 || d.core;
}

/** Specific stock is spent first, the remainder comes out of general. */
export function canAfford(res: Resources, d: Design): boolean {
  let general = res.general;
  const spec: Partial<Record<FactoryKind, number>> = {};
  for (const [k, c] of designParts(d)) {
    const avail = (spec[k] ?? res[k]);
    const use = Math.min(avail, c);
    spec[k] = avail - use;
    general -= c - use;
  }
  return general >= 0;
}

export function pay(res: Resources, d: Design): void {
  for (const [k, c] of designParts(d)) {
    const use = Math.min(res[k], c);
    res[k] -= use;
    res.general -= c - use;
  }
}

export function robotStats(d: Design) {
  const ch = CHASSIS[d.chassis];
  const modules = d.weapons.length + (d.core ? 1 : 0) + (d.circuit ? 1 : 0);
  const maxHp = ch.hp + d.weapons.length * 2 + (d.circuit ? 1 : 0);
  const speed = ch.speed * Math.max(0.7, 1 - modules * 0.05);
  const range = d.weapons.length ? Math.max(...d.weapons.map((w) => WEAPONS[w].range)) + (d.circuit ? CIRCUIT.rangeBonus : 0) : 0;
  const dps = d.weapons.reduce((s, w) => s + WEAPONS[w].dmg / WEAPONS[w].cooldown, 0) * (BASE_ACCURACY + (d.circuit ? CIRCUIT.accBonus : 0));
  return { maxHp, speed, range, dps };
}

export function designName(d: Design): string {
  const w = d.weapons.map((x) => x[0].toUpperCase()).join('');
  return `${CHASSIS[d.chassis].label}${w ? '-' + w : ''}${d.core ? '☢' : ''}${d.circuit ? '+' : ''}`;
}
