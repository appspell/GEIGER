import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import type { Faction } from '../core/factions';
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

export function materials(f: Faction, id: number): Mats {
  const paint = f.paint;
  const trim = f.trim;
  return {
    paint: wornPaint('hull', paint, { rust: f.id === 'kettle' ? 0.8 : 0.45, panels: 3, stencil: `${f.name[0]}-${(id % 89) + 10}`, seed: id % 4 }),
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

const strut = (a: THREE.Vector3, b: THREE.Vector3, r: number, mat: THREE.Material) => {
  const len = a.distanceTo(b);
  const o = new THREE.Mesh(G(`strut${r},${len.toFixed(3)}`, () => new THREE.CylinderGeometry(r, r * 1.15, len, 8)), mat);
  o.position.copy(a).add(b).multiplyScalar(0.5);
  o.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), b.clone().sub(a).normalize());
  return o;
};

/**
 * Long stilt leg for the four-legged walker, pointing along +x from the hip:
 * a riveted girder arching up to a knee above the hull, then a shin plunging
 * to a broad foot pad. `hipY` is the hip height above the ground.
 */
export function stiltLeg(m: Mats, hipY: number): THREE.Group {
  const g = new THREE.Group();
  const hip = new THREE.Vector3(0, 0, 0);
  const knee = new THREE.Vector3(0.24, 0.26, 0);
  const ankle = new THREE.Vector3(0.38, -hipY + 0.07, 0);
  g.add(mesh(sph(0.05, 12, 8), m.dark));
  g.add(strut(hip, knee, 0.032, m.trim));
  g.add(strut(hip.clone().add(new THREE.Vector3(0.02, -0.05, 0)), knee.clone().add(new THREE.Vector3(0.02, -0.06, 0)), 0.012, m.steel)); // piston
  g.add(mesh(sph(0.045, 12, 8), m.steel, knee.x, knee.y, knee.z));
  g.add(mesh(cyl(0.05, 0.05, 0.07, 12), m.dark, knee.x, knee.y, knee.z).rotateX(Math.PI / 2));
  g.add(strut(knee, ankle, 0.026, m.paint));
  // rusty collars along the shin
  for (const t of [0.3, 0.6]) {
    const p = knee.clone().lerp(ankle, t);
    const c = mesh(cyl(0.034, 0.034, 0.03, 10), m.trim, p.x, p.y, p.z);
    c.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), ankle.clone().sub(knee).normalize());
    g.add(c);
  }
  g.add(mesh(sph(0.03, 10, 6), m.dark, ankle.x, ankle.y, ankle.z));
  g.add(mesh(cyl(0.07, 0.085, 0.04, 14), m.dark, ankle.x + 0.01, -hipY + 0.02, 0)); // foot pad
  return g;
}

/**
 * Heavy two-legged mech leg along -y from the hip. Returns the leg and its
 * knee pivot so the walk cycle can bend it.
 */
export function heavyLeg(m: Mats, hipY: number): { g: THREE.Group; knee: THREE.Group } {
  const g = new THREE.Group();
  const thighLen = hipY * 0.5;
  g.add(mesh(rbox(0.12, 0.1, 0.12, 0.025), m.dark)); // hip actuator
  const thigh = mesh(rbox(0.11, thighLen, 0.12, 0.03), m.paint, 0.02, -thighLen / 2, 0);
  g.add(thigh);
  g.add(strut(new THREE.Vector3(-0.05, -0.03, 0.05), new THREE.Vector3(-0.04, -thighLen + 0.02, 0.05), 0.013, m.steel)); // piston
  bolts(g, m, [[0.08, -thighLen * 0.3, 0.05], [0.08, -thighLen * 0.6, 0.05], [0.08, -thighLen * 0.3, -0.05], [0.08, -thighLen * 0.6, -0.05]]);
  const knee = new THREE.Group();
  knee.position.set(0.02, -thighLen, 0);
  const housing = mesh(cyl(0.065, 0.065, 0.15, 16), m.trim);
  housing.rotation.x = Math.PI / 2;
  knee.add(housing, mesh(tor(0.066, 0.01), m.steel, 0, 0, 0.075), mesh(tor(0.066, 0.01), m.steel, 0, 0, -0.075));
  const shinLen = hipY - thighLen - 0.05;
  knee.add(mesh(rbox(0.1, shinLen, 0.11, 0.025), m.trim, -0.015, -shinLen / 2, 0));
  knee.add(mesh(rbox(0.06, shinLen * 0.7, 0.115, 0.01), m.hazard, 0.04, -shinLen / 2, 0)); // shin guard
  // wide stomping foot with two toes and a heel spur
  const foot = new THREE.Group();
  foot.position.set(-0.015, -shinLen, 0);
  foot.add(mesh(rbox(0.12, 0.05, 0.16, 0.015), m.dark, 0.02, -0.02, 0));
  for (const z of [-0.045, 0.045]) foot.add(mesh(rbox(0.09, 0.035, 0.05, 0.012), m.steel, 0.1, -0.03, z));
  foot.add(mesh(rbox(0.05, 0.03, 0.06, 0.01), m.steel, -0.07, -0.03, 0));
  knee.add(foot);
  g.add(knee);
  return { g, knee };
}

/** Reverse-jointed ("bird") leg along -y from the hip, knee pivot returned for the gait. */
export function digiLeg(m: Mats, hipY: number): { g: THREE.Group; knee: THREE.Group } {
  const g = new THREE.Group();
  g.add(mesh(sph(0.055, 12, 8), m.dark));
  const knee = new THREE.Group();
  const kneePos = new THREE.Vector3(0.12, -hipY * 0.42, 0); // thigh juts forward
  g.add(strut(new THREE.Vector3(), kneePos, 0.035, m.paint));
  g.add(strut(new THREE.Vector3(-0.03, -0.02, 0.045), kneePos.clone().add(new THREE.Vector3(-0.02, 0.02, 0.045)), 0.011, m.steel));
  knee.position.copy(kneePos);
  knee.add(mesh(sph(0.045, 12, 8), m.trim));
  const ankle = new THREE.Vector3(-0.16, -hipY * 0.38, 0); // shin sweeps back
  knee.add(strut(new THREE.Vector3(), ankle, 0.028, m.trim));
  const foot = new THREE.Vector3(ankle.x + 0.06, -hipY + 0.04 - kneePos.y * 0 - (-hipY * 0.42) - 0.0, 0);
  foot.y = -(hipY - hipY * 0.42) + 0.03;
  knee.add(strut(ankle, foot, 0.022, m.dark));
  for (const a of [-0.5, 0, 0.5]) {
    const toe = mesh(rbox(0.11, 0.025, 0.03, 0.008), m.steel, foot.x + Math.cos(a) * 0.05, foot.y - 0.01, Math.sin(a) * 0.05);
    toe.rotation.y = -a;
    knee.add(toe);
  }
  g.add(knee);
  return { g, knee };
}

/** Faction heads; eye/visor faces +x. Returns the group (with the glowing parts inside). */
export function factionHead(kind: Faction['head'], m: Mats, eyeColor: number): THREE.Group {
  if (kind === 'dome') {
    const h = head(m);
    (h.eye.material as THREE.MeshStandardMaterial).emissive.set(eyeColor);
    h.g.add(hazardCap(m));
    return h.g;
  }
  const g = new THREE.Group();
  const glow = new THREE.MeshStandardMaterial({ color: 0x000000, emissive: eyeColor, emissiveIntensity: 3 });
  if (kind === 'visor') {
    g.add(mesh(rbox(0.22, 0.13, 0.2, 0.04), m.paint, 0, 0.07, 0));
    g.add(mesh(rbox(0.02, 0.025, 0.16, 0.01), glow, 0.11, 0.08, 0)); // slit visor
    g.add(mesh(rbox(0.24, 0.025, 0.22, 0.01), m.trim, 0, 0.13, 0));
    g.add(mesh(cyl(0.006, 0.006, 0.2, 6), m.steel, -0.06, 0.24, -0.06));
  } else {
    g.add(mesh(cyl(0.09, 0.1, 0.06, 16), m.dark));
    g.add(mesh(sph(0.11, 18, 12, Math.PI / 2), m.paint, 0, 0.03, 0));
    for (const z of [-0.04, 0.04]) {
      const e = mesh(sph(0.028, 10, 8), glow, 0.1, 0.07, z);
      g.add(e, mesh(tor(0.03, 0.008), m.steel, 0.1, 0.07, z).rotateY(Math.PI / 2));
    }
    // periscope stack
    g.add(mesh(cyl(0.022, 0.022, 0.22, 10), m.trim, -0.03, 0.22, 0));
    g.add(mesh(rbox(0.08, 0.04, 0.045, 0.01), m.trim, 0.0, 0.34, 0));
    g.add(mesh(rbox(0.01, 0.025, 0.03, 0.004), glow, 0.04, 0.34, 0));
  }
  return g;
}
