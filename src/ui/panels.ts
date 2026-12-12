import { designName } from '../core/config';
import type { OrderKind, Robot } from '../core/types';
import { ORDER_LABEL } from './buildPanel';
import type { World } from '../sim/world';
import { button, el } from './dom';


/** Orders for the selected robot(s). */
export class OrderPanel {
  readonly root = el('div', 'panel glass');
  private hp = el('i');
  private info = el('small');
  private btns = new Map<OrderKind, HTMLButtonElement>();

  constructor(private w: World, private ids: Set<number>, onClose: () => void) {
    const h = el('h3');
    h.append(el('span', '', ids.size > 1 ? `${ids.size} robots` : 'Robot'), this.info, button('✕', onClose, 'close'));
    const bar = el('div', 'hpbar');
    bar.append(this.hp);
    const row = el('div', 'row');
    for (const k of ['capture', 'hunt', 'assault', 'guard', 'hold'] as OrderKind[]) {
      const b = button(ORDER_LABEL[k], () => this.order(k));
      this.btns.set(k, b);
      row.append(b);
    }
    const hasCore = [...ids].some((id) => w.robot(id)?.design.core);
    if (hasCore) row.append(button('☢ Detonate', () => this.detonate(), ''));
    this.root.append(h, bar, row, el('div', 'hint', 'Tap ground to move · tap enemy to attack it · tap a structure to capture it'));
    this.refresh();
  }

  private robots(): Robot[] {
    return [...this.ids].map((id) => this.w.robot(id)).filter((r): r is Robot => !!r);
  }

  private order(k: OrderKind) {
    for (const r of this.robots()) this.w.setOrder(r, { kind: k });
    this.refresh();
  }

  private detonate() {
    for (const r of this.robots()) if (r.design.core) r.detonate = true;
  }

  /** Returns false when every selected robot is gone. */
  refresh(): boolean {
    const rs = this.robots();
    if (!rs.length) return false;
    const hp = rs.reduce((s, r) => s + r.hp, 0) / rs.reduce((s, r) => s + r.maxHp, 0);
    this.hp.style.width = `${hp * 100}%`;
    this.info.textContent = rs.length === 1 ? `${designName(rs[0].design)} · ${ORDER_LABEL[rs[0].order.kind]}` : '';
    for (const [k, b] of this.btns) b.classList.toggle('on', rs.every((r) => r.order.kind === k));
    return true;
  }
}

/** Read-only card for structures and enemy robots. */
export function infoPanel(title: string, body: string, onClose: () => void) {
  const p = el('div', 'panel glass');
  const h = el('h3', '', title);
  h.append(button('✕', onClose, 'close'));
  p.append(h, el('div', 'hint', body));
  return p;
}
