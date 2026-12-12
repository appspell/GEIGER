import * as THREE from 'three';
import { Rng } from '../core/rng';
import { Tile, type MapData } from '../core/types';
import type { Heightfield } from './heightfield';
import { concrete, corrugated } from './textures';
import { balloon, cable, cow, distantHills, dryingRack, fence, logCabin, overpass, pylon, radarMast, tyres } from './wastelandProps';

// Purely cosmetic set dressing: landmarks on mesa tops, junk and bones on the
// flats, plus a few animated animals. Nothing here affects the simulation.

const M = {
  rust: () => new THREE.MeshStandardMaterial({ map: corrugated(), roughness: 0.85, metalness: 0.4 }),
  paint: new THREE.MeshStandardMaterial({ color: 0x8c8a6a, roughness: 0.7, metalness: 0.4 }),
  bone: new THREE.MeshStandardMaterial({ color: 0xe2d6bc, roughness: 0.8 }),
  stone: () => new THREE.MeshStandardMaterial({ map: concrete(), roughness: 1 }),
  dark: new THREE.MeshStandardMaterial({ color: 0x2b231c, roughness: 0.9 }),
  wood: new THREE.MeshStandardMaterial({ color: 0x5a4030, roughness: 1 }),
  lizard: new THREE.MeshStandardMaterial({ color: 0x9a7a48, roughness: 0.8 }),
  bird: new THREE.MeshStandardMaterial({ color: 0x2a2220, roughness: 0.9, side: THREE.DoubleSide }),
};
const mesh = (g: THREE.BufferGeometry, m: THREE.Material, x = 0, y = 0, z = 0) => {
  const o = new THREE.Mesh(g, m);
  o.position.set(x, y, z);
  o.castShadow = true;
  o.receiveShadow = true;
  return o;
};

function plane(): THREE.Group {
  const g = new THREE.Group();
  const rust = M.rust();
  const body = mesh(new THREE.CapsuleGeometry(0.28, 2.0, 6, 12).rotateZ(Math.PI / 2), rust, 0, 0.2, 0);
  const wing = mesh(new THREE.BoxGeometry(0.5, 0.05, 1.5), M.paint, 0.2, 0.15, 0.85);
  wing.rotation.x = 0.25; // one wing snapped, bent into the sand
  const stub = mesh(new THREE.BoxGeometry(0.5, 0.05, 0.6), M.paint, 0.2, 0.25, -0.5);
  const tail = mesh(new THREE.BoxGeometry(0.35, 0.5, 0.05), M.paint, -1.15, 0.55, 0);
  const stab = mesh(new THREE.BoxGeometry(0.3, 0.04, 0.8), M.paint, -1.15, 0.35, 0);
  const nose = mesh(new THREE.CylinderGeometry(0.12, 0.2, 0.15, 10).rotateZ(Math.PI / 2), M.dark, 1.25, 0.2, 0);
  const prop = new THREE.Group();
  prop.position.set(1.35, 0.2, 0);
  for (let i = 0; i < 3; i++) {
    const b = mesh(new THREE.BoxGeometry(0.03, 0.45, 0.07), M.dark, 0, 0.22, 0);
    const p = new THREE.Group();
    p.rotation.x = (i / 3) * Math.PI * 2 + 0.3;
    p.add(b);
    prop.add(p);
  }
  g.add(body, wing, stub, tail, stab, nose, prop);
  g.rotation.z = -0.12; // nose dug in
  return g;
}

function statue(): THREE.Group {
  const g = new THREE.Group();
  const st = M.stone();
  g.add(mesh(new THREE.BoxGeometry(0.8, 0.5, 0.8), st, 0, 0.25, 0));
  g.add(mesh(new THREE.BoxGeometry(0.6, 0.12, 0.6), st, 0, 0.56, 0));
  // weathered figure with an outstretched arm, head long gone
  g.add(mesh(new THREE.BoxGeometry(0.14, 0.55, 0.14), st, 0.08, 0.9, 0), mesh(new THREE.BoxGeometry(0.14, 0.55, 0.14), st, -0.1, 0.9, 0.04));
  g.add(mesh(new THREE.BoxGeometry(0.4, 0.5, 0.24), st, 0, 1.4, 0));
  const arm = mesh(new THREE.BoxGeometry(0.5, 0.1, 0.1), st, 0.35, 1.58, 0);
  arm.rotation.z = 0.5;
  g.add(arm, mesh(new THREE.BoxGeometry(0.08, 0.06, 0.08), st, 0, 1.7, 0));
  // the head, lying at its feet
  g.add(mesh(new THREE.SphereGeometry(0.12, 10, 8), st, 0.55, 0.12, 0.45));
  return g;
}

function rocketMonument(): THREE.Group {
  const g = new THREE.Group();
  g.add(mesh(new THREE.CylinderGeometry(0.45, 0.55, 0.4, 8), M.stone(), 0, 0.2, 0));
  const r = new THREE.Group();
  r.position.y = 0.4;
  r.rotation.z = 0.18;
  const steel = new THREE.MeshStandardMaterial({ color: 0xbcb4a4, roughness: 0.35, metalness: 0.9 });
  r.add(mesh(new THREE.CylinderGeometry(0.16, 0.2, 1.3, 14), steel, 0, 0.85, 0));
  r.add(mesh(new THREE.ConeGeometry(0.16, 0.45, 14), steel, 0, 1.72, 0));
  for (let i = 0; i < 3; i++) {
    const fin = mesh(new THREE.BoxGeometry(0.03, 0.4, 0.3), M.rust(), 0, 0.35, 0);
    fin.position.set(Math.cos((i / 3) * Math.PI * 2) * 0.2, 0.35, Math.sin((i / 3) * Math.PI * 2) * 0.2);
    fin.rotation.y = -(i / 3) * Math.PI * 2;
    r.add(fin);
  }
  g.add(r);
  return g;
}

function waterTower(): THREE.Group {
  const g = new THREE.Group();
  const rust = M.rust();
  for (const [x, z] of [[-0.35, -0.35], [0.35, -0.35], [-0.35, 0.35], [0.35, 0.35]]) g.add(mesh(new THREE.CylinderGeometry(0.04, 0.05, 1.4, 6), M.dark, x, 0.7, z));
  g.add(mesh(new THREE.CylinderGeometry(0.55, 0.55, 0.7, 16), rust, 0, 1.7, 0));
  g.add(mesh(new THREE.ConeGeometry(0.6, 0.3, 16), rust, 0, 2.2, 0));
  return g;
}

function ribcage(): THREE.Group {
  const g = new THREE.Group();
  for (let i = 0; i < 9; i++) g.add(mesh(new THREE.SphereGeometry(0.09 - i * 0.004, 8, 6), M.bone, -0.8 + i * 0.22, 0.1 + Math.sin(i * 0.4) * 0.05, 0));
  for (let i = 0; i < 6; i++) {
    for (const s of [-1, 1]) {
      const rib = mesh(new THREE.TorusGeometry(0.4 - i * 0.03, 0.025, 5, 12, Math.PI * 0.8), M.bone, -0.5 + i * 0.2, 0.1, 0);
      rib.rotation.set(Math.PI / 2, 0, s > 0 ? Math.PI * 0.1 : Math.PI * 1.1);
      rib.rotation.y = s * 0.15;
      g.add(rib);
    }
  }
  const skull = mesh(new THREE.SphereGeometry(0.22, 10, 8), M.bone, 1.2, 0.15, 0.1);
  skull.scale.set(1.5, 0.8, 1);
  g.add(skull, mesh(new THREE.ConeGeometry(0.05, 0.45, 6).rotateZ(-1.2), M.bone, 1.45, 0.35, 0.18));
  return g;
}

function carWreck(): THREE.Group {
  const g = new THREE.Group();
  const shell = mesh(new THREE.CapsuleGeometry(0.2, 0.6, 4, 10).rotateZ(Math.PI / 2), M.rust(), 0, 0.17, 0);
  shell.scale.z = 1.25;
  const cab = mesh(new THREE.SphereGeometry(0.2, 10, 6, 0, Math.PI * 2, 0, Math.PI / 2), M.paint, -0.05, 0.28, 0);
  cab.scale.set(1.3, 0.8, 1);
  g.add(shell, cab, mesh(new THREE.BoxGeometry(0.06, 0.06, 0.5), M.dark, 0.5, 0.1, 0));
  g.rotation.z = 0.06;
  return g;
}

function deadTree(rng: Rng): THREE.Group {
  const g = new THREE.Group();
  g.add(mesh(new THREE.CylinderGeometry(0.03, 0.06, 0.8, 5), M.wood, 0, 0.4, 0));
  for (let i = 0; i < 3; i++) {
    const b = mesh(new THREE.CylinderGeometry(0.012, 0.025, 0.4, 4), M.wood, 0, 0, 0);
    const p = new THREE.Group();
    p.position.y = 0.45 + i * 0.12;
    p.rotation.set(rng.range(0.6, 1.1), rng.next() * 6, 0);
    b.position.y = 0.2;
    p.add(b);
    g.add(p);
  }
  return g;
}

function skull(): THREE.Group {
  const g = new THREE.Group();
  const s = mesh(new THREE.SphereGeometry(0.08, 8, 6), M.bone, 0, 0.05, 0);
  s.scale.set(1.4, 0.8, 1);
  g.add(s, mesh(new THREE.ConeGeometry(0.02, 0.18, 5).rotateZ(-1.1), M.bone, 0.06, 0.12, 0.06), mesh(new THREE.ConeGeometry(0.02, 0.18, 5).rotateZ(-1.1), M.bone, 0.06, 0.12, -0.06));
  return g;
}

interface Lizard { o: THREE.Group; tx: number; tz: number; wait: number; home: THREE.Vector2 }
interface Bird { o: THREE.Group; c: THREE.Vector3; r: number; sp: number; ph: number; wings: THREE.Object3D[] }

export class Decor {
  readonly root = new THREE.Group();
  private lizards: Lizard[] = [];
  private birds: Bird[] = [];
  private balloons: { o: THREE.Group; base: THREE.Vector3; ph: number }[] = [];
  /** World positions of cabin chimneys (the view puffs smoke from them). */
  readonly chimneys: THREE.Vector3[] = [];
  private cows: { o: THREE.Group; head: THREE.Object3D; tx: number; tz: number; wait: number; home: THREE.Vector2 }[] = [];

  constructor(private m: MapData, private hf: Heightfield) {
    const rng = new Rng(m.seed + 555);
    const used: THREE.Vector2[] = [];
    const farFromStructures = (x: number, y: number, d: number) => m.structures.every((s) => Math.hypot(s.tx - x, s.ty - y) > d);
    const spaced = (x: number, y: number, d: number) => used.every((u) => Math.hypot(u.x - x, u.y - y) > d);
    const allTile = (x: number, y: number, r: number, t: Tile) => {
      for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (m.tiles[(y + dy) * m.w + x + dx] !== t) return false;
      return true;
    };
    const put = (o: THREE.Object3D, x: number, z: number, rot: number, y?: number) => {
      o.position.set(x, y ?? this.hf.at(x, z), z);
      o.rotation.y = rot;
      this.root.add(o);
      used.push(new THREE.Vector2(x, z));
    };

    // landmarks on mesa tops (unreachable ground, so they never get in the way)
    const big = [plane, statue, rocketMonument, waterTower, ribcage];
    let placed = 0;
    for (let i = 0; i < 900 && placed < 7; i++) {
      const x = rng.int(3, m.w - 4);
      const y = rng.int(3, m.h - 4);
      if (!allTile(x, y, 1, Tile.Wall) || !spaced(x, y, 9)) continue;
      const cx = x + 0.5;
      const cz = y + 0.5;
      const minH = Math.min(this.hf.at(cx - 0.8, cz), this.hf.at(cx + 0.8, cz), this.hf.at(cx, cz - 0.8), this.hf.at(cx, cz + 0.8));
      put(big[placed % big.length](), cx, cz, rng.next() * Math.PI * 2, minH - 0.05);
      placed++;
    }
    // small junk and bones on open ground, away from bases and factories
    for (let i = 0; i < 1500 && used.length < placed + 22; i++) {
      const x = rng.int(2, m.w - 3);
      const y = rng.int(2, m.h - 3);
      const t = m.tiles[y * m.w + x];
      if ((t !== Tile.Flat && t !== Tile.Rough) || !farFromStructures(x, y, 4) || !spaced(x, y, 4)) continue;
      const roll = rng.next();
      const o = roll < 0.25 ? carWreck() : roll < 0.55 ? deadTree(rng) : roll < 0.75 ? ribcage() : skull();
      if (roll >= 0.55 && roll < 0.75) o.scale.setScalar(0.45);
      put(o, x + rng.range(0.3, 0.7), y + rng.range(0.3, 0.7), rng.next() * Math.PI * 2);
    }
    // wasteland junk on open ground (small, away from structures)
    const cabin = () => {
      const c = logCabin();
      c.g.userData.chimney = c.chimney;
      return c.g;
    };
    const junk = [() => tyres(() => rng.next()), cabin, () => dryingRack(), () => dryingRack(), () => fence(rng.int(2, 3), () => rng.next())];
    for (let i = 0, n = 0; i < 800 && n < 10; i++) {
      const x = rng.int(2, m.w - 5);
      const y = rng.int(2, m.h - 3);
      const t = m.tiles[y * m.w + x];
      if (t !== Tile.Rough || !farFromStructures(x, y, 5) || !spaced(x, y, 5)) continue;
      const o = rng.pick(junk)();
      put(o, x + 0.5, y + 0.5, rng.next() * Math.PI * 2);
      if (o.userData.chimney) this.chimneys.push(o.localToWorld((o.userData.chimney as THREE.Vector3).clone()));
      n++;
    }
    this.outskirts(rng);
    this.root.add(distantHills(m.w / 2, m.h / 2, Math.max(m.w, m.h) * 1.3, () => rng.next()));
    // surveillance balloons drifting high above the field
    for (let i = 0; i < 3; i++) {
      const o = balloon();
      const base = new THREE.Vector3(rng.range(6, m.w - 6), rng.range(5.5, 7.5), rng.range(6, m.h - 6));
      o.position.copy(base);
      this.root.add(o);
      this.balloons.push({ o, base, ph: rng.next() * 6 });
    }
    // wildlife
    for (let i = 0; i < 400 && this.cows.length < 6; i++) {
      const x = rng.int(2, m.w - 3);
      const y = rng.int(2, m.h - 3);
      if (m.tiles[y * m.w + x] !== Tile.Flat || !farFromStructures(x, y, 6)) continue;
      const c = cow(rng.chance(0.5));
      c.g.position.set(x + 0.5, 0, y + 0.5);
      c.g.rotation.y = rng.next() * 6;
      this.root.add(c.g);
      this.cows.push({ o: c.g, head: c.head, tx: x + 0.5, tz: y + 0.5, wait: rng.next() * 5, home: new THREE.Vector2(x + 0.5, y + 0.5) });
    }
    for (let i = 0; i < 400 && this.lizards.length < 0; i++) {
      const x = rng.int(2, m.w - 3);
      const y = rng.int(2, m.h - 3);
      if (m.tiles[y * m.w + x] !== Tile.Flat || !farFromStructures(x, y, 5)) continue;
      const o = this.lizardMesh();
      o.position.set(x + 0.5, 0.02, y + 0.5);
      this.root.add(o);
      this.lizards.push({ o, tx: x + 0.5, tz: y + 0.5, wait: rng.next() * 3, home: new THREE.Vector2(x + 0.5, y + 0.5) });
    }
    for (let i = 0; i < 5; i++) {
      const o = this.birdMesh();
      const b: Bird = { o, c: new THREE.Vector3(rng.range(5, m.w - 5), rng.range(4, 6.5), rng.range(5, m.h - 5)), r: rng.range(2, 5), sp: rng.range(0.25, 0.45) * (rng.chance(0.5) ? 1 : -1), ph: rng.next() * 6, wings: o.children.slice(1) };
      this.root.add(o);
      this.birds.push(b);
    }
  }

  private lizardMesh() {
    const g = new THREE.Group();
    const body = mesh(new THREE.CapsuleGeometry(0.035, 0.16, 3, 6).rotateZ(Math.PI / 2), M.lizard, 0, 0.03, 0);
    const tail = mesh(new THREE.ConeGeometry(0.025, 0.2, 5).rotateZ(Math.PI / 2), M.lizard, -0.18, 0.025, 0);
    const head = mesh(new THREE.SphereGeometry(0.035, 6, 5), M.lizard, 0.12, 0.035, 0);
    head.scale.set(1.4, 0.8, 1);
    g.add(body, tail, head);
    for (const [x, z] of [[0.05, 1], [0.05, -1], [-0.06, 1], [-0.06, -1]]) g.add(mesh(new THREE.BoxGeometry(0.02, 0.015, 0.06), M.lizard, x, 0.012, z * 0.04));
    return g;
  }

  private birdMesh() {
    const g = new THREE.Group();
    const body = mesh(new THREE.CapsuleGeometry(0.05, 0.2, 3, 6).rotateZ(Math.PI / 2), M.bird, 0, 0, 0);
    g.add(body);
    for (const s of [-1, 1]) {
      const pivot = new THREE.Group();
      const w = mesh(new THREE.PlaneGeometry(0.22, 0.5).translate(0, 0, 0), M.bird, 0, 0, s * 0.25);
      w.rotation.x = -Math.PI / 2;
      pivot.add(w);
      pivot.userData.s = s;
      g.add(pivot);
    }
    return g;
  }

  /** A band of wasteland beyond the map edge: power line, broken overpass, radar, shacks. */
  private outskirts(rng: Rng) {
    const m = this.m;
    const ground = new THREE.Mesh(new THREE.RingGeometry(0, 1, 4, 1).scale(m.w * 1.6, m.h * 1.6, 1).rotateX(-Math.PI / 2).rotateY(Math.PI / 4), new THREE.MeshStandardMaterial({ color: 0x4c5232, roughness: 1 }));
    ground.position.set(m.w / 2, 0.9, m.h / 2);
    ground.receiveShadow = true;
    this.root.add(ground);
    // power line marching along two edges
    const pts: THREE.Vector3[] = [];
    for (let i = 0; i <= m.w; i += 9) pts.push(new THREE.Vector3(i, 0.9, -2.5));
    for (let j = 9; j <= m.h; j += 9) pts.push(new THREE.Vector3(m.w + 2.5, 0.9, j));
    pts.forEach((p, i) => {
      const py = pylon(3.2);
      py.position.copy(p);
      py.rotation.y = i < m.w / 9 ? 0 : Math.PI / 2;
      this.root.add(py);
      if (i > 0) for (const off of [-0.55, 0.55]) {
        const a = pts[i - 1].clone().add(new THREE.Vector3(0, 2.75, 0));
        const b = p.clone().add(new THREE.Vector3(0, 2.75, 0));
        const dirX = Math.abs(b.x - a.x) > Math.abs(b.z - a.z);
        a.add(dirX ? new THREE.Vector3(0, 0, off) : new THREE.Vector3(off, 0, 0));
        b.add(dirX ? new THREE.Vector3(0, 0, off) : new THREE.Vector3(off, 0, 0));
        this.root.add(cable(a, b));
      }
    });
    const ov = overpass(5);
    ov.position.set(-3, 0.9, m.h * rng.range(0.3, 0.6));
    ov.rotation.y = Math.PI / 2;
    this.root.add(ov);
    const ov2 = overpass(3);
    ov2.position.set(m.w * rng.range(0.2, 0.5), 0.9, m.h + 3);
    this.root.add(ov2);
    const radar = radarMast();
    radar.position.set(m.w + 3.5, 0.9, m.h * rng.range(0.6, 0.9));
    this.root.add(radar);
    for (let i = 0; i < 6; i++) {
      const s = rng.chance(0.6) ? logCabin().g : dryingRack();
      const edge = rng.int(0, 3);
      const along = rng.range(2, (edge % 2 ? m.h : m.w) - 2);
      const out = rng.range(1.5, 4);
      const pos = edge === 0 ? [along, -out] : edge === 1 ? [m.w + out, along] : edge === 2 ? [along, m.h + out] : [-out, along];
      s.position.set(pos[0], 0.9, pos[1]);
      s.rotation.y = rng.next() * 6;
      this.root.add(s);
    }
  }

  update(t: number, dt: number) {
    for (const c of this.cows) {
      const p = c.o.position;
      if (c.wait > 0) {
        c.wait -= dt;
        c.head.rotation.z = -0.5 + Math.sin(t * 2 + p.x) * 0.08; // grazing
        if (c.wait <= 0) {
          const nx = c.home.x + (Math.random() - 0.5) * 3;
          const nz = c.home.y + (Math.random() - 0.5) * 3;
          if (this.m.tiles[Math.floor(nz) * this.m.w + Math.floor(nx)] === Tile.Flat) {
            c.tx = nx;
            c.tz = nz;
          } else c.wait = 2;
        }
        continue;
      }
      const dx = c.tx - p.x;
      const dz = c.tz - p.z;
      const d = Math.hypot(dx, dz);
      c.head.rotation.z = 0;
      if (d < 0.05) {
        c.wait = 4 + Math.random() * 8;
        continue;
      }
      const step = Math.min(d, 0.25 * dt);
      p.x += (dx / d) * step;
      p.z += (dz / d) * step;
      p.y = this.hf.ground(p.x, p.z);
      c.o.rotation.y = -Math.atan2(dz, dx);
    }
    for (const b of this.balloons) {
      b.o.position.set(b.base.x + Math.sin(t * 0.05 + b.ph) * 4, b.base.y + Math.sin(t * 0.4 + b.ph) * 0.2, b.base.z + Math.cos(t * 0.04 + b.ph) * 4);
      b.o.rotation.z = Math.sin(t * 0.6 + b.ph) * 0.05;
    }
    for (const b of this.birds) {
      const a = t * b.sp + b.ph;
      b.o.position.set(b.c.x + Math.cos(a) * b.r, b.c.y + Math.sin(t * 0.3 + b.ph) * 0.3, b.c.z + Math.sin(a) * b.r);
      b.o.rotation.y = -(a + (b.sp > 0 ? Math.PI / 2 : -Math.PI / 2));
      b.o.rotation.x = b.sp > 0 ? -0.25 : 0.25; // banking into the turn
      const flap = Math.sin(t * 6 + b.ph) > 0.6 ? Math.sin(t * 14) * 0.5 : 0.08; // mostly gliding
      for (const w of b.wings) w.rotation.x = flap * w.userData.s;
    }
    for (const l of this.lizards) {
      const p = l.o.position;
      if (l.wait > 0) {
        l.wait -= dt;
        if (l.wait <= 0) {
          // pick a nearby flat spot to dart to
          for (let k = 0; k < 6; k++) {
            const nx = l.home.x + (Math.random() - 0.5) * 4;
            const nz = l.home.y + (Math.random() - 0.5) * 4;
            if (this.m.tiles[Math.floor(nz) * this.m.w + Math.floor(nx)] === Tile.Flat) {
              l.tx = nx;
              l.tz = nz;
              break;
            }
          }
        }
        continue;
      }
      const dx = l.tx - p.x;
      const dz = l.tz - p.z;
      const d = Math.hypot(dx, dz);
      if (d < 0.05) {
        l.wait = 1 + Math.random() * 4;
        continue;
      }
      const step = Math.min(d, 1.6 * dt);
      p.x += (dx / d) * step;
      p.z += (dz / d) * step;
      p.y = this.hf.ground(p.x, p.z) + 0.01;
      l.o.rotation.y = -Math.atan2(dz, dx) + Math.sin(t * 30) * 0.15;
    }
  }
}
