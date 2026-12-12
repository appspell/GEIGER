import * as THREE from 'three';
import { mergeByMaterial } from './merge';
import { wornPaint } from './pbr';

// Larger wasteland set pieces. All original low-poly models with weathered
// PBR materials; each is merged into a handful of draw calls.

const M = {
  steel: () => wornPaint('girder', '#5a4a3c', { rust: 0.9, seed: 21, metalness: 0.7 }),
  tin: () => wornPaint('tin', '#7d6d5a', { rust: 0.8, corrugated: true, seed: 22 }),
  concrete: () => wornPaint('concrete', '#8e8574', { rust: 0.1, panels: 2, seed: 23, metalness: 0 }),
  rubber: new THREE.MeshStandardMaterial({ color: 0x1c1a18, roughness: 0.95 }),
  wire: new THREE.MeshStandardMaterial({ color: 0x3a3530, roughness: 0.6, metalness: 0.8 }),
  fence: new THREE.MeshStandardMaterial({ color: 0x6d6a62, roughness: 0.5, metalness: 0.9, transparent: true, opacity: 0.45, side: THREE.DoubleSide, depthWrite: false }),
  canvas: new THREE.MeshStandardMaterial({ color: 0xd8d2c0, roughness: 0.7 }),
};

const box = (w: number, h: number, d: number, m: THREE.Material, x = 0, y = 0, z = 0) => {
  const o = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), m);
  o.position.set(x, y, z);
  return o;
};
const beam = (a: THREE.Vector3, b: THREE.Vector3, r: number, m: THREE.Material) => {
  const len = a.distanceTo(b);
  const o = new THREE.Mesh(new THREE.CylinderGeometry(r, r, len, 5), m);
  o.position.copy(a).add(b).multiplyScalar(0.5);
  o.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), b.clone().sub(a).normalize());
  return o;
};

/** Lattice transmission tower (tapering four-leg truss). */
export function pylon(h = 3.2): THREE.Group {
  const g = new THREE.Group();
  const s = M.steel();
  const at = (y: number) => 0.35 * (1 - y / h) + 0.06;
  const corners = [[1, 1], [1, -1], [-1, -1], [-1, 1]];
  for (const [cx, cz] of corners) g.add(beam(new THREE.Vector3(cx * at(0), 0, cz * at(0)), new THREE.Vector3(cx * at(h), h, cz * at(h)), 0.02, s));
  for (let y = 0; y < h - 0.3; y += 0.4) {
    for (let i = 0; i < 4; i++) {
      const [ax, az] = corners[i];
      const [bx, bz] = corners[(i + 1) % 4];
      g.add(beam(new THREE.Vector3(ax * at(y), y, az * at(y)), new THREE.Vector3(bx * at(y + 0.4), y + 0.4, bz * at(y + 0.4)), 0.01, s));
    }
  }
  g.add(box(1.2, 0.05, 0.06, s, 0, h * 0.85, 0), box(0.8, 0.05, 0.06, s, 0, h * 0.7, 0));
  return mergeByMaterial(g);
}

/** Sagging cable between two world points. */
export function cable(a: THREE.Vector3, b: THREE.Vector3): THREE.Mesh {
  const mid = a.clone().add(b).multiplyScalar(0.5);
  mid.y -= a.distanceTo(b) * 0.12;
  const curve = new THREE.QuadraticBezierCurve3(a, mid, b);
  return new THREE.Mesh(new THREE.TubeGeometry(curve, 16, 0.008, 4), M.wire);
}

/** Chain-link fence run along +x with leaning posts; some panels torn off. */
export function fence(len: number, rnd: () => number): THREE.Group {
  const g = new THREE.Group();
  const s = M.steel();
  for (let x = 0; x <= len; x += 1) {
    const post = box(0.04, 0.55, 0.04, s, x, 0.27, 0);
    post.rotation.z = (rnd() - 0.5) * 0.25;
    g.add(post);
    if (x < len && rnd() > 0.2) g.add(box(1, 0.45, 0.005, M.fence, x + 0.5, 0.3, 0));
  }
  g.add(box(len, 0.02, 0.02, s, len / 2, 0.53, 0));
  return mergeByMaterial(g, false);
}

/** Broken highway overpass: concrete arches with a cracked deck. */
export function overpass(spans: number): THREE.Group {
  const g = new THREE.Group();
  const c = M.concrete();
  for (let i = 0; i <= spans; i++) {
    if (i === spans && spans > 1) break; // collapsed final pier
    g.add(box(0.35, 1.6, 0.6, c, i * 1.4, 0.8, 0));
    if (i < spans) {
      const arch = new THREE.Mesh(new THREE.TorusGeometry(0.55, 0.12, 6, 12, Math.PI), c);
      arch.position.set(i * 1.4 + 0.7, 1.15, 0);
      g.add(arch);
    }
  }
  const deck = box(spans * 1.4 - 0.4, 0.18, 0.9, c, (spans * 1.4) / 2 - 0.4, 1.75, 0);
  deck.rotation.z = -0.04;
  g.add(deck);
  for (let i = 0; i < spans * 3; i++) g.add(box(0.03, 0.12, 0.03, M.steel(), i * 0.45, 1.9, 0.42)); // railing stubs
  return mergeByMaterial(g);
}

/** Corrugated tin shack with a slanted roof. */
export function shack(): THREE.Group {
  const g = new THREE.Group();
  const t = M.tin();
  g.add(box(0.9, 0.55, 0.7, t, 0, 0.27, 0));
  const roof = box(1.05, 0.04, 0.85, t, 0, 0.6, 0);
  roof.rotation.x = 0.15;
  g.add(roof, box(0.22, 0.38, 0.02, M.rubber, 0.15, 0.19, 0.36));
  return mergeByMaterial(g);
}

/** Pile of old tyres. */
export function tyres(rnd: () => number): THREE.Group {
  const g = new THREE.Group();
  for (let i = 0; i < 7; i++) {
    const t = new THREE.Mesh(new THREE.TorusGeometry(0.1, 0.045, 6, 14), M.rubber);
    t.position.set((rnd() - 0.5) * 0.4, 0.05 + (i > 3 ? 0.09 : 0), (rnd() - 0.5) * 0.4);
    t.rotation.set(Math.PI / 2 + (rnd() - 0.5) * 0.6, rnd(), 0);
    g.add(t);
  }
  return mergeByMaterial(g);
}

/** Lattice mast with a tilted radar dish. */
export function radarMast(): THREE.Group {
  const g = new THREE.Group();
  g.add(pylon(2.4));
  const dish = new THREE.Mesh(new THREE.SphereGeometry(0.6, 20, 8, 0, Math.PI * 2, 0, Math.PI / 3.5), wornPaint('dish', '#b8b0a0', { rust: 0.5, seed: 24 }));
  dish.material.side = THREE.DoubleSide;
  dish.position.set(0, 2.6, 0.2);
  dish.rotation.x = -1.0;
  g.add(dish);
  return g;
}

/** Floating surveillance balloon with tail fins and a dangling sensor rig. */
export function balloon(): THREE.Group {
  const g = new THREE.Group();
  const env = new THREE.Mesh(new THREE.SphereGeometry(0.35, 18, 12), M.canvas);
  env.scale.set(1, 1.5, 1);
  g.add(env);
  for (let i = 0; i < 3; i++) {
    const fin = box(0.02, 0.28, 0.3, M.canvas, 0, -0.45, 0);
    fin.position.set(Math.cos((i / 3) * Math.PI * 2) * 0.16, -0.42, Math.sin((i / 3) * Math.PI * 2) * 0.16);
    fin.rotation.y = -(i / 3) * Math.PI * 2;
    g.add(fin);
  }
  g.add(beam(new THREE.Vector3(0, -0.5, 0), new THREE.Vector3(0, -1.1, 0), 0.006, M.wire));
  g.add(box(0.1, 0.1, 0.1, M.steel(), 0, -1.15, 0));
  const lamp = new THREE.Mesh(new THREE.SphereGeometry(0.03, 8, 6), new THREE.MeshStandardMaterial({ color: 0, emissive: 0xff3020, emissiveIntensity: 4 }));
  lamp.position.set(0, -1.22, 0);
  g.add(lamp);
  g.traverse((o) => ((o as THREE.Mesh).castShadow = true));
  return g;
}
