import * as THREE from 'three';

export interface TapInfo {
  sx: number;
  sy: number;
  ground: THREE.Vector3 | null;
}

/**
 * RTS camera: one-finger drag pans, two-finger pinch zooms and twists,
 * mouse wheel zooms, a short press without movement is a tap.
 */
export class CameraRig {
  target = new THREE.Vector3();
  dist = 18;
  yaw = Math.PI * 0.25;
  pitch = 0.95;
  private pointers = new Map<number, { x: number; y: number }>();
  private down: { x: number; y: number; t: number; moved: boolean } | null = null;
  private pinch: { d: number; a: number; dist: number; yaw: number } | null = null;
  private ray = new THREE.Raycaster();
  private plane = new THREE.Plane(new THREE.Vector3(0, 1, 0), 0);
  private vel = new THREE.Vector2();
  onTap: (t: TapInfo) => void = () => {};
  private keys = new Set<string>();

  constructor(private cam: THREE.PerspectiveCamera, private el: HTMLElement, private bounds: { w: number; h: number }) {
    el.addEventListener('pointerdown', (e) => this.onDown(e));
    el.addEventListener('pointermove', (e) => this.onMove(e));
    el.addEventListener('pointerup', (e) => this.onUp(e));
    el.addEventListener('pointercancel', (e) => this.onUp(e, true));
    el.addEventListener('wheel', (e) => {
      e.preventDefault();
      this.dist = clamp(this.dist * (1 + e.deltaY * 0.001), 7, 42);
    }, { passive: false });
    // desktop (macOS) keyboard camera
    window.addEventListener('keydown', (e) => this.keys.add(e.key.toLowerCase()));
    window.addEventListener('keyup', (e) => this.keys.delete(e.key.toLowerCase()));
    window.addEventListener('blur', () => this.keys.clear());
    el.addEventListener('contextmenu', (e) => e.preventDefault());
  }

  private keyboard(dt: number) {
    const k = this.keys;
    if (!k.size) return;
    const sp = this.dist * 1.1 * dt;
    let fx = 0;
    let fz = 0;
    if (k.has('w') || k.has('arrowup')) fz -= 1;
    if (k.has('s') || k.has('arrowdown')) fz += 1;
    if (k.has('a') || k.has('arrowleft')) fx -= 1;
    if (k.has('d') || k.has('arrowright')) fx += 1;
    // move relative to the camera's facing
    const sy = Math.sin(this.yaw);
    const cy = Math.cos(this.yaw);
    this.target.x += (fx * cy + fz * sy) * sp;
    this.target.z += (-fx * sy + fz * cy) * sp;
    if (k.has('q')) this.yaw += dt * 1.6;
    if (k.has('e')) this.yaw -= dt * 1.6;
    if (k.has('=') || k.has('+')) this.dist = clamp(this.dist * (1 - dt), 7, 42);
    if (k.has('-')) this.dist = clamp(this.dist * (1 + dt), 7, 42);
    this.clampTarget();
  }

  setBounds(w: number, h: number) {
    this.bounds = { w, h };
  }

  groundAt(sx: number, sy: number): THREE.Vector3 | null {
    const ndc = new THREE.Vector2((sx / window.innerWidth) * 2 - 1, -(sy / window.innerHeight) * 2 + 1);
    this.ray.setFromCamera(ndc, this.cam);
    const p = new THREE.Vector3();
    return this.ray.ray.intersectPlane(this.plane, p) ? p : null;
  }

  private onDown(e: PointerEvent) {
    this.el.setPointerCapture(e.pointerId);
    this.pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
    this.vel.set(0, 0);
    if (this.pointers.size === 1) this.down = { x: e.clientX, y: e.clientY, t: performance.now(), moved: false };
    else {
      if (this.down) this.down.moved = true;
      this.startPinch();
    }
  }

  private startPinch() {
    const [a, b] = [...this.pointers.values()];
    this.pinch = { d: Math.hypot(a.x - b.x, a.y - b.y), a: Math.atan2(b.y - a.y, b.x - a.x), dist: this.dist, yaw: this.yaw };
  }

  private onMove(e: PointerEvent) {
    const prev = this.pointers.get(e.pointerId);
    if (!prev) return;
    const cur = { x: e.clientX, y: e.clientY };
    if (this.pointers.size === 1 && e.pointerType === 'mouse' && (e.buttons & 2)) {
      this.yaw -= (cur.x - prev.x) * 0.006;
      if (this.down) this.down.moved = true;
    } else if (this.pointers.size === 1) {
      if (this.down && Math.hypot(cur.x - this.down.x, cur.y - this.down.y) > 8) this.down.moved = true;
      if (this.down?.moved) {
        const g0 = this.groundAt(prev.x, prev.y);
        const g1 = this.groundAt(cur.x, cur.y);
        if (g0 && g1) {
          this.target.x += g0.x - g1.x;
          this.target.z += g0.z - g1.z;
          this.vel.set(g0.x - g1.x, g0.z - g1.z);
        }
      }
    }
    this.pointers.set(e.pointerId, cur);
    if (this.pointers.size === 2 && this.pinch) {
      const [a, b] = [...this.pointers.values()];
      const d = Math.hypot(a.x - b.x, a.y - b.y);
      const ang = Math.atan2(b.y - a.y, b.x - a.x);
      this.dist = clamp(this.pinch.dist * (this.pinch.d / Math.max(10, d)), 7, 42);
      this.yaw = this.pinch.yaw - (ang - this.pinch.a);
    }
    this.clampTarget();
  }

  private onUp(e: PointerEvent, cancel = false) {
    this.pointers.delete(e.pointerId);
    if (this.pointers.size === 1) {
      this.pinch = null;
      this.down = null; // finishing a pinch never taps
    }
    if (this.pointers.size === 0) {
      const d = this.down;
      this.down = null;
      this.pinch = null;
      if (!cancel && d && !d.moved && performance.now() - d.t < 450) {
        this.onTap({ sx: e.clientX, sy: e.clientY, ground: this.groundAt(e.clientX, e.clientY) });
      }
    }
  }

  private clampTarget() {
    this.target.x = clamp(this.target.x, 0, this.bounds.w);
    this.target.z = clamp(this.target.z, 0, this.bounds.h);
  }

  update(dt: number, shake: number) {
    this.keyboard(dt);
    if (this.pointers.size === 0 && this.vel.lengthSq() > 1e-5) {
      this.target.x += this.vel.x;
      this.target.z += this.vel.y;
      this.vel.multiplyScalar(Math.pow(0.002, dt));
      this.clampTarget();
    }
    const h = Math.sin(this.pitch) * this.dist;
    const r = Math.cos(this.pitch) * this.dist;
    this.cam.position.set(this.target.x + Math.sin(this.yaw) * r, h, this.target.z + Math.cos(this.yaw) * r);
    if (shake > 0) this.cam.position.add(new THREE.Vector3((Math.random() - 0.5) * shake, (Math.random() - 0.5) * shake, (Math.random() - 0.5) * shake));
    this.cam.lookAt(this.target);
  }

  /** Screen position of a world point (css px), or null if behind camera. */
  project(x: number, y: number, z: number): { x: number; y: number } | null {
    const v = new THREE.Vector3(x, y, z).project(this.cam);
    if (v.z > 1) return null;
    return { x: (v.x * 0.5 + 0.5) * window.innerWidth, y: (-v.y * 0.5 + 0.5) * window.innerHeight };
  }
}

const clamp = (v: number, a: number, b: number) => Math.max(a, Math.min(b, v));
