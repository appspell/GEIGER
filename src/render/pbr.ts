import * as THREE from 'three';

// Procedural PBR texture sets: weathered paint with rust, chips, scratches,
// grime, panel lines and stencils. Albedo + roughness + a normal map derived
// from a height field, so lighting picks up dents and seams.

const SIZE = 256;
const cache = new Map<string, THREE.MeshStandardMaterial>();

function cv() {
  const c = document.createElement('canvas');
  c.width = c.height = SIZE;
  return [c, c.getContext('2d')!] as const;
}

/** Seeded RNG so every material variant looks identical on every device. */
function rng(seed: number) {
  let s = seed >>> 0 || 1;
  return () => ((s = (s * 1664525 + 1013904223) >>> 0) / 4294967296);
}

function heightToNormal(h: HTMLCanvasElement, strength: number): HTMLCanvasElement {
  const src = h.getContext('2d')!.getImageData(0, 0, SIZE, SIZE).data;
  const [c, g] = cv();
  const out = g.createImageData(SIZE, SIZE);
  const H = (x: number, y: number) => src[(((y + SIZE) % SIZE) * SIZE + ((x + SIZE) % SIZE)) * 4] / 255;
  for (let y = 0; y < SIZE; y++)
    for (let x = 0; x < SIZE; x++) {
      const dx = (H(x + 1, y) - H(x - 1, y)) * strength;
      const dy = (H(x, y + 1) - H(x, y - 1)) * strength;
      const len = Math.hypot(dx, dy, 1);
      const i = (y * SIZE + x) * 4;
      out.data[i] = (-dx / len * 0.5 + 0.5) * 255;
      out.data[i + 1] = (dy / len * 0.5 + 0.5) * 255;
      out.data[i + 2] = (1 / len * 0.5 + 0.5) * 255;
      out.data[i + 3] = 255;
    }
  g.putImageData(out, 0, 0);
  return c;
}

export interface WearOptions {
  rust?: number; // 0..1 amount of rust
  panels?: number; // panel line grid count (0 = none)
  stencil?: string;
  stripes?: boolean; // hazard stripe band
  corrugated?: boolean;
  metalness?: number;
  seed?: number;
}

/** Worn painted metal material (cached by key). */
export function wornPaint(key: string, paint: string, o: WearOptions = {}): THREE.MeshStandardMaterial {
  const k = key + paint + JSON.stringify(o);
  const hit = cache.get(k);
  if (hit) return hit;
  const r = rng(o.seed ?? k.length * 7919 + paint.charCodeAt(1));
  const [ac, a] = cv(); // albedo
  const [rc, ro] = cv(); // roughness
  const [hc, h] = cv(); // height
  a.fillStyle = paint;
  a.fillRect(0, 0, SIZE, SIZE);
  ro.fillStyle = '#8a8a8a';
  ro.fillRect(0, 0, SIZE, SIZE);
  h.fillStyle = '#808080';
  h.fillRect(0, 0, SIZE, SIZE);
  const blob = (g: CanvasRenderingContext2D, x: number, y: number, rad: number, col: string, alpha: number) => {
    const grd = g.createRadialGradient(x, y, 0, x, y, rad);
    grd.addColorStop(0, col);
    grd.addColorStop(1, 'rgba(0,0,0,0)');
    g.globalAlpha = alpha;
    g.fillStyle = grd;
    g.fillRect(x - rad, y - rad, rad * 2, rad * 2);
    g.globalAlpha = 1;
  };
  // paint variation and sun-bleaching
  for (let i = 0; i < 60; i++) blob(a, r() * SIZE, r() * SIZE, 10 + r() * 40, r() < 0.5 ? '#ffffff' : '#000000', 0.05);
  if (o.corrugated) {
    for (let x = 0; x < SIZE; x += 16) {
      const grd = h.createLinearGradient(x, 0, x + 16, 0);
      grd.addColorStop(0, '#404040');
      grd.addColorStop(0.5, '#c0c0c0');
      grd.addColorStop(1, '#404040');
      h.fillStyle = grd;
      h.fillRect(x, 0, 16, SIZE);
    }
  }
  if (o.panels) {
    const step = SIZE / o.panels;
    a.strokeStyle = 'rgba(20,14,10,0.55)';
    h.strokeStyle = '#303030';
    a.lineWidth = h.lineWidth = 2;
    for (let i = 1; i < o.panels; i++) {
      for (const g of [a, h]) {
        g.beginPath();
        g.moveTo(i * step, 0);
        g.lineTo(i * step, SIZE);
        g.moveTo(0, i * step + (r() - 0.5) * 6);
        g.lineTo(SIZE, i * step);
        g.stroke();
      }
    }
    // rivets along seams
    for (let i = 0; i <= o.panels; i++)
      for (let j = 0; j < 12; j++) {
        const x = i * step;
        const y = (j + 0.5) * (SIZE / 12);
        blob(h, x + 4, y, 3, '#ffffff', 0.9);
        blob(a, x + 4, y, 2.5, '#000000', 0.35);
      }
  }
  if (o.stripes) {
    a.save();
    a.beginPath();
    a.rect(0, SIZE * 0.78, SIZE, SIZE * 0.14);
    a.clip();
    a.fillStyle = '#d9a91f';
    a.fillRect(0, SIZE * 0.78, SIZE, SIZE * 0.14);
    a.fillStyle = '#1a1510';
    for (let x = -40; x < SIZE + 40; x += 28) {
      a.beginPath();
      a.moveTo(x, SIZE * 0.92);
      a.lineTo(x + 14, SIZE * 0.92);
      a.lineTo(x + 34, SIZE * 0.78);
      a.lineTo(x + 20, SIZE * 0.78);
      a.fill();
    }
    a.restore();
  }
  if (o.stencil) {
    a.font = `bold ${SIZE * 0.16}px "Courier New", monospace`;
    a.fillStyle = 'rgba(235,225,200,0.75)';
    a.textAlign = 'center';
    a.fillText(o.stencil, SIZE * 0.5, SIZE * 0.42);
  }
  // rust patches with pitted surface
  const rust = o.rust ?? 0.4;
  for (let i = 0; i < 40 * rust; i++) {
    const x = r() * SIZE;
    const y = r() * SIZE;
    const rad = 6 + r() * 34 * rust;
    blob(a, x, y, rad, r() < 0.5 ? '#6b3414' : '#8f4f1f', 0.75);
    blob(ro, x, y, rad, '#ffffff', 0.8);
    for (let p = 0; p < 14; p++) blob(h, x + (r() - 0.5) * rad, y + (r() - 0.5) * rad, 1.5 + r() * 2.5, r() < 0.5 ? '#ffffff' : '#000000', 0.6);
  }
  // rust streaks running down from seams
  for (let i = 0; i < 18 * rust; i++) {
    const x = r() * SIZE;
    const y = r() * SIZE * 0.5;
    const grd = a.createLinearGradient(x, y, x, y + 60 + r() * 80);
    grd.addColorStop(0, 'rgba(110,50,15,0.55)');
    grd.addColorStop(1, 'rgba(110,50,15,0)');
    a.fillStyle = grd;
    a.fillRect(x, y, 2 + r() * 3, 140);
  }
  // chipped paint exposing bare steel, and fine scratches
  for (let i = 0; i < 26; i++) {
    const x = r() * SIZE;
    const y = r() * SIZE;
    const rad = 1.5 + r() * 5;
    blob(a, x, y, rad, '#a8a298', 0.9);
    blob(ro, x, y, rad, '#202020', 0.9);
    blob(h, x, y, rad, '#000000', 0.5);
  }
  a.lineWidth = ro.lineWidth = h.lineWidth = 1;
  for (let i = 0; i < 50; i++) {
    const x = r() * SIZE;
    const y = r() * SIZE;
    const ang = r() * Math.PI;
    const len = 6 + r() * 28;
    a.strokeStyle = 'rgba(190,185,175,0.35)';
    ro.strokeStyle = 'rgba(30,30,30,0.6)';
    h.strokeStyle = 'rgba(40,40,40,0.7)';
    for (const g of [a, ro, h]) {
      g.beginPath();
      g.moveTo(x, y);
      g.lineTo(x + Math.cos(ang) * len, y + Math.sin(ang) * len);
      g.stroke();
    }
  }
  // dust and grime collecting towards the bottom
  const grime = a.createLinearGradient(0, SIZE * 0.55, 0, SIZE);
  grime.addColorStop(0, 'rgba(90,65,40,0)');
  grime.addColorStop(1, 'rgba(90,65,40,0.55)');
  a.fillStyle = grime;
  a.fillRect(0, 0, SIZE, SIZE);

  const tex = (c: HTMLCanvasElement, srgb: boolean) => {
    const t = new THREE.CanvasTexture(c);
    t.wrapS = t.wrapT = THREE.RepeatWrapping;
    t.anisotropy = 4;
    if (srgb) t.colorSpace = THREE.SRGBColorSpace;
    return t;
  };
  const m = new THREE.MeshStandardMaterial({
    map: tex(ac, true),
    roughnessMap: tex(rc, false),
    normalMap: tex(heightToNormal(hc, 3.5), false),
    roughness: 1,
    metalness: o.metalness ?? 0.55,
  });
  m.normalScale.set(0.9, 0.9);
  cache.set(k, m);
  return m;
}

/** Tileable wind-rippled sand normal map for the terrain. */
export function sandNormal(): THREE.Texture {
  const [hc, h] = cv();
  const img = h.createImageData(SIZE, SIZE);
  const r = rng(99);
  for (let y = 0; y < SIZE; y++)
    for (let x = 0; x < SIZE; x++) {
      const u = (x / SIZE) * Math.PI * 2;
      const v = (y / SIZE) * Math.PI * 2;
      const ripple = Math.sin(u * 6 + Math.sin(v * 2) * 1.5) * 0.5 + Math.sin(u * 13 + v * 3) * 0.15;
      const val = 128 + ripple * 50 + (r() - 0.5) * 40;
      const i = (y * SIZE + x) * 4;
      img.data[i] = img.data[i + 1] = img.data[i + 2] = val;
      img.data[i + 3] = 255;
    }
  h.putImageData(img, 0, 0);
  const t = new THREE.CanvasTexture(heightToNormal(hc, 2.2));
  t.wrapS = t.wrapT = THREE.RepeatWrapping;
  return t;
}
