import * as THREE from 'three';
import { Rng, makeNoise } from '../core/rng';
import { Tile, type MapData } from '../core/types';
import type { Heightfield } from './heightfield';
import { LOW_END } from './sky';

// Instanced, wind-blown vegetation: meadow grass, wheat fields, trees and
// haystacks. One draw call per kind; the wind lives in the vertex shader.

/** Wheat fields: patches of farmland on a coarse grid (shared with terrain colouring). */
export function fieldMask(m: MapData) {
  const rng = new Rng(m.seed + 4242);
  const noise = makeNoise(rng);
  return (x: number, z: number) => {
    const cx = Math.floor(x / 7);
    const cz = Math.floor(z / 6);
    const on = noise(cx * 0.9 + 3.1, cz * 0.9 + 7.7, 1) > 0.52;
    // keep a path between neighbouring fields
    const fx = x / 7 - cx;
    const fz = z / 6 - cz;
    return on && fx > 0.08 && fx < 0.92 && fz > 0.1 && fz < 0.9;
  };
}

function tuftGeometry(blades: number, h: number): THREE.BufferGeometry {
  const pos: number[] = [];
  const norm: number[] = [];
  const tip: number[] = [];
  for (let b = 0; b < blades; b++) {
    const a = (b / blades) * Math.PI + Math.random() * 0.4;
    const ox = (Math.random() - 0.5) * 0.12;
    const oz = (Math.random() - 0.5) * 0.12;
    const w = 0.07;
    const bh = h * (0.7 + Math.random() * 0.4);
    const lean = (Math.random() - 0.5) * 0.08;
    const dx = Math.cos(a) * w;
    const dz = Math.sin(a) * w;
    const v = [
      [ox - dx, 0, oz - dz, 0], [ox + dx, 0, oz + dz, 0], [ox + lean, bh, oz + lean, 1],
    ];
    for (const [x, y, z, t] of v) {
      pos.push(x, y, z);
      norm.push(0, 1, 0); // up-facing normals light blades like the ground
      tip.push(t);
    }
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setAttribute('normal', new THREE.Float32BufferAttribute(norm, 3));
  g.setAttribute('aTip', new THREE.Float32BufferAttribute(tip, 1));
  return g;
}

/** Adds wind sway (stronger at blade tips) to a standard material. */
function windy(mat: THREE.MeshStandardMaterial, time: { value: number }, strength: number) {
  mat.onBeforeCompile = (sh) => {
    sh.uniforms.uTime = time;
    sh.vertexShader = sh.vertexShader
      .replace('#include <common>', '#include <common>\nattribute float aTip;\nuniform float uTime;\nvarying float vTip;')
      .replace(
        '#include <begin_vertex>',
        `#include <begin_vertex>
        vTip = aTip;
        vec4 wp = instanceMatrix * vec4(0.0, 0.0, 0.0, 1.0);
        float gust = sin(wp.x * 0.35 + uTime * 1.3) * 0.5 + sin(wp.z * 0.5 + uTime * 0.9) * 0.3 + 0.4;
        float sway = sin(uTime * 2.4 + wp.x * 1.7 + wp.z * 1.3) * 0.35 + gust;
        transformed.x += sway * ${strength.toFixed(3)} * aTip;
        transformed.z += sway * ${(strength * 0.5).toFixed(3)} * aTip;`,
      );
    sh.fragmentShader = sh.fragmentShader
      .replace('#include <common>', '#include <common>\nvarying float vTip;')
      .replace('#include <color_fragment>', '#include <color_fragment>\ndiffuseColor.rgb *= mix(0.45, 1.15, vTip);');
  };
  return mat;
}

export function buildVegetation(m: MapData, hf: Heightfield, time: { value: number }): THREE.Group {
  const g = new THREE.Group();
  const rng = new Rng(m.seed + 777);
  const inField = fieldMask(m);
  const blocked = (x: number, z: number, r: number) => m.structures.some((s) => Math.hypot(s.tx + 0.5 - x, s.ty + 0.5 - z) < r);
  const density = LOW_END ? 1.6 : 3.2; // tufts per open tile
  const grass: THREE.Matrix4[] = [];
  const grassCol: THREE.Color[] = [];
  const wheat: THREE.Matrix4[] = [];
  const hay: THREE.Matrix4[] = [];
  const q = new THREE.Quaternion();
  const up = new THREE.Vector3(0, 1, 0);
  const c = new THREE.Color();
  for (let y = 1; y < m.h - 1; y++)
    for (let x = 1; x < m.w - 1; x++) {
      const t = m.tiles[y * m.w + x];
      if (t === Tile.Wall || t === Tile.Chasm) continue;
      const n = Math.floor(density + rng.next());
      for (let i = 0; i < n * (t === Tile.Rough ? 0.5 : 1); i++) {
        const px = x + rng.next();
        const pz = y + rng.next();
        if (blocked(px, pz, 1.4)) continue;
        q.setFromAxisAngle(up, rng.next() * Math.PI * 2);
        const field = t === Tile.Flat && inField(px, pz);
        const s = field ? 1 : 0.6 + rng.next() * 0.6;
        const mt = new THREE.Matrix4().compose(new THREE.Vector3(px, hf.at(px, pz), pz), q.clone(), new THREE.Vector3(s, s, s));
        if (field) {
          wheat.push(mt);
          if (rng.chance(0.012)) hay.push(new THREE.Matrix4().compose(new THREE.Vector3(px, hf.at(px, pz), pz), q.clone(), new THREE.Vector3(1, 0.8 + rng.next() * 0.3, 1)));
        } else {
          grass.push(mt);
          grassCol.push(c.setHSL(0.17 + rng.next() * 0.07, 0.38, 0.34 + rng.next() * 0.12, THREE.SRGBColorSpace).clone());
        }
      }
    }
  const grassMat = windy(new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 0.9, side: THREE.DoubleSide }), time, 0.05);
  const gm = new THREE.InstancedMesh(tuftGeometry(7, 0.3), grassMat, Math.max(1, grass.length));
  grass.forEach((mt, i) => {
    gm.setMatrixAt(i, mt);
    gm.setColorAt(i, grassCol[i]);
  });
  gm.count = grass.length;
  gm.receiveShadow = true;
  const wheatMat = windy(new THREE.MeshStandardMaterial({ color: 0xd9b25a, roughness: 0.8, side: THREE.DoubleSide }), time, 0.08);
  const wm = new THREE.InstancedMesh(tuftGeometry(10, 0.42), wheatMat, Math.max(1, wheat.length));
  wheat.forEach((mt, i) => wm.setMatrixAt(i, mt));
  wm.count = wheat.length;
  wm.receiveShadow = true;
  const hayMat = new THREE.MeshStandardMaterial({ color: 0xc9a352, roughness: 1 });
  const hm = new THREE.InstancedMesh(new THREE.ConeGeometry(0.32, 0.55, 10, 2).translate(0, 0.27, 0), hayMat, Math.max(1, hay.length));
  hay.forEach((mt, i) => hm.setMatrixAt(i, mt));
  hm.count = hay.length;
  hm.castShadow = true;
  hm.receiveShadow = true;
  g.add(gm, wm, hm, buildTrees(m, hf, rng, time));
  return g;
}

/** Pines and birches on the hills and around the field's edge. */
function buildTrees(m: MapData, hf: Heightfield, rng: Rng, time: { value: number }): THREE.Group {
  const pines: THREE.Matrix4[] = [];
  const birches: THREE.Matrix4[] = [];
  const q = new THREE.Quaternion();
  const up = new THREE.Vector3(0, 1, 0);
  const add = (x: number, z: number, y: number) => {
    const s = 0.7 + rng.next() * 0.7;
    q.setFromAxisAngle(up, rng.next() * 6);
    (rng.chance(0.6) ? pines : birches).push(new THREE.Matrix4().compose(new THREE.Vector3(x, y, z), q.clone(), new THREE.Vector3(s, s * (0.9 + rng.next() * 0.4), s)));
  };
  for (let y = 1; y < m.h - 1; y++)
    for (let x = 1; x < m.w - 1; x++)
      if (m.tiles[y * m.w + x] === Tile.Wall && rng.chance(LOW_END ? 0.18 : 0.3)) {
        const px = x + rng.range(0.2, 0.8);
        const pz = y + rng.range(0.2, 0.8);
        add(px, pz, hf.at(px, pz) - 0.05);
      }
  // a treeline beyond the map edge
  const ring = LOW_END ? 140 : 260;
  for (let i = 0; i < ring; i++) {
    const side = i % 4;
    const along = rng.range(-6, (side % 2 ? m.h : m.w) + 6);
    const out = rng.range(3, 14);
    const [x, z] = side === 0 ? [along, -out] : side === 1 ? [m.w + out, along] : side === 2 ? [along, m.h + out] : [-out, along];
    add(x, z, 0.9);
  }
  const trunk = new THREE.MeshStandardMaterial({ color: 0x4a3a2a, roughness: 1 });
  const needles = windy(new THREE.MeshStandardMaterial({ color: 0x2f4a2c, roughness: 0.95, flatShading: true }), time, 0.03);
  const birchBark = new THREE.MeshStandardMaterial({ color: 0xd8d4c8, roughness: 0.8 });
  const leaves = windy(new THREE.MeshStandardMaterial({ color: 0x8a9a3e, roughness: 0.9, flatShading: true }), time, 0.04);
  const tipped = (geo: THREE.BufferGeometry, from: number, to: number) => {
    const p = geo.attributes.position;
    const tip = new Float32Array(p.count);
    for (let i = 0; i < p.count; i++) tip[i] = Math.max(0, Math.min(1, (p.getY(i) - from) / (to - from)));
    geo.setAttribute('aTip', new THREE.BufferAttribute(tip, 1));
    return geo;
  };
  const pineCrown = tipped(new THREE.ConeGeometry(0.45, 1.6, 7, 3).translate(0, 1.3, 0), 0.5, 2.1);
  const birchCrown = tipped(new THREE.IcosahedronGeometry(0.5, 1).scale(0.8, 1.3, 0.8).translate(0, 1.5, 0), 0.9, 2.2);
  const g = new THREE.Group();
  const inst = (geo: THREE.BufferGeometry, mat: THREE.Material, list: THREE.Matrix4[]) => {
    const im = new THREE.InstancedMesh(geo, mat, Math.max(1, list.length));
    list.forEach((mt, i) => im.setMatrixAt(i, mt));
    im.count = list.length;
    im.castShadow = true;
    im.receiveShadow = true;
    g.add(im);
  };
  inst(new THREE.CylinderGeometry(0.05, 0.08, 0.8, 5).translate(0, 0.4, 0), trunk, pines);
  inst(pineCrown, needles, pines);
  inst(new THREE.CylinderGeometry(0.035, 0.05, 1.3, 5).translate(0, 0.65, 0), birchBark, birches);
  inst(birchCrown, leaves, birches);
  return g;
}
