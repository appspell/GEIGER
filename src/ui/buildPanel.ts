import { CHASSIS, CIRCUIT, CORE, PART_COLORS, WEAPONS, canAfford, designParts, isValidDesign, robotStats } from '../core/config';
import type { ChassisKind, Design, OrderKind, Robot, Structure, WeaponKind } from '../core/types';
import { FACTIONS } from '../core/factions';
import type { World } from '../sim/world';
import { button, el } from './dom';
import { robotPreview } from './robotPreview';

const dot = (k: keyof typeof PART_COLORS) => `<span style="color:${PART_COLORS[k]}">●</span>`;

/** Plain-language explanation of every choice in the bay. */
const HELP: Record<string, string> = {
  walker: 'STRIDER LEGS: cheapest chassis. Slow, but walks over rubble almost at full speed.',
  tracks: 'CRAWLER TRACKS: heavy armour (most HP). Quick on open sand, very slow on rubble.',
  hover: 'SKIMMER JETS: fastest chassis and can fly over toxic pools. Fragile.',
  cannon: 'AUTOCANNON: cheap, short range (4), steady fire. Good all-rounder.',
  rocket: 'ROCKETS: long range (6.5), hits a small area, slow to reload.',
  laser: 'LANCE: instant energy beam, high damage, medium range (5). Expensive.',
  core: 'FUSION CHARGE: turns the robot into a walking bomb. It blows up next to enemy robots or an enemy building: every robot within 3.6 tiles is destroyed (yours too) and nearby buildings become neutral. You can also trigger it with the Detonate button.',
  circuit: 'TARGETING COMPUTER: +25% chance to hit, +0.5 range, and it focuses the most damaged enemy first.',
  capture: 'CAPTURE: goes to the nearest factory or base you do not own and takes it over.',
  hunt: 'HUNT: chases the nearest enemy robot.',
  assault: 'ASSAULT: marches on enemy bases.',
  guard: 'GUARD: stays near your base and defends it.',
};

export const ORDER_LABEL: Record<OrderKind, string> = {
  capture: '⚑ Capture',
  hunt: '⌖ Hunt',
  assault: '⚔ Assault',
  guard: '⛨ Guard',
  hold: '■ Hold',
  move: '➜ Move',
};

let lastDesign: Design = { chassis: 'walker', weapons: ['cannon'], core: false, circuit: false };
let lastOrder: OrderKind = 'capture';

/** Robot assembly UI shown when the player taps one of their bases. */
export class BuildPanel {
  readonly root = el('div', 'panel glass bay');
  private design: Design = { ...lastDesign, weapons: [...lastDesign.weapons] };
  private after: OrderKind = lastOrder;
  private go!: HTMLButtonElement;
  private statsEl!: HTMLElement;
  private info!: HTMLElement;
  private parts: { b: HTMLButtonElement; on: () => boolean }[] = [];

  constructor(private w: World, private base: Structure, private onBuilt: (r: Robot) => void, private onClose: () => void, private toast: (m: string, k?: 'bad') => void) {
    this.render();
    robotPreview.start();
  }

  dispose() {
    robotPreview.stop();
  }

  private render() {
    const r = this.root;
    const h = el('h3', '', `${FACTIONS[this.w.factions[0]].name} bay <small>pick parts · see the robot · build</small>`);
    h.append(button('✕', () => this.onClose(), 'close'));
    const layout = el('div', 'bay-grid');
    const left = el('div', 'bay-left');
    left.append(robotPreview.canvas);
    this.statsEl = el('div', 'stats');
    left.append(this.statsEl);
    const right = el('div', 'bay-right');
    layout.append(left, right);
    r.append(h, layout);
    const addRow = (label: string, items: { key: string; html: string; on: () => boolean; toggle: () => void }[]) => {
      right.append(el('div', 'label', label));
      const row = el('div', 'row');
      for (const it of items) {
        const b = button(it.html, () => {
          it.toggle();
          this.info.textContent = HELP[it.key];
          this.refresh();
        });
        this.parts.push({ b, on: it.on });
        row.append(b);
      }
      right.append(row);
    };
    const d = this.design;
    addRow('1 · Chassis (pick one)', (Object.keys(CHASSIS) as ChassisKind[]).map((k) => ({
      key: k,
      html: `${CHASSIS[k].label}<span class="c">${dot('chassis')} ${CHASSIS[k].cost}</span>`,
      on: () => d.chassis === k,
      toggle: () => (d.chassis = k),
    })));
    addRow('2 · Weapons (any combination)', (Object.keys(WEAPONS) as WeaponKind[]).map((k) => ({
      key: k,
      html: `${WEAPONS[k].label}<span class="c">${dot(k)} ${WEAPONS[k].cost}</span>`,
      on: () => d.weapons.includes(k),
      toggle: () => (d.weapons = d.weapons.includes(k) ? d.weapons.filter((x) => x !== k) : [...d.weapons, k].sort()),
    })));
    addRow('3 · Extra modules (optional)', [
      { key: 'core', html: `☢ ${CORE.label}<span class="c">${dot('core')} ${CORE.cost} · bomb</span>`, on: () => d.core, toggle: () => (d.core = !d.core) },
      { key: 'circuit', html: `◎ ${CIRCUIT.label}<span class="c">${dot('circuit')} ${CIRCUIT.cost} · aim</span>`, on: () => d.circuit, toggle: () => (d.circuit = !d.circuit) },
    ]);
    addRow('4 · First order', (['capture', 'hunt', 'assault', 'guard'] as OrderKind[]).map((k) => ({
      key: k,
      html: ORDER_LABEL[k],
      on: () => this.after === k,
      toggle: () => (this.after = k),
    })));
    this.info = el('div', 'hint info', 'Tap any part to see what it does.');
    this.go = button('BUILD', () => this.build(), 'go');
    right.append(this.info, this.go);
    this.refresh();
  }

  private build() {
    const res = this.w.build(0, this.design, this.base.id);
    if (typeof res === 'string') return this.toast(res, 'bad');
    this.w.setOrder(res, { kind: this.after });
    this.onBuilt(res);
  }

  refresh() {
    for (const p of this.parts) p.b.classList.toggle('on', p.on());
    const d = this.design;
    lastDesign = { ...d, weapons: [...d.weapons] };
    lastOrder = this.after;
    robotPreview.show(d, this.w.factions[0]);
    const st = robotStats(d);
    const total = designParts(d).reduce((s, [, c]) => s + c, 0);
    this.statsEl.innerHTML = `<span>HP <b>${st.maxHp}</b></span><span>SPD <b>${st.speed.toFixed(1)}</b></span><span>DMG <b>${st.dps.toFixed(1)}</b>/s</span><span>RNG <b>${st.range ? st.range.toFixed(1) : '–'}</b></span>`;
    const ok = isValidDesign(d) && canAfford(this.w.res[0], d) && this.base.owner === 0;
    this.go.disabled = !ok;
    this.go.textContent = !isValidDesign(d) ? 'ADD A WEAPON OR CHARGE' : ok ? `BUILD · ${total}` : `NEED ${total} CREDITS`;
  }
}
