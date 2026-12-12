import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import { wornPaint } from './pbr';

// Original retro-industrial robot parts: weathered enamel hulls, hydraulics,
// bolts, cables. Geometry is cached and shared between robots.

const geoCache = new Map<string, THREE.BufferGeometry>();
const G = <T extends THREE.BufferGeometry>(key: string, make: () => T): T => {
  let g = geoCache.get(key) as T | undefined;
  if (!g) {
    g = make();
    geoCache.set(key, g);
  }
  return g;
};

export const rbox = (w: number, h: number, d: number, r = 0.02) => G(`rb${w},${h},${d},${r}`, () => new RoundedBoxGeometry(w, h, d, 2, r));
export const cyl = (r0: number, r1: number, h: number, seg = 16, open = false) => G(`cy${r0},${r1},${h},${seg},${open}`, () => new THREE.CylinderGeometry(r1, r0, h, seg, 1, open));
export const sph = (r: number, ws = 20, hs = 14, phiLen = Math.PI) => G(`sp${r},${ws},${hs},${phiLen}`, () => new THREE.SphereGeometry(r, ws, hs, 0, Math.PI * 2, 0, phiLen));
export const tor = (r: number, t: number, arc = Math.PI * 2) => G(`to${r},${t},${arc}`, () => new THREE.TorusGeometry(r, t, 8, 28, arc));

export interface Mats {
  paint: THREE.Material;
  trim: THREE.Material;
  steel: THREE.Material;
  dark: THREE.Material;
  rubber: THREE.Material;
  brass: THREE.Material;
  glass: THREE.Material;
  hazard: THREE.Material;
}

const shared = {
  steel: new THREE.MeshStandardMaterial({ color: 0xb9b2a6, roughness: 0.28, metalness: 1 }),
  dark: new THREE.MeshStandardMaterial({ color: 0x2a2520, roughness: 0.65, metalness: 0.7 }),
  rubber: new THREE.MeshStandardMaterial({ color: 0x1b1916, roughness: 0.95, metalness: 0 }),
  brass: new THREE.MeshStandardMaterial({ color: 0xa8823e, roughness: 0.35, metalness: 1 }),
  glass: new THREE.MeshStandardMaterial({ color: 0x0b1210, roughness: 0.04, metalness: 0.2, envMapIntensity: 2 }),
};

export function materials(side: 0 | 1, id: number): Mats {
  // player: chipped industrial yellow; enemy: grimy olive gunmetal
  const paint = side === 0 ? '#c9a227' : '#5b6450';
  const trim = side === 0 ? '#4a4438' : '#3a3d33';
  return {
    paint: wornPaint('hull', paint, { rust: 0.45, panels: 3, stencil: `${side === 0 ? 'U' : 'R'}-${(id % 89) + 10}`, seed: id % 4 }),
    trim: wornPaint('trim', trim, { rust: 0.7, panels: 2, seed: 7 }),
    hazard: wornPaint('haz', '#3a332b', { rust: 0.3, stripes: true, seed: 3 }),
    ...shared,
  };
}

const mesh = (g: THREE.BufferGeometry, m: THREE.Material, x = 0, y = 0, z = 0) => {
  const o = new THREE.Mesh(g, m);
  o.position.set(x, y, z);
  return o;
};

function bolts(parent: THREE.Object3D, m: Mats, pts: [number, number, number][]) {
  for (const [x, y, z] of pts) parent.add(mesh(sph(0.012, 6, 4), m.steel, x, y, z));
}

/** Hydraulic leg: thigh, piston, knee, shin, splayed foot. Pivot at the hip. */
export function leg(m: Mats): THREE.Group {
  const g = new THREE.Group();
  g.add(mesh(sph(0.055, 12, 8), m.dark, 0, 0, 0));
  g.add(mesh(rbox(0.08, 0.2, 0.08, 0.02), m.trim, 0.02, -0.11, 0));
  const piston = mesh(cyl(0.016, 0.016, 0.2, 8), m.steel, -0.035, -0.17, 0);
  piston.rotation.z = 0.25;
  g.add(piston, mesh(cyl(0.024, 0.024, 0.09, 8), m.dark, -0.045, -0.11, 0));
  g.add(mesh(sph(0.04, 10, 8), m.steel, 0.03, -0.23, 0));
  g.add(mesh(rbox(0.065, 0.18, 0.065, 0.015), m.paint, 0.0, -0.32, 0));
  g.add(mesh(rbox(0.19, 0.035, 0.12, 0.012), m.dark, 0.03, -0.42, 0));
  g.add(mesh(rbox(0.05, 0.03, 0.14, 0.01), m.rubber, 0.11, -0.425, 0));
  return g;
}

/** Track unit with road wheels, sprocket and a rusty fender. Returns tread material for scrolling. */
export function trackUnit(m: Mats, tread: THREE.Material): THREE.Group {
  const g = new THREE.Group();
  g.add(mesh(rbox(0.62, 0.17, 0.13, 0.07), tread, 0, 0.09, 0));
  for (let i = 0; i < 4; i++) {
    const w = mesh(cyl(0.055, 0.055, 0.03, 14), m.dark, -0.21 + i * 0.14, 0.08, 0.07);
    w.rotation.x = Math.PI / 2;
    const hub = mesh(cyl(0.022, 0.022, 0.035, 8), m.steel, -0.21 + i * 0.14, 0.08, 0.075);
    hub.rotation.x = Math.PI / 2;
    g.add(w, hub);
  }
  g.add(mesh(rbox(0.66, 0.025, 0.16, 0.01), m.trim, 0, 0.19, 0));
  return g;
}

/** Vectored thruster pod for the hover chassis. */
export function thruster(m: Mats): THREE.Group {
  const g = new THREE.Group();
  g.add(mesh(cyl(0.07, 0.05, 0.1, 14, true), m.dark, 0, 0, 0));
  g.add(mesh(tor(0.065, 0.012), m.brass, 0, -0.05, 0).rotateX(Math.PI / 2));
  g.add(mesh(cyl(0.05, 0.05, 0.02, 14), m.steel, 0, 0.05, 0));
  return g;
}

/** Barrel-shaped riveted torso with side vents and cables. */
export function torso(m: Mats): THREE.Group {
  const g = new THREE.Group();
  const shell = mesh(G('torsoShell', () => new THREE.CapsuleGeometry(0.17, 0.12, 6, 18)), m.paint, 0, 0.12, 0);
  shell.scale.set(1.15, 0.9, 1);
  g.add(shell);
  g.add(mesh(tor(0.198, 0.022), m.trim, 0, 0.08, 0).rotateX(Math.PI / 2));
  g.add(mesh(tor(0.19, 0.016), m.steel, 0, 0.2, 0).rotateX(Math.PI / 2));
  const ring: [number, number, number][] = [];
  for (let i = 0; i < 12; i++) {
    const a = (i / 12) * Math.PI * 2;
    ring.push([Math.cos(a) * 0.218, 0.08, Math.sin(a) * 0.218]);
  }
  bolts(g, m, ring);
  for (const s of [-1, 1]) {
    const vent = mesh(rbox(0.12, 0.08, 0.03, 0.01), m.dark, -0.02, 0.13, s * 0.19);
    g.add(vent);
    for (let i = 0; i < 4; i++) g.add(mesh(rbox(0.1, 0.008, 0.012, 0.003), m.steel, -0.02, 0.1 + i * 0.02, s * 0.207));
    const cable = new THREE.CatmullRomCurve3([new THREE.Vector3(-0.12, 0.2, s * 0.1), new THREE.Vector3(-0.2, 0.12, s * 0.14), new THREE.Vector3(-0.16, 0.0, s * 0.12)]);
    g.add(mesh(G(`cable${s}`, () => new THREE.TubeGeometry(cable, 10, 0.012, 6)), m.rubber));
  }
  // back-mounted power pack
  g.add(mesh(rbox(0.1, 0.16, 0.18, 0.02), m.trim, -0.2, 0.13, 0));
  g.add(mesh(cyl(0.02, 0.02, 0.12, 8), m.dark, -0.24, 0.25, 0.05));
  return g;
}

/** Dome head with a glass lens eye and an antenna. Eye faces +x. */
export function head(m: Mats): { g: THREE.Group; eye: THREE.Mesh } {
  const g = new THREE.Group();
  g.add(mesh(cyl(0.08, 0.1, 0.05, 16), m.dark, 0, 0, 0));
  g.add(mesh(sph(0.13, 22, 14, Math.PI / 2), m.paint, 0, 0.03, 0));
  g.add(mesh(tor(0.13, 0.018), m.steel, 0, 0.03, 0).rotateX(Math.PI / 2));
  const housing = mesh(cyl(0.058, 0.064, 0.06, 18), m.steel, 0.115, 0.08, 0);
  housing.rotation.z = -Math.PI / 2;
  g.add(housing);
  const eye = new THREE.Mesh(sph(0.045, 16, 12), new THREE.MeshStandardMaterial({ color: 0x000000, emissive: 0xffffff, emissiveIntensity: 3 }));
  eye.position.set(0.13, 0.08, 0);
  const lens = mesh(sph(0.05, 16, 12, Math.PI / 2), m.glass, 0.15, 0.08, 0);
  lens.rotation.z = -Math.PI / 2;
  g.add(lens);
  g.add(mesh(cyl(0.006, 0.008, 0.18, 6), m.steel, -0.05, 0.2, 0.04));
  return { g, eye };
}

/** Weapon modules; barrel axis is +x. */
export function weapon(kind: 'cannon' | 'rocket' | 'laser', m: Mats): THREE.Group {
  const g = new THREE.Group();
  const barrel = (r: number, len: number, mat: THREE.Material, x: number, z = 0) => {
    const b = mesh(cyl(r, r, len, 12), mat, x, 0, z);
    b.rotation.z = -Math.PI / 2;
    return b;
  };
  if (kind === 'cannon') {
    g.add(mesh(rbox(0.16, 0.1, 0.13, 0.02), m.trim));
    for (const z of [-0.032, 0.032]) {
      g.add(barrel(0.018, 0.26, m.steel, 0.2, z));
      g.add(barrel(0.026, 0.05, m.dark, 0.33, z)); // muzzle brake
    }
    g.add(mesh(rbox(0.08, 0.07, 0.06, 0.01), m.hazard, -0.02, -0.02, 0.09)); // ammo box
  } else if (kind === 'rocket') {
    g.add(mesh(rbox(0.24, 0.15, 0.17, 0.025), m.hazard));
    for (let i = 0; i < 4; i++) {
      const y = i < 2 ? -0.035 : 0.035;
      const z = i % 2 ? -0.04 : 0.04;
      g.add(barrel(0.026, 0.02, m.rubber, 0.121, z).translateY(y));
      const tip = mesh(sph(0.018, 8, 6), new THREE.MeshStandardMaterial({ color: 0x6b2a10, emissive: 0xff7a2a, emissiveIntensity: 1.2 }), 0.12, y, z);
      g.add(tip);
    }
  } else {
    g.add(mesh(rbox(0.14, 0.09, 0.1, 0.02), m.dark));
    g.add(barrel(0.022, 0.34, m.steel, 0.2));
    for (let i = 0; i < 6; i++) g.add(barrel(0.04, 0.008, m.dark, 0.08 + i * 0.03)); // heat-sink fins
    for (let i = 0; i < 2; i++) g.add(mesh(tor(0.034, 0.008), m.brass, 0.27 + i * 0.04, 0, 0).rotateY(Math.PI / 2));
  }
  return g;
}

/** Shielded fusion canister with a glowing window. */
export function coreCanister(m: Mats): { g: THREE.Group; glow: THREE.Mesh } {
  const g = new THREE.Group();
  g.add(mesh(cyl(0.07, 0.07, 0.2, 16), m.hazard));
  g.add(mesh(cyl(0.075, 0.075, 0.025, 16), m.steel, 0, 0.1, 0), mesh(cyl(0.075, 0.075, 0.025, 16), m.steel, 0, -0.1, 0));
  const glow = new THREE.Mesh(cyl(0.05, 0.05, 0.12, 12), new THREE.MeshStandardMaterial({ color: 0x0a1a05, emissive: 0x7dff3a, emissiveIntensity: 3 }));
  glow.scale.set(1.45, 1, 1.45);
  g.add(glow);
  return { g, glow };
}

/** Corrugated black bellows hose (arm/leg sleeve) along -y from the origin. */
export function bellows(m: Mats, len: number, r = 0.035): THREE.Group {
  const g = new THREE.Group();
  const n = Math.max(3, Math.round(len / 0.03));
  for (let i = 0; i < n; i++) g.add(mesh(tor(r, r * 0.42), m.rubber, 0, -i * (len / n), 0).rotateX(Math.PI / 2));
  g.add(mesh(cyl(r * 0.8, r * 0.8, len, 10), m.rubber, 0, -len / 2, 0));
  return g;
}

/** Segmented ribbed chest: stacked armour bands narrowing to the waist. */
export function ribbedTorso(m: Mats): THREE.Group {
  const g = new THREE.Group();
  const bands = [0.17, 0.185, 0.195, 0.19, 0.175, 0.15];
  bands.forEach((r, i) => {
    g.add(mesh(cyl(r, r, 0.038, 22), i % 2 ? m.trim : m.paint, 0, i * 0.042, 0));
    g.add(mesh(tor(r + 0.002, 0.006), m.dark, 0, i * 0.042 + 0.02, 0).rotateX(Math.PI / 2));
  });
  g.add(mesh(sph(0.15, 22, 12, Math.PI / 2), m.paint, 0, 0.23, 0)); // collar dome
  g.add(mesh(rbox(0.09, 0.09, 0.2, 0.02), m.trim, -0.17, 0.12, 0)); // power pack
  for (const s of [-1, 1]) g.add(mesh(cyl(0.018, 0.018, 0.16, 8), m.dark, -0.22, 0.2, s * 0.06));
  bolts(g, m, [[0.17, 0.02, 0.05], [0.17, 0.02, -0.05], [0.19, 0.11, 0.07], [0.19, 0.11, -0.07]]);
  return g;
}

/** Big rounded shoulder pauldron. */
export function pauldron(m: Mats): THREE.Group {
  const g = new THREE.Group();
  const shell = mesh(sph(0.1, 18, 12, Math.PI / 2), m.paint);
  shell.scale.set(1.1, 0.9, 1);
  g.add(shell, mesh(tor(0.1, 0.012), m.steel, 0, 0.0, 0).rotateX(Math.PI / 2));
  bolts(g, m, [[0.06, 0.06, 0.04], [-0.06, 0.06, 0.04], [0, 0.08, -0.02]]);
  return g;
}

/** Striped hazard cap that crowns the head dome. */
export function hazardCap(m: Mats): THREE.Mesh {
  const c = mesh(G('cap', () => new THREE.ConeGeometry(0.09, 0.08, 20, 1, true)), m.hazard, 0, 0.17, 0);
  return c;
}
