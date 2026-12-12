import { PART_COLORS, ROBOT_CAP } from '../core/config';
import { RES_KINDS, Tile, type ResKind } from '../core/types';
import type { World } from '../sim/world';
import { radio } from '../audio/radio';
import type { Director } from '../sim/director';
import { button, el } from './dom';

/** Top resource bar, toasts and the minimap. */
export class Hud {
  readonly root = el('div');
  private chips = new Map<ResKind, HTMLElement>();
  private last = new Map<ResKind, number>();
  private dayLabel: HTMLElement;
  private dayFill: HTMLElement;
  private units: HTMLElement;
  private toasts = el('div', 'toasts');
  private mini: HTMLCanvasElement;
  private miniBg: HTMLCanvasElement;

  private threat = el('div', 'threat');

  constructor(private w: World, private director: Director, onPause: () => void, onSelectAll: () => void, onMinimap: (x: number, z: number) => void) {
    const bar = el('div', 'topbar glass');
    const day = el('div', 'day');
    this.dayLabel = el('b');
    const db = el('div', 'daybar');
    this.dayFill = el('i');
    db.append(this.dayFill);
    day.append(el('span', '', 'DAY'), this.dayLabel, db);
    const res = el('div', 'res');
    for (const k of RES_KINDS) {
      const color = k === 'general' ? '#ffffff' : PART_COLORS[k as Exclude<ResKind, 'general'>];
      const c = el('div', 'chip' + (k === 'general' ? ' gen' : ''));
      c.title = k;
      c.innerHTML = `<span class="dot" style="background:${color};color:${color}"></span><span class="v">0</span>`;
      this.chips.set(k, c);
      res.append(c);
    }
    this.units = el('div', 'units');
    const music = button('♪', () => {
      radio.setEnabled(!radio.enabled);
      music.classList.toggle('on', radio.enabled);
    }, 'iconbtn on');
    bar.append(day, res, this.threat, this.units, button('⊕ All', onSelectAll, 'iconbtn'), music, button('❚❚', onPause, 'iconbtn'));
    this.root.append(bar, this.toasts);

    const mm = el('div', 'minimap glass');
    this.mini = el('canvas');
    this.mini.width = 240;
    this.mini.height = 240;
    this.miniBg = this.drawBackground();
    const jump = (e: PointerEvent) => {
      const r = this.mini.getBoundingClientRect();
      onMinimap(((e.clientX - r.left) / r.width) * w.map.w, ((e.clientY - r.top) / r.height) * w.map.h);
    };
    this.mini.addEventListener('pointerdown', (e) => {
      this.mini.setPointerCapture(e.pointerId);
      jump(e);
    });
    this.mini.addEventListener('pointermove', (e) => e.buttons && jump(e));
    mm.append(this.mini);
    this.root.append(mm);
  }

  private drawBackground() {
    const m = this.w.map;
    const c = el('canvas');
    c.width = m.w;
    c.height = m.h;
    const g = c.getContext('2d')!;
    const img = g.createImageData(m.w, m.h);
    for (let i = 0; i < m.w * m.h; i++) {
      const t = m.tiles[i];
      const col = t === Tile.Wall ? [96, 52, 30] : t === Tile.Chasm ? [70, 150, 30] : t === Tile.Rough ? [130, 84, 50] : [176, 122, 70];
      img.data.set([...col, 255], i * 4);
    }
    g.putImageData(img, 0, 0);
    return c;
  }

  toast(msg: string, kind: 'good' | 'bad' | '' = '') {
    const t = el('div', 'toast ' + kind, msg);
    this.toasts.append(t);
    while (this.toasts.children.length > 3) this.toasts.firstChild!.remove();
    setTimeout(() => t.remove(), 2700);
  }

  update(view: { x: number; z: number; r: number }, selected: Set<number>) {
    const w = this.w;
    const res = w.res[0];
    for (const k of RES_KINDS) {
      const v = Math.floor(res[k]);
      const c = this.chips.get(k)!;
      if (this.last.get(k) !== v) {
        if ((this.last.get(k) ?? 0) < v) {
          c.classList.remove('bump');
          void c.offsetWidth;
          c.classList.add('bump');
        }
        this.last.set(k, v);
        c.querySelector('.v')!.textContent = String(v);
        c.style.display = k === 'general' || v > 0 ? '' : 'none';
      }
    }
    this.dayLabel.textContent = String(w.day);
    this.dayFill.style.width = `${w.dayProgress() * 100}%`;
    this.units.textContent = `🤖 ${w.aliveCount(0)}/${ROBOT_CAP}`;
    const d = this.director;
    const bars = Math.max(1, Math.round(d.skill * 5));
    const arrow = d.trend > 0 ? '▲' : d.trend < 0 ? '▼' : '';
    const html = `THREAT <b>${'▮'.repeat(bars)}${'▯'.repeat(5 - bars)}</b> ${arrow}`;
    if (this.threat.innerHTML !== html) this.threat.innerHTML = html;
    this.drawMinimap(view, selected);
  }

  private drawMinimap(view: { x: number; z: number; r: number }, selected: Set<number>) {
    const g = this.mini.getContext('2d')!;
    const m = this.w.map;
    const S = this.mini.width / m.w;
    g.imageSmoothingEnabled = false;
    g.drawImage(this.miniBg, 0, 0, this.mini.width, this.mini.height);
    for (const s of this.w.structures) {
      g.fillStyle = s.owner === 0 ? '#35d6ff' : s.owner === 1 ? '#ff5a3c' : '#8a97a8';
      const sz = s.kind === 'base' ? 4 : 2.5;
      g.fillRect((s.tx + 0.5 - sz / 2) * S, (s.ty + 0.5 - sz / 2) * S, sz * S, sz * S);
    }
    for (const r of this.w.robots) {
      if (!r.alive) continue;
      g.fillStyle = selected.has(r.id) ? '#ffffff' : r.side === 0 ? '#9ff0ff' : '#ffb19f';
      g.fillRect(r.x * S - 2, r.z * S - 2, 4, 4);
    }
    g.strokeStyle = 'rgba(255,255,255,0.7)';
    g.lineWidth = 1.5;
    g.strokeRect((view.x - view.r) * S, (view.z - view.r * 0.7) * S, view.r * 2 * S, view.r * 1.4 * S);
  }
}
