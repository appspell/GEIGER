import * as THREE from 'three';
import type { Projectile, WeaponKind } from '../core/types';

const MAX_P = 2500;

/** GPU point-sprite particle system (additive, soft round sprites). */
class Particles {
  readonly points: THREE.Points;
  private pos = new Float32Array(MAX_P * 3);
  private col = new Float32Array(MAX_P * 3);
  private size = new Float32Array(MAX_P);
  private alpha = new Float32Array(MAX_P);
  private vel = new Float32Array(MAX_P * 3);
  private life = new Float32Array(MAX_P);
  private maxLife = new Float32Array(MAX_P);
  private grav = new Float32Array(MAX_P);
  private base = new Float32Array(MAX_P);
  private head = 0;
  private geo = new THREE.BufferGeometry();

  constructor(pixelRatio: number, soft = false) {
    this.geo.setAttribute('position', new THREE.BufferAttribute(this.pos, 3).setUsage(THREE.DynamicDrawUsage));
    this.geo.setAttribute('aColor', new THREE.BufferAttribute(this.col, 3).setUsage(THREE.DynamicDrawUsage));
    this.geo.setAttribute('aSize', new THREE.BufferAttribute(this.size, 1).setUsage(THREE.DynamicDrawUsage));
    this.geo.setAttribute('aAlpha', new THREE.BufferAttribute(this.alpha, 1).setUsage(THREE.DynamicDrawUsage));
    const mat = new THREE.ShaderMaterial({
      transparent: true, depthWrite: false, blending: soft ? THREE.NormalBlending : THREE.AdditiveBlending,
      uniforms: { uScale: { value: 420 * pixelRatio }, uSoft: { value: soft ? 1 : 0 } },
      vertexShader: `attribute vec3 aColor; attribute float aSize; attribute float aAlpha; uniform float uScale;
        varying vec3 vC; varying float vA;
        void main(){ vC = aColor; vA = aAlpha; vec4 mv = modelViewMatrix * vec4(position,1.0);
          gl_PointSize = aSize * uScale / -mv.z; gl_Position = projectionMatrix * mv; }`,
      fragmentShader: `uniform float uSoft; varying vec3 vC; varying float vA;
        void main(){ vec2 p = gl_PointCoord * 2.0 - 1.0; float d = dot(p,p); if (d > 1.0) discard;
          float f = exp(-d * 3.0);
          gl_FragColor = uSoft > 0.5 ? vec4(vC, f * vA * 0.45) : vec4(vC * f * vA * 2.2, 1.0); }`,
    });
    this.points = new THREE.Points(this.geo, mat);
    this.points.frustumCulled = false;
  }

  emit(p: THREE.Vector3, v: THREE.Vector3, color: THREE.Color, size: number, life: number, grav = 0) {
    const i = this.head;
    this.head = (this.head + 1) % MAX_P;
    this.pos.set([p.x, p.y, p.z], i * 3);
    this.vel.set([v.x, v.y, v.z], i * 3);
    this.col.set([color.r, color.g, color.b], i * 3);
    this.base[i] = size;
    this.life[i] = life;
    this.maxLife[i] = life;
    this.grav[i] = grav;
  }

  update(dt: number) {
    for (let i = 0; i < MAX_P; i++) {
      if (this.life[i] <= 0) {
        this.alpha[i] = 0;
        this.size[i] = 0;
        continue;
      }
      this.life[i] -= dt;
      const k = Math.max(0, this.life[i] / this.maxLife[i]);
      const j = i * 3;
      this.vel[j + 1] -= this.grav[i] * dt;
      this.vel[j] *= 1 - 1.5 * dt;
      this.vel[j + 2] *= 1 - 1.5 * dt;
      this.pos[j] += this.vel[j] * dt;
      this.pos[j + 1] = Math.max(0.02, this.pos[j + 1] + this.vel[j + 1] * dt);
      this.pos[j + 2] += this.vel[j + 2] * dt;
      this.alpha[i] = k;
      this.size[i] = this.base[i] * (0.4 + 0.6 * k);
    }
    for (const a of ['position', 'aColor', 'aSize', 'aAlpha']) (this.geo.attributes[a] as THREE.BufferAttribute).needsUpdate = true;
  }
}

const WCOL: Record<WeaponKind, THREE.Color> = {
  cannon: new THREE.Color(1.0, 0.85, 0.4),
  rocket: new THREE.Color(1.0, 0.5, 0.2),
  laser: new THREE.Color(1.0, 0.3, 0.85),
};

interface Beam { mesh: THREE.Mesh; t: number }
interface Wave { mesh: THREE.Mesh; t: number; r: number }

export class Fx {
  readonly root = new THREE.Group();
  private parts: Particles;
  private smokeParts: Particles;
  private bolts: THREE.Mesh[] = [];
  private beams: Beam[] = [];
  private waves: Wave[] = [];
  private tmp = new THREE.Vector3();
  private v = new THREE.Vector3();
  shake = 0;

  constructor(pixelRatio: number) {
    this.parts = new Particles(pixelRatio);
    this.smokeParts = new Particles(pixelRatio, true);
    this.root.add(this.parts.points, this.smokeParts.points);
  }

  private rand(s: number) {
    return this.v.set((Math.random() - 0.5) * s, Math.random() * s, (Math.random() - 0.5) * s);
  }

  muzzle(x: number, y: number, z: number, w: WeaponKind) {
    for (let i = 0; i < 4; i++) this.parts.emit(this.tmp.set(x, y, z), this.rand(1.5), WCOL[w], 0.18, 0.15);
  }

  impact(x: number, z: number, w: WeaponKind, hit: boolean) {
    const n = w === 'rocket' ? 18 : 8;
    for (let i = 0; i < n; i++) this.parts.emit(this.tmp.set(x, 0.3, z), this.rand(w === 'rocket' ? 4 : 2.5), WCOL[w], w === 'rocket' ? 0.35 : 0.2, 0.4, 6);
    if (!hit) for (let i = 0; i < 4; i++) this.parts.emit(this.tmp.set(x, 0.1, z), this.rand(1), new THREE.Color(0.35, 0.3, 0.25), 0.3, 0.7, 2);
  }

  explosion(x: number, z: number, team: THREE.Color) {
    for (let i = 0; i < 40; i++) this.parts.emit(this.tmp.set(x, 0.4, z), this.rand(5), new THREE.Color(1, 0.55 + Math.random() * 0.3, 0.2), 0.45, 0.8, 5);
    for (let i = 0; i < 16; i++) this.parts.emit(this.tmp.set(x, 0.4, z), this.rand(3), team, 0.3, 1.0, 3);
    this.wave(x, z, 1.4, new THREE.Color(1, 0.6, 0.3));
    this.shake = Math.max(this.shake, 0.15);
  }

  blast(x: number, z: number, r: number) {
    for (let i = 0; i < 160; i++) this.parts.emit(this.tmp.set(x, 0.5, z), this.rand(r * 3.5), new THREE.Color(0.5 + Math.random() * 0.5, 1, 1), 0.8, 1.6, 2);
    this.wave(x, z, r * 1.2, new THREE.Color(0.5, 1, 1));
    this.wave(x, z, r * 0.7, new THREE.Color(1, 1, 1));
    this.shake = 0.7;
  }

  spawn(x: number, z: number, team: THREE.Color) {
    for (let i = 0; i < 24; i++) this.parts.emit(this.tmp.set(x + (Math.random() - 0.5) * 0.6, 0.05, z + (Math.random() - 0.5) * 0.6), this.v.set(0, 2 + Math.random() * 2, 0), team, 0.22, 0.6);
  }

  captured(x: number, z: number, team: THREE.Color) {
    this.wave(x, z, 3, team);
    for (let i = 0; i < 40; i++) {
      const a = (i / 40) * Math.PI * 2;
      this.parts.emit(this.tmp.set(x + Math.cos(a) * 2, 0.1, z + Math.sin(a) * 2), this.v.set(0, 3, 0), team, 0.3, 0.9);
    }
  }

  smoke(x: number, y: number, z: number) {
    const g = 0.28 + Math.random() * 0.12;
    this.smokeParts.emit(this.tmp.set(x, y, z), this.v.set((Math.random() - 0.3) * 0.3 + 0.15, 0.45 + Math.random() * 0.3, (Math.random() - 0.5) * 0.3), new THREE.Color(g, g, g * 1.02), 0.55, 3.2, -0.04);
  }

  dust(x: number, z: number, c: THREE.Color) {
    this.parts.emit(this.tmp.set(x, 0.05, z), this.rand(0.4), c, 0.25, 0.5);
  }

  beam(x: number, y: number, z: number, tx: number, ty: number, tz: number, color: THREE.Color) {
    const len = Math.hypot(tx - x, ty - y, tz - z);
    const geo = new THREE.CylinderGeometry(0.03, 0.03, len, 6, 1, true).rotateX(Math.PI / 2).translate(0, 0, len / 2);
    const m = new THREE.Mesh(geo, new THREE.MeshBasicMaterial({ color: color.clone().multiplyScalar(3), transparent: true, blending: THREE.AdditiveBlending, depthWrite: false }));
    m.position.set(x, y, z);
    m.lookAt(tx, ty, tz);
    this.root.add(m);
    this.beams.push({ mesh: m, t: 0.18 });
  }

  private wave(x: number, z: number, r: number, c: THREE.Color) {
    const m = new THREE.Mesh(
      new THREE.RingGeometry(0.85, 1, 48).rotateX(-Math.PI / 2),
      new THREE.MeshBasicMaterial({ color: c.clone().multiplyScalar(2.5), transparent: true, blending: THREE.AdditiveBlending, depthWrite: false }),
    );
    m.position.set(x, 0.08, z);
    this.root.add(m);
    this.waves.push({ mesh: m, t: 0, r });
  }

  /** Draw in-flight projectiles (pooled meshes). */
  syncProjectiles(ps: Projectile[], alpha: number, groundY: (x: number, z: number) => number) {
    while (this.bolts.length < ps.length) {
      const m = new THREE.Mesh(new THREE.SphereGeometry(0.06, 8, 6).scale(2.6, 1, 1), new THREE.MeshBasicMaterial({ color: 0xffffff }));
      this.root.add(m);
      this.bolts.push(m);
    }
    this.bolts.forEach((b, i) => {
      const p = ps[i];
      b.visible = !!p;
      if (!p) return;
      const k = Math.min(1, (p.t + alpha / 30) / p.dur);
      const x = p.sx + (p.tx - p.sx) * k;
      const z = p.sz + (p.tz - p.sz) * k;
      const arc = p.weapon === 'rocket' ? Math.sin(k * Math.PI) * 0.8 : 0;
      b.position.set(x, groundY(x, z) + 0.6 + arc, z);
      b.rotation.set(0, -Math.atan2(p.tz - p.sz, p.tx - p.sx), 0);
      (b.material as THREE.MeshBasicMaterial).color.copy(WCOL[p.weapon]).multiplyScalar(4);
      if (p.weapon === 'rocket') this.parts.emit(this.tmp.copy(b.position), this.rand(0.3), new THREE.Color(1, 0.6, 0.3), 0.2, 0.35);
    });
  }

  update(dt: number) {
    this.parts.update(dt);
    this.smokeParts.update(dt);
    this.beams = this.beams.filter((b) => {
      b.t -= dt;
      (b.mesh.material as THREE.MeshBasicMaterial).opacity = Math.max(0, b.t / 0.18);
      if (b.t > 0) return true;
      this.root.remove(b.mesh);
      b.mesh.geometry.dispose();
      (b.mesh.material as THREE.Material).dispose();
      return false;
    });
    this.waves = this.waves.filter((w) => {
      w.t += dt;
      const k = w.t / 0.6;
      w.mesh.scale.setScalar(0.2 + k * w.r);
      (w.mesh.material as THREE.MeshBasicMaterial).opacity = Math.max(0, 1 - k);
      if (k < 1) return true;
      this.root.remove(w.mesh);
      w.mesh.geometry.dispose();
      (w.mesh.material as THREE.Material).dispose();
      return false;
    });
    this.shake = Math.max(0, this.shake - dt * 1.5);
  }
}

export { WCOL };
