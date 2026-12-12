import { PART_LABELS, TICK, designName } from './core/config';
import type { Robot, SimEvent, Structure } from './core/types';
import { radio } from './audio/radio';
import { drawFactions, FACTIONS } from './core/factions';
import { generateMap } from './map/generate';
import { nearestPassable } from './map/grid';
import type { CameraRig, TapInfo } from './render/cameraRig';
import type { Stage } from './render/stage';
import { WorldView } from './render/worldView';
import { Commander } from './sim/ai';
import { World } from './sim/world';
import { Hud } from './ui/hud';
import type { StartOptions } from './ui/menus';
import { guardClicks } from './ui/dom';
import { BuildPanel, ORDER_LABEL } from './ui/buildPanel';
import { OrderPanel, infoPanel } from './ui/panels';


/** One match: simulation + AI + view + HUD, driven by the main loop. */
export class Game {
  readonly world: World;
  private ai: Commander;
  private view: WorldView;
  private hud: Hud;
  private acc = 0;
  private panel: { root: HTMLElement; refresh?: () => boolean | void; dispose?: () => void } | null = null;
  private panelT = 0;
  private alertT = 0;
  private hintT = 0;
  paused = false;
  onEnd: (win: boolean, stats: string) => void = () => {};
  onPause: () => void = () => {};

  constructor(readonly opts: StartOptions, private stage: Stage, private rig: CameraRig, private ui: HTMLElement) {
    const map = generateMap(opts.seed);
    this.world = new World(map, opts.seed);
    this.world.factions = drawFactions(Math.random);
    this.ai = new Commander(this.world, 1, opts.level);
    rig.setBounds(map.w, map.h);
    this.view = new WorldView(this.world, stage, rig);
    const home = map.structures.find((s) => s.home === 0)!;
    rig.target.set(home.tx + 2.5, 0, home.ty - 2.5);
    rig.yaw = -Math.PI / 4;
    rig.dist = 22;
    rig.onTap = (t) => this.tap(t);
    this.hud = new Hud(this.world, this.ai.director, () => this.onPause(), () => this.selectAll(), (x, z) => rig.target.set(x, 0, z));
    ui.append(this.hud.root);
    const [me, foe] = this.world.factions.map((f) => FACTIONS[f]);
    this.hud.toast(`You command the ${me.name}. ${me.motto}`, 'good');
    setTimeout(() => this.hud.toast(`Enemy: ${foe.name}`, 'bad'), 1800);
    setTimeout(() => this.hud.toast('Tap your base to build your first robot', 'good'), 3600);
  }

  dispose() {
    this.view.dispose();
    this.hud.root.remove();
    this.closePanel();
    this.rig.onTap = () => {};
  }

  frame(dt: number) {
    if (!this.paused && this.world.winner === -1) {
      this.acc += Math.min(dt, 0.1);
      while (this.acc >= TICK) {
        this.ai.update(TICK);
        this.world.step();
        this.acc -= TICK;
      }
      this.handleEvents(this.world.events);
      this.view.handleEvents(this.world.events);
      this.world.events.length = 0;
      this.alertT -= dt;
      this.checkAlerts();
      if (this.world.winner !== -1) setTimeout(() => this.finish(), 1200);
    }
    const alpha = this.paused ? 1 : this.acc / TICK;
    this.view.update(alpha, this.paused ? 0 : dt);
    this.rig.update(dt, this.view.fx.shake * 0.4);
    this.hud.update({ x: this.rig.target.x, z: this.rig.target.z, r: this.rig.dist * 0.55 }, this.view.selected);
    this.panelT -= dt;
    if (this.panel?.refresh && this.panelT <= 0) {
      this.panelT = 0.2;
      if (this.panel.refresh() === false) this.closePanel();
    }
    this.stage.render(this.view.clock, this.view.fx.shake);
  }

  private finish() {
    const w = this.world;
    const mins = Math.floor(w.time / 60);
    const secs = Math.floor(w.time % 60).toString().padStart(2, '0');
    this.onEnd(w.winner === 0, `Day ${w.day} · ${mins}:${secs} · built ${w.stats.built[0]} · lost ${w.stats.lost[0]} · destroyed ${w.stats.lost[1]}`);
  }

  /** 0..1 loudness by distance from the camera focus. */
  private near(x: number, z: number) {
    const d = Math.hypot(x - this.rig.target.x, z - this.rig.target.z);
    return Math.max(0, 1 - d / (this.rig.dist * 1.1));
  }

  private handleEvents(evs: SimEvent[]) {
    let shots = 0;
    for (const e of evs) {
      if (e.type === 'shot' && shots++ < 3) radio.shot(e.weapon, this.near(e.x, e.z));
      else if (e.type === 'death') radio.boom(this.near(e.x, e.z));
      else if (e.type === 'blast') radio.boom(Math.max(0.5, this.near(e.x, e.z)), true);
      else if (e.type === 'built' && e.side === 0) radio.ui();
      if (e.type !== 'capture') continue;
      if (e.owner === 0 || e.prev === 0) radio.chime(e.owner === 0);
      const s = this.world.structure(e.id)!;
      const name = s.kind === 'base' ? 'Base' : `${PART_LABELS[s.ftype!]} factory`;
      if (e.owner === 0) this.hud.toast(`${name} captured`, 'good');
      else if (e.prev === 0) this.hud.toast(`${name} lost`, 'bad');
    }
  }

  private checkAlerts() {
    const w = this.world;
    // a stuck newcomer gets pointed at their base
    this.hintT -= 1 / 60;
    if (this.ai.director.stuck && this.hintT <= 0 && w.basesOf(0).length) {
      this.hintT = 25;
      const b = w.basesOf(0)[0];
      this.rig.target.set(b.tx + 0.5, 0, b.ty + 0.5);
      this.hud.toast('Tip: tap your glowing base to build a robot', 'good');
    }
    if (this.alertT > 0) return;
    for (const b of w.basesOf(0)) {
      if (w.robots.some((r) => r.alive && r.side === 1 && Math.hypot(r.x - b.tx - 0.5, r.z - b.ty - 0.5) < 6)) {
        this.hud.toast('⚠ Base under attack!', 'bad');
        this.alertT = 12;
        return;
      }
    }
  }

  private setPanel(p: { root: HTMLElement; refresh?: () => boolean | void; dispose?: () => void } | null) {
    this.panel?.dispose?.();
    this.panel?.root.remove();
    this.panel = p;
    if (!p) return;
    // touches inside a panel must never reach the battlefield underneath
    for (const ev of ['pointerdown', 'pointerup', 'click', 'touchend'] as const) p.root.addEventListener(ev, (e) => e.stopPropagation());
    this.ui.append(p.root);
  }

  private closePanel() {
    this.setPanel(null);
    this.view.selected.clear();
    this.view.selectedStructure = -1;
  }

  private select(ids: number[]) {
    this.view.selected = new Set(ids);
    this.view.selectedStructure = -1;
    this.setPanel(ids.length ? new OrderPanel(this.world, this.view.selected, () => this.closePanel()) : null);
  }

  private selectAll() {
    const ids = this.world.robots.filter((r) => r.alive && r.side === 0).map((r) => r.id);
    if (!ids.length) return this.hud.toast('No robots yet');
    this.select(ids);
  }

  private openStructure(s: Structure) {
    this.view.selected.clear();
    this.view.selectedStructure = s.id;
    if (s.kind === 'base' && s.owner === 0) {
      const p = new BuildPanel(this.world, s, (r) => this.hud.toast(`${designName(r.design)} deployed`, 'good'), () => this.closePanel(), (m, k) => this.hud.toast(m, k));
      this.setPanel(p);
      return;
    }
    const owner = s.owner === 0 ? 'Yours' : s.owner === 1 ? 'Enemy' : 'Neutral';
    const what = s.kind === 'base' ? 'Command base · builds robots, +3 credits/day, defence turret' : `${PART_LABELS[s.ftype!]} factory · +1 credit and +2 ${PART_LABELS[s.ftype!].toLowerCase()} per day`;
    this.setPanel({ root: infoPanel(`${owner} ${s.kind}`, `${what}. Select robots and tap it to capture.`, () => this.closePanel()) });
  }

  private tap(t: TapInfo) {
    if (this.paused || this.world.winner !== -1) return;
    guardClicks();
    const hit = this.view.pick(t.sx, t.sy, t.ground);
    const sel = [...this.view.selected].map((id) => this.world.robot(id)).filter((r): r is Robot => !!r);
    if (hit.robot) {
      const r = hit.robot;
      if (r.side === 0) return this.select([r.id]);
      if (sel.length) {
        for (const s of sel) this.world.setOrder(s, { kind: 'hunt', targetId: r.id });
        this.view.showMarker(r.x, r.z);
        this.hud.toast(`${ORDER_LABEL.hunt} target`);
        return;
      }
      return this.setPanel({ root: infoPanel('Enemy robot', `${designName(r.design)} · HP ${Math.ceil(r.hp)}/${r.maxHp}`, () => this.closePanel()) });
    }
    if (hit.structure) {
      const s = hit.structure;
      if (sel.length && s.owner !== 0) {
        for (const r of sel) this.world.setOrder(r, { kind: 'capture', targetId: s.id });
        this.view.showMarker(s.tx + 0.5, s.ty + 0.5);
        return;
      }
      if (sel.length && s.owner === 0 && s.kind !== 'base') {
        for (const r of sel) this.world.setOrder(r, { kind: 'guard', x: s.tx + 0.5, z: s.ty + 0.5 });
        this.view.showMarker(s.tx + 0.5, s.ty + 0.5);
        return;
      }
      return this.openStructure(s);
    }
    if (t.ground && sel.length) {
      this.view.showMarker(t.ground.x, t.ground.z);
      sel.forEach((r, i) => {
        const a = i * 2.4;
        const off = i === 0 ? 0 : 0.8 + i * 0.12;
        const gx = t.ground!.x + Math.cos(a) * off;
        const gz = t.ground!.z + Math.sin(a) * off;
        const p = nearestPassable(this.world.map, Math.floor(gx), Math.floor(gz), r.design.chassis, 3);
        if (p) this.world.setOrder(r, { kind: 'move', x: p.x + 0.5, z: p.y + 0.5 });
      });
      return;
    }
    this.closePanel();
  }
}
