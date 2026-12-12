// Shared simulation types. The simulation is independent of rendering so it can
// run headless in tests (tests/simtest.ts).

export type Side = 0 | 1 | -1; // 0 = player, 1 = enemy, -1 = neutral

export const enum Tile {
  Flat = 0,
  Rough = 1,
  Chasm = 2,
  Wall = 3,
}

export type FactoryKind = 'chassis' | 'cannon' | 'rocket' | 'laser' | 'core' | 'circuit';
export type ResKind = 'general' | FactoryKind;
export const FACTORY_KINDS: FactoryKind[] = ['chassis', 'cannon', 'rocket', 'laser', 'core', 'circuit'];
export const RES_KINDS: ResKind[] = ['general', ...FACTORY_KINDS];

export type Resources = Record<ResKind, number>;

export type ChassisKind = 'walker' | 'tracks' | 'hover';
export type WeaponKind = 'cannon' | 'rocket' | 'laser';

export interface Design {
  chassis: ChassisKind;
  weapons: WeaponKind[];
  core: boolean;
  circuit: boolean;
}

export type OrderKind = 'hold' | 'move' | 'capture' | 'hunt' | 'assault' | 'guard';

export interface Order {
  kind: OrderKind;
  x?: number; // move destination (world units)
  z?: number;
  targetId?: number; // explicit structure (capture) or robot (hunt)
}

export interface Structure {
  id: number;
  kind: 'base' | 'factory';
  ftype?: FactoryKind;
  tx: number; // centre tile
  ty: number;
  owner: Side;
  capSide: Side; // side currently making capture progress
  progress: number; // 0..1
  home: Side; // which side started here (-1 for neutral)
}

export interface Vec2 {
  x: number;
  z: number;
}

export interface Robot {
  id: number;
  side: 0 | 1;
  design: Design;
  x: number;
  z: number;
  px: number; // previous tick position (for render interpolation)
  pz: number;
  heading: number;
  turret: number;
  hp: number;
  maxHp: number;
  speed: number;
  order: Order;
  goal: Vec2 | null; // current navigation goal
  goalStructure: number; // structure id robot is heading to, -1 none
  path: Vec2[];
  pathIdx: number;
  repathT: number;
  thinkT: number;
  cooldowns: number[];
  target: number; // robot id being shot at, -1 none
  stuckT: number;
  lastX: number;
  lastZ: number;
  alive: boolean;
  bornAt: number;
  detonate: boolean;
  kills: number;
}

export interface Projectile {
  id: number;
  side: 0 | 1;
  weapon: WeaponKind;
  x: number;
  z: number;
  sx: number;
  sz: number;
  tx: number;
  tz: number;
  t: number;
  dur: number;
  target: number;
  hit: boolean;
  dmg: number;
}

export type SimEvent =
  | { type: 'shot'; weapon: WeaponKind; from: number; x: number; z: number; tx: number; tz: number; hit: boolean; side: 0 | 1 }
  | { type: 'impact'; weapon: WeaponKind; x: number; z: number; hit: boolean }
  | { type: 'death'; id: number; x: number; z: number; side: 0 | 1 }
  | { type: 'blast'; x: number; z: number; r: number }
  | { type: 'capture'; id: number; owner: Side; prev: Side }
  | { type: 'built'; id: number; side: 0 | 1 }
  | { type: 'day'; day: number };

export interface MapData {
  seed: number;
  w: number;
  h: number;
  tiles: Uint8Array; // Tile per cell
  blocked: Uint8Array; // 1 where a structure core sits
  height: Float32Array; // per-tile visual elevation hint
  structures: Structure[];
}
