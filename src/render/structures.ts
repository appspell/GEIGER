import * as THREE from 'three';
import { PART_COLORS } from '../core/config';
import type { FactoryKind, Structure } from '../core/types';
import { teamColor } from './palette';
import { concrete, corrugated, hazard } from './textures';

const ringVS = `varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }`;
const ringFS = `
  uniform vec3 uColor; uniform vec3 uCapColor; uniform float uProgress; uniform float uTime; varying vec2 vUv;
  void main(){
    vec2 p = vUv * 2.0 - 1.0; float r = length(p); float a = atan(p.y, p.x) / 6.28318 + 0.5;
    float ring = smoothstep(0.80, 0.84, r) * (1.0 - smoothstep(0.95, 0.99, r));
    float dash = step(0.5, fract(a * 24.0 + uTime * 0.3));
    float prog = step(a, uProgress) * smoothstep(0.62, 0.66, r) * (1.0 - smoothstep(0.76, 0.8, r));
    vec3 col = uColor * ring * (0.5 + 0.5 * dash) * 1.6 + uCapColor * prog * 2.5;
    float alpha = ring * (0.35 + 0.4 * dash) + prog;
    if (alpha < 0.01) discard;
    gl_FragColor = vec4(col, alpha);
  }`;

const domeVS = `varying vec3 vN; varying vec3 vV; varying float vY;
  void main(){ vec4 w = modelMatrix * vec4(position,1.0); vN = normalize(mat3(modelMatrix) * normal); vV = normalize(cameraPosition - w.xyz); vY = position.y; gl_Position = projectionMatrix * viewMatrix * w; }`;
const domeFS = `uniform vec3 uColor; uniform float uTime; varying vec3 vN; varying vec3 vV; varying float vY;
  void main(){
    float f = pow(1.0 - abs(dot(vN, vV)), 2.5);
    float scan = 0.5 + 0.5 * sin(vY * 40.0 - uTime * 4.0);
    float hex = step(0.92, fract(vY * 8.0 + uTime * 0.2));
    vec3 c = uColor * (f * 0.35 + scan * 0.02 + hex * 0.08);
    gl_FragColor = vec4(c, 1.0);
  }`;

export interface StructureView {
  s: Structure;
  group: THREE.Group;
  ring: THREE.ShaderMaterial;
  accents: THREE.MeshStandardMaterial[];
  dome?: THREE.ShaderMaterial;
  spinner: THREE.Object3D;
  turret?: THREE.Object3D;
  owner: number;
}

const metal = (hex: number, rough = 0.6, metalness = 0.5) => new THREE.MeshStandardMaterial({ color: hex, roughness: rough, metalness });
const rusty = () => new THREE.MeshStandardMaterial({ map: corrugated(), roughness: 0.8, metalness: 0.45 });
const slab = () => new THREE.MeshStandardMaterial({ map: concrete(), roughness: 0.95, metalness: 0 });
const stripes = () => new THREE.MeshStandardMaterial({ map: hazard(), roughness: 0.7, metalness: 0.2 });

function glyph(kind: FactoryKind): THREE.BufferGeometry {
  switch (kind) {
    case 'chassis': return new THREE.TorusGeometry(0.22, 0.07, 8, 20);
    case 'cannon': return new THREE.CylinderGeometry(0.08, 0.08, 0.5, 10).rotateZ(Math.PI / 2);
    case 'rocket': return new THREE.ConeGeometry(0.16, 0.45, 8);
    case 'laser': return new THREE.OctahedronGeometry(0.24, 0);
    case 'core': return new THREE.IcosahedronGeometry(0.22, 1);
    case 'circuit': return new THREE.BoxGeometry(0.32, 0.32, 0.32);
  }
}

export function buildStructure(s: Structure, time: { value: number }, groundY: number): StructureView {
  const g = new THREE.Group();
  g.position.set(s.tx + 0.5, groundY, s.ty + 0.5);
  const accent = new THREE.MeshStandardMaterial({ color: 0x111111, emissive: teamColor(s.owner), emissiveIntensity: 2.2, roughness: 0.3 });
  const accents = [accent];
  const ringR = s.kind === 'base' ? 2.4 : 1.9;
  const ring = new THREE.ShaderMaterial({
    transparent: true, depthWrite: false, vertexShader: ringVS, fragmentShader: ringFS,
    uniforms: { uColor: { value: teamColor(s.owner) }, uCapColor: { value: new THREE.Color() }, uProgress: { value: 0 }, uTime: time },
  });
  const ringMesh = new THREE.Mesh(new THREE.PlaneGeometry(ringR * 2, ringR * 2).rotateX(-Math.PI / 2), ring);
  ringMesh.position.y = 0.04;
  ringMesh.renderOrder = 2;
  g.add(ringMesh);
  const view: StructureView = { s, group: g, ring, accents, spinner: g, owner: s.owner };

  if (s.kind === 'base') {
    const pad = new THREE.Mesh(new THREE.CylinderGeometry(1.75, 1.95, 0.22, 6), [stripes(), slab(), slab()]);
    pad.position.y = 0.11;
    const trim = new THREE.Mesh(new THREE.CylinderGeometry(1.8, 1.8, 0.05, 6, 1, true), accent);
    trim.position.y = 0.23;
    const tower = new THREE.Mesh(new THREE.CylinderGeometry(0.45, 0.7, 1.1, 6), rusty());
    tower.position.y = 0.75;
    const band = new THREE.Mesh(new THREE.CylinderGeometry(0.5, 0.5, 0.12, 6), accent);
    band.position.y = 0.9;
    const top = new THREE.Group();
    top.position.y = 1.35;
    const dish = new THREE.Mesh(new THREE.CylinderGeometry(0.38, 0.1, 0.15, 12), metal(0xb8a890, 0.45, 0.7));
    const mast = new THREE.Mesh(new THREE.BoxGeometry(0.06, 0.5, 0.06), metal(0x5a4a3a));
    mast.position.y = 0.25;
    const beacon = new THREE.Mesh(new THREE.SphereGeometry(0.08, 10, 8), accent);
    beacon.position.y = 0.52;
    top.add(dish, mast, beacon);
    const turret = new THREE.Group();
    turret.position.y = 1.05;
    const barrel = new THREE.Mesh(new THREE.BoxGeometry(0.75, 0.1, 0.1), metal(0x2e2620));
    barrel.position.x = 0.45;
    turret.add(barrel);
    // corner pylons
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * Math.PI * 2 + Math.PI / 6;
      const p = new THREE.Mesh(new THREE.BoxGeometry(0.18, 0.5, 0.18), slab());
      p.position.set(Math.cos(a) * 1.5, 0.45, Math.sin(a) * 1.5);
      const l = new THREE.Mesh(new THREE.BoxGeometry(0.17, 0.08, 0.17), accent);
      l.position.set(Math.cos(a) * 1.5, 0.66, Math.sin(a) * 1.5);
      g.add(p, l);
    }
    const dome = new THREE.ShaderMaterial({
      transparent: true, depthWrite: false, side: THREE.DoubleSide, blending: THREE.AdditiveBlending,
      vertexShader: domeVS, fragmentShader: domeFS, uniforms: { uColor: { value: teamColor(s.owner) }, uTime: time },
    });
    const domeMesh = new THREE.Mesh(new THREE.SphereGeometry(1.9, 32, 16, 0, Math.PI * 2, 0, Math.PI / 2), dome);
    domeMesh.renderOrder = 3;
    g.add(pad, trim, tower, band, top, turret, domeMesh);
    view.dome = dome;
    view.spinner = top;
    view.turret = turret;
  } else {
    const body = new THREE.Mesh(new THREE.BoxGeometry(1.2, 0.7, 1.2), rusty());
    body.position.y = 0.35;
    const roof = new THREE.Mesh(new THREE.BoxGeometry(1.3, 0.1, 1.3), slab());
    roof.position.y = 0.75;
    const stripe = new THREE.Mesh(new THREE.BoxGeometry(1.22, 0.07, 1.22), accent);
    stripe.position.y = 0.55;
    const chimney = new THREE.Mesh(new THREE.CylinderGeometry(0.12, 0.14, 0.6, 8), rusty());
    chimney.position.set(0.38, 0.95, -0.38);
    const col = new THREE.Color(PART_COLORS[s.ftype!]);
    const glyphMat = new THREE.MeshStandardMaterial({ color: col, emissive: col, emissiveIntensity: 2.4, roughness: 0.2, metalness: 0.3 });
    const icon = new THREE.Mesh(glyph(s.ftype!), glyphMat);
    icon.position.y = 1.25;
    const plinth = new THREE.Mesh(new THREE.CylinderGeometry(0.28, 0.34, 0.12, 12), stripes());
    plinth.position.y = 0.86;
    const skirt = new THREE.Mesh(new THREE.BoxGeometry(1.36, 0.12, 1.36), stripes());
    skirt.position.y = 0.06;
    g.add(body, roof, stripe, chimney, plinth, icon, skirt);
    view.spinner = icon;
  }
  g.traverse((o) => {
    if ((o as THREE.Mesh).isMesh && o !== ringMesh) {
      o.castShadow = true;
      o.receiveShadow = true;
    }
  });
  return view;
}

export function updateStructure(v: StructureView, t: number) {
  const s = v.s;
  if (v.owner !== s.owner) {
    v.owner = s.owner;
    const c = teamColor(s.owner);
    for (const m of v.accents) m.emissive.copy(c);
    v.ring.uniforms.uColor.value.copy(c);
    v.dome?.uniforms.uColor.value.copy(c);
  }
  v.ring.uniforms.uProgress.value = s.progress;
  if (s.capSide !== -1) v.ring.uniforms.uCapColor.value.copy(teamColor(s.capSide));
  if (s.kind === 'factory') {
    v.spinner.rotation.y = t * 1.2;
    v.spinner.position.y = 1.25 + Math.sin(t * 2 + s.id) * 0.07;
  } else v.spinner.rotation.y = t * 0.8;
}
