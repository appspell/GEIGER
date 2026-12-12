import { CAPTURE, INCOME } from '../core/config';
import type { Structure } from '../core/types';
import type { World } from './world';

export function payIncome(w: World) {
  for (const s of w.structures) {
    if (s.owner === -1) continue;
    const res = w.res[s.owner];
    const mul = w.incomeMul[s.owner];
    if (s.kind === 'base') res.general += INCOME.baseGeneral * mul;
    else {
      res.general += INCOME.factoryGeneral * mul;
      res[s.ftype!] += INCOME.factorySpecific * mul;
    }
  }
}

export function captureRadius(s: Structure) {
  return s.kind === 'base' ? CAPTURE.baseRadius : CAPTURE.factoryRadius;
}

/**
 * A structure flips when only one side's robots stand on its pad long enough.
 * Contested pads freeze; an unattended pad slowly loses partial progress.
 */
export function updateCapture(w: World, dt: number) {
  for (const s of w.structures) {
    const cx = s.tx + 0.5;
    const cz = s.ty + 0.5;
    const R = captureRadius(s);
    const n = [0, 0];
    for (const r of w.robots) {
      if (!r.alive) continue;
      if ((r.x - cx) ** 2 + (r.z - cz) ** 2 <= R * R) n[r.side]++;
    }
    if (n[0] > 0 && n[1] > 0) continue;
    const side = n[0] > 0 ? 0 : n[1] > 0 ? 1 : -1;
    if (side === -1 || side === s.owner) {
      s.progress = Math.max(0, s.progress - CAPTURE.decay * dt);
      if (s.progress === 0) s.capSide = -1;
      continue;
    }
    if (s.capSide !== side && s.progress > 0) {
      s.progress = Math.max(0, s.progress - CAPTURE.decay * 2 * dt);
      continue;
    }
    s.capSide = side;
    const rate = s.kind === 'base' ? CAPTURE.baseRate : CAPTURE.factoryRate;
    s.progress += rate * Math.min(3, n[side]) * dt;
    if (s.progress >= 1) {
      const prev = s.owner;
      s.owner = side;
      s.progress = 0;
      s.capSide = -1;
      w.events.push({ type: 'capture', id: s.id, owner: side, prev });
    }
  }
}
