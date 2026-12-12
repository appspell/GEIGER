import * as THREE from 'three';
import { makeNoise, Rng } from '../core/rng';
import { Tile, type MapData } from '../core/types';
import type { Heightfield } from './heightfield';
import { fieldMask } from './vegetation';

const RES = 4; // vertices per tile edge

/**
 * Terrain mesh: MeshStandardMaterial (so it receives shadows) extended with a
 * custom shader chunk for the tactical grid, team territory glow and cliff rims.
 */
export function buildTerrain(m: MapData, hf: Heightfield, territory: THREE.DataTexture, time: { value: number }) {
  const segX = m.w * RES;
  const segZ = m.h * RES;
  const geo = new THREE.PlaneGeometry(m.w, m.h, segX, segZ);
  geo.rotateX(-Math.PI / 2);
  geo.translate(m.w / 2, 0, m.h / 2);
  const pos = geo.attributes.position as THREE.BufferAttribute;
  const colors = new Float32Array(pos.count * 3);
  const kinds = new Float32Array(pos.count);
  const rng = new Rng(m.seed + 17);
  const n = makeNoise(rng);
  const c = new THREE.Color();
  const field = fieldMask(m);
  for (let i = 0; i < pos.count; i++) {
    const x = pos.getX(i);
    const z = pos.getZ(i);
    let y = hf.at(x, z);
    const tx = Math.min(m.w - 1, Math.max(0, Math.floor(x)));
    const tz = Math.min(m.h - 1, Math.max(0, Math.floor(z)));
    const t = m.tiles[tz * m.w + tx] as Tile;
    const detail = n(x * 0.9, z * 0.9, 3);
    if (y > 0.3) y += (n(x * 2.3, z * 2.3, 2) - 0.5) * 0.5 * Math.min(1, y - 0.3); // rocky ridges
    if (t === Tile.Rough) y += (n(x * 3.1, z * 3.1, 2) - 0.45) * 0.12;
    pos.setY(i, y);
    // countryside palette: rocky hills, muddy pond beds, dirt, meadow and ploughed fields
    if (y > 0.35) c.setHSL(0.12 + detail * 0.05, 0.12, 0.3 + detail * 0.12, THREE.SRGBColorSpace);
    else if (y < -0.2) c.setHSL(0.1, 0.3, 0.12, THREE.SRGBColorSpace);
    else if (t === Tile.Rough) c.setHSL(0.08, 0.3, 0.26 + detail * 0.08, THREE.SRGBColorSpace);
    else if (field(x, z)) c.setHSL(0.1, 0.45, 0.33 + detail * 0.06, THREE.SRGBColorSpace);
    else c.setHSL(0.19 + detail * 0.04, 0.32, 0.25 + detail * 0.08, THREE.SRGBColorSpace);
    colors.set([c.r, c.g, c.b], i * 3);
    kinds[i] = t;
  }
  geo.setAttribute('color', new THREE.BufferAttribute(colors, 3));
  geo.setAttribute('aKind', new THREE.BufferAttribute(kinds, 1));
  geo.computeVertexNormals();

  const mat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.95, metalness: 0.0 });
  mat.onBeforeCompile = (sh) => {
    sh.uniforms.uTerritory = { value: territory };
    sh.uniforms.uTime = time;
    sh.uniforms.uMapSize = { value: new THREE.Vector2(m.w, m.h) };
    sh.vertexShader = sh.vertexShader
      .replace('#include <common>', '#include <common>\nattribute float aKind;\nvarying vec3 vWorld;\nvarying float vKind;\nvarying vec3 vN;')
      .replace('#include <worldpos_vertex>', '#include <worldpos_vertex>\nvWorld = (modelMatrix * vec4(transformed,1.0)).xyz;\nvKind = aKind;\nvN = normalize(mat3(modelMatrix) * objectNormal);');
    sh.fragmentShader = sh.fragmentShader
      .replace(
        '#include <common>',
        `#include <common>
        uniform sampler2D uTerritory; uniform float uTime; uniform vec2 uMapSize;
        varying vec3 vWorld; varying float vKind; varying vec3 vN;
        float gridLine(vec2 p, float w){ vec2 g = abs(fract(p) - 0.5); float d = 0.5 - max(g.x, g.y); return 1.0 - smoothstep(0.0, w, d); }
        float hsh(vec2 p){ return fract(sin(dot(p, vec2(127.1,311.7))) * 43758.5453); }
        float vn(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
          return mix(mix(hsh(i),hsh(i+vec2(1,0)),f.x), mix(hsh(i+vec2(0,1)),hsh(i+vec2(1,1)),f.x), f.y); }`,
      )
      .replace(
        '#include <color_fragment>',
        `#include <color_fragment>
        {
          float flatC = smoothstep(0.7, 0.95, vN.y) * (1.0 - smoothstep(0.25, 0.45, abs(vWorld.y)));
          // wind ripples on the sand, bent by low-frequency noise
          vec2 q = vWorld.xz;
          float warp = vn(q * 0.15) * 6.0;
          float rip = sin(q.x * 3.2 + q.y * 1.3 + warp);
          float rip2 = sin(q.x * 7.1 - q.y * 2.0 + warp * 1.7);
          diffuseColor.rgb *= 1.0 + flatC * (rip * 0.02 + rip2 * 0.015) + (vn(q * 6.0) - 0.5) * 0.18;
          // grass creeps over the flat tops of the hills
          float top = smoothstep(0.85, 0.97, vN.y) * smoothstep(0.5, 0.9, vWorld.y);
          diffuseColor.rgb = mix(diffuseColor.rgb, vec3(0.2, 0.26, 0.12) * (0.8 + vn(q * 3.0) * 0.4), top * 0.85);
          // sandstone strata on mesa walls
          float cliff = smoothstep(0.3, 0.6, vWorld.y) * (1.0 - smoothstep(0.75, 0.95, vN.y));
          float strata = sin(vWorld.y * 22.0 + vn(q * 0.8) * 2.0);
          diffuseColor.rgb *= 1.0 + cliff * strata * 0.14;
          diffuseColor.rgb = mix(diffuseColor.rgb, diffuseColor.rgb * vec3(0.95, 0.97, 1.0), cliff * 0.5);
          // melting snow lying in hollows and on the hilltops
          float snow = smoothstep(0.6, 0.72, vn(q * 0.35) * 0.7 + vn(q * 1.6) * 0.3 + smoothstep(0.9, 1.6, vWorld.y) * 0.25);
          diffuseColor.rgb = mix(diffuseColor.rgb, vec3(0.86, 0.88, 0.9), snow * smoothstep(0.6, 0.9, vN.y) * 0.9);
          // faint tactical grid pressed into the sand
          diffuseColor.rgb *= 1.0 - gridLine(vWorld.xz, 0.025) * flatC * 0.12;
        }`,
      )
      .replace(
        '#include <emissivemap_fragment>',
        `#include <emissivemap_fragment>
        vec2 uv = vWorld.xz / uMapSize;
        vec4 terr = texture2D(uTerritory, uv);
        float flatK = smoothstep(0.75, 0.95, vN.y) * (1.0 - smoothstep(0.3, 0.5, abs(vWorld.y)));
        float grid = gridLine(vWorld.xz, 0.03) * flatK;
        vec3 blue = vec3(0.21, 0.84, 1.0); vec3 red = vec3(1.0, 0.24, 0.16);
        float pulse = 0.5 + 0.5 * sin(uTime * 1.6 - length(vWorld.xz - uMapSize * 0.5) * 0.25);
        vec3 tint = blue * terr.r + red * terr.g;
        float own = max(terr.r, terr.g);
        // territory edge (where influence crosses ~0.5)
        float edge = (1.0 - smoothstep(0.0, 0.08, abs(own - 0.45))) * flatK;
        totalEmissiveRadiance += tint * (0.015 + grid * (0.1 + 0.1 * pulse)) + tint * edge * 0.45;
        float pit = 1.0 - smoothstep(-0.7, -0.15, vWorld.y);
        diffuseColor.rgb *= 1.0 - pit * 0.4; // wet, dark banks`,
      );
  };
  const mesh = new THREE.Mesh(geo, mat);
  mesh.receiveShadow = true;
  mesh.castShadow = true;
  return mesh;
}

/** Animated energy surface that fills chasms. */
export function buildRift(m: MapData, time: { value: number }) {
  const geo = new THREE.PlaneGeometry(m.w, m.h);
  geo.rotateX(-Math.PI / 2);
  geo.translate(m.w / 2, -0.3, m.h / 2);
  const mat = new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    uniforms: { uTime: time, uSky: { value: new THREE.Color(0x9aa3a3) }, uDeep: { value: new THREE.Color(0x1c2420) } },
    vertexShader: `varying vec3 vW; void main(){ vec4 w = modelMatrix * vec4(position,1.0); vW = w.xyz; gl_Position = projectionMatrix * viewMatrix * w; }`,
    fragmentShader: `
      uniform float uTime; varying vec3 vW;
      float h(vec2 p){ return fract(sin(dot(p, vec2(127.1,311.7))) * 43758.5453); }
      float n(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
        return mix(mix(h(i),h(i+vec2(1,0)),f.x), mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x), f.y); }
      uniform vec3 uSky; uniform vec3 uDeep;
      void main(){
        // murky pond: dark water reflecting an overcast sky, wind ripples and glints
        vec2 p = vW.xz;
        float r1 = n(p * 3.0 + vec2(uTime * 0.25, uTime * 0.1));
        float r2 = n(p * 7.0 - vec2(uTime * 0.4, -uTime * 0.2));
        vec3 nrm = normalize(vec3((r1 - 0.5) * 0.35 + (r2 - 0.5) * 0.15, 1.0, (r2 - 0.5) * 0.35));
        vec3 v = normalize(cameraPosition - vW);
        float fres = pow(1.0 - max(dot(nrm, v), 0.0), 3.0);
        vec3 col = mix(uDeep, uSky, 0.35 + fres * 0.65);
        vec3 sunDir = normalize(vec3(0.7, 0.35, 0.45));
        float spec = pow(max(dot(reflect(-sunDir, nrm), v), 0.0), 60.0);
        col += vec3(1.0, 0.95, 0.85) * spec * 0.6;
        gl_FragColor = vec4(col, 1.0);
      }`,
  });
  mat.depthWrite = true;
  mat.transparent = false;
  return new THREE.Mesh(geo, mat);
}

/** Scattered rocks on rough ground and crystals on ridges (instanced). */
export function buildProps(m: MapData, hf: Heightfield) {
  const rng = new Rng(m.seed + 99);
  const rocks: THREE.Matrix4[] = [];
  const crystals: THREE.Matrix4[] = [];
  const barrels: THREE.Matrix4[] = [];
  const scrap: THREE.Matrix4[] = [];
  const isPit = (x: number, y: number) => m.tiles[y * m.w + x] === Tile.Chasm;
  const q = new THREE.Quaternion();
  const e = new THREE.Euler();
  for (let y = 1; y < m.h - 1; y++)
    for (let x = 1; x < m.w - 1; x++) {
      const t = m.tiles[y * m.w + x];
      const nearPit = t === Tile.Flat && (isPit(x + 1, y) || isPit(x - 1, y) || isPit(x, y + 1) || isPit(x, y - 1));
      if (t !== Tile.Wall && t !== Tile.Chasm && !m.blocked[y * m.w + x] && rng.chance(nearPit ? 0.3 : t === Tile.Rough ? 0.08 : 0.012)) {
        // toppled or standing rusty drums, clustered at the sludge
        const px = x + rng.range(0.25, 0.75);
        const pz = y + rng.range(0.25, 0.75);
        const down = rng.chance(0.35);
        e.set(down ? Math.PI / 2 : rng.range(-0.1, 0.1), rng.next() * 6, 0);
        barrels.push(new THREE.Matrix4().compose(new THREE.Vector3(px, hf.at(px, pz) + (down ? 0.09 : 0.14), pz), q.setFromEuler(e).clone(), new THREE.Vector3(1, 1, 1)));
      }
      if (t === Tile.Rough && rng.chance(0.25)) {
        const px = x + rng.range(0.2, 0.8);
        const pz = y + rng.range(0.2, 0.8);
        e.set(rng.range(-0.5, 0.5), rng.next() * 6, rng.range(-0.5, 0.5));
        scrap.push(new THREE.Matrix4().compose(new THREE.Vector3(px, hf.at(px, pz) + 0.05, pz), q.setFromEuler(e).clone(), new THREE.Vector3(rng.range(0.2, 0.5), rng.range(0.03, 0.08), rng.range(0.15, 0.4))));
      }
      if (t === Tile.Rough && rng.chance(0.7)) {
        const px = x + rng.range(0.2, 0.8);
        const pz = y + rng.range(0.2, 0.8);
        const s = rng.range(0.08, 0.2);
        e.set(rng.next() * 3, rng.next() * 3, rng.next() * 3);
        rocks.push(new THREE.Matrix4().compose(new THREE.Vector3(px, hf.at(px, pz) + s * 0.3, pz), q.setFromEuler(e).clone(), new THREE.Vector3(s, s * 0.7, s)));
      } else if (t === Tile.Wall && rng.chance(0.08)) {
        const px = x + 0.5;
        const pz = y + 0.5;
        const s = rng.range(0.25, 0.5);
        e.set(rng.range(-0.3, 0.3), rng.next() * 6, rng.range(-0.3, 0.3));
        crystals.push(new THREE.Matrix4().compose(new THREE.Vector3(px, hf.at(px, pz) + 0.1, pz), q.setFromEuler(e).clone(), new THREE.Vector3(s * 0.5, s * 2, s * 0.5)));
      }
    }
  const g = new THREE.Group();
  const rockMesh = new THREE.InstancedMesh(new THREE.DodecahedronGeometry(1, 0), new THREE.MeshStandardMaterial({ color: 0x77726a, roughness: 1, flatShading: true }), Math.max(1, rocks.length));
  rocks.forEach((mt, i) => rockMesh.setMatrixAt(i, mt));
  rockMesh.count = rocks.length;
  rockMesh.castShadow = true;
  rockMesh.receiveShadow = true;
  const crysMesh = new THREE.InstancedMesh(
    new THREE.CylinderGeometry(0.35, 1, 1, 5, 3).translate(0, 0.5, 0),
    new THREE.MeshStandardMaterial({ color: 0x6d6a62, roughness: 1, flatShading: true }),
    Math.max(1, crystals.length),
  );
  crystals.forEach((mt, i) => crysMesh.setMatrixAt(i, mt));
  crysMesh.count = crystals.length;
  crysMesh.castShadow = true;
  const inst = (geo: THREE.BufferGeometry, mat: THREE.Material | THREE.Material[], list: THREE.Matrix4[]) => {
    const im = new THREE.InstancedMesh(geo, mat, Math.max(1, list.length));
    list.forEach((mt, i) => im.setMatrixAt(i, mt));
    im.count = list.length;
    im.castShadow = true;
    im.receiveShadow = true;
    return im;
  };
  // drum: rusty side, glowing toxic lid (cylinder material groups: side, top, bottom)
  const rust = new THREE.MeshStandardMaterial({ color: 0x8b4a22, roughness: 0.85, metalness: 0.5 });
  const lid = new THREE.MeshStandardMaterial({ color: 0x223311, emissive: 0x7dff3a, emissiveIntensity: 1.4 });
  const drum = inst(new THREE.CylinderGeometry(0.09, 0.09, 0.28, 10), [rust, lid, rust], barrels);
  const sheet = inst(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshStandardMaterial({ color: 0x6d5a4a, roughness: 0.7, metalness: 0.6 }), scrap);
  g.add(rockMesh, crysMesh, drum, sheet);
  return g;
}

/** Territory influence texture: R = player, G = enemy. */
export function makeTerritory(m: MapData) {
  const data = new Uint8Array(m.w * m.h * 4);
  const tex = new THREE.DataTexture(data, m.w, m.h, THREE.RGBAFormat);
  tex.magFilter = THREE.LinearFilter;
  tex.minFilter = THREE.LinearFilter;
  tex.needsUpdate = true;
  const update = () => {
    for (let y = 0; y < m.h; y++)
      for (let x = 0; x < m.w; x++) {
        let a = 0;
        let b = 0;
        for (const s of m.structures) {
          if (s.owner === -1) continue;
          const R = s.kind === 'base' ? 6.5 : 3.8;
          const d = Math.hypot(s.tx - x, s.ty - y);
          const v = Math.max(0, 1 - d / R);
          if (s.owner === 0) a = Math.max(a, v);
          else b = Math.max(b, v);
        }
        const i = (y * m.w + x) * 4;
        data[i] = Math.min(255, a * 2 * 255);
        data[i + 1] = Math.min(255, b * 2 * 255);
        data[i + 3] = 255;
      }
    tex.needsUpdate = true;
  };
  update();
  return { tex, update };
}
