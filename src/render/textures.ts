import * as THREE from 'three';

// Procedural canvas textures for the scrap-built wasteland look.

const cache = new Map<string, THREE.CanvasTexture>();

function make(key: string, w: number, h: number, draw: (g: CanvasRenderingContext2D) => void, repeat: [number, number] = [1, 1]) {
  let t = cache.get(key);
  if (t) return t;
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  draw(c.getContext('2d')!);
  t = new THREE.CanvasTexture(c);
  t.wrapS = t.wrapT = THREE.RepeatWrapping;
  t.repeat.set(...repeat);
  t.colorSpace = THREE.SRGBColorSpace;
  cache.set(key, t);
  return t;
}

function grime(g: CanvasRenderingContext2D, w: number, h: number, n: number, colors: string[]) {
  for (let i = 0; i < n; i++) {
    g.fillStyle = colors[i % colors.length];
    g.globalAlpha = 0.05 + Math.random() * 0.2;
    const r = 2 + Math.random() * 14;
    g.beginPath();
    g.arc(Math.random() * w, Math.random() * h, r, 0, Math.PI * 2);
    g.fill();
  }
  g.globalAlpha = 1;
}

/** Corrugated, rust-streaked sheet metal. */
export const corrugated = () =>
  make('corr', 128, 128, (g) => {
    g.fillStyle = '#7d6a58';
    g.fillRect(0, 0, 128, 128);
    for (let x = 0; x < 128; x += 8) {
      const grd = g.createLinearGradient(x, 0, x + 8, 0);
      grd.addColorStop(0, 'rgba(0,0,0,0.25)');
      grd.addColorStop(0.5, 'rgba(255,255,255,0.12)');
      grd.addColorStop(1, 'rgba(0,0,0,0.25)');
      g.fillStyle = grd;
      g.fillRect(x, 0, 8, 128);
    }
    grime(g, 128, 128, 70, ['#8a3e14', '#a5521c', '#3b2a1e']);
    for (let i = 0; i < 14; i++) {
      g.fillStyle = 'rgba(120,50,15,0.35)';
      g.fillRect(Math.random() * 128, Math.random() * 40, 2, 30 + Math.random() * 60);
    }
  });

/** Yellow/black hazard stripes, worn. */
export const hazard = () =>
  make('haz', 128, 32, (g) => {
    g.fillStyle = '#e0b021';
    g.fillRect(0, 0, 128, 32);
    g.fillStyle = '#1b1712';
    for (let x = -32; x < 160; x += 24) {
      g.beginPath();
      g.moveTo(x, 32);
      g.lineTo(x + 12, 32);
      g.lineTo(x + 28, 0);
      g.lineTo(x + 16, 0);
      g.fill();
    }
    grime(g, 128, 32, 40, ['#3b2a1e', '#6b4a2a']);
  }, [4, 1]);

/** Weathered concrete slab with seams. */
export const concrete = () =>
  make('conc', 128, 128, (g) => {
    g.fillStyle = '#9c8a74';
    g.fillRect(0, 0, 128, 128);
    grime(g, 128, 128, 120, ['#6e5e4c', '#b5a48c', '#5a4636']);
    g.strokeStyle = 'rgba(40,30,20,0.6)';
    g.lineWidth = 2;
    g.strokeRect(1, 1, 126, 126);
    g.beginPath();
    g.moveTo(64, 0);
    g.lineTo(64, 128);
    g.stroke();
  });
