import type { Difficulty } from '../sim/ai';
import { button, el } from './dom';

export interface StartOptions {
  seed: number;
  level: Difficulty;
}

const randSeed = () => Math.floor(Math.random() * 999999) + 1;

export function startScreen(onStart: (o: StartOptions) => void, initial: Difficulty = 'adaptive'): HTMLElement {
  const s = el('div', 'screen');
  const c = el('div', 'card glass');
  let level: Difficulty = initial;
  let seed = randSeed();
  const seedEl = el('div', 'seed');
  const showSeed = () => (seedEl.textContent = `Battlefield #${seed}`);
  showSeed();
  const lv = el('div', 'row');
  const LABEL: Partial<Record<Difficulty, string>> = { easy: 'Calm', adaptive: 'Normal' };
  const lvBtns = (['easy', 'adaptive'] as Difficulty[]).map((k) => {
    const b = button(LABEL[k]!, () => {
      level = k;
      lvBtns.forEach((x) => x.classList.toggle('on', x === b));
    });
    b.classList.toggle('on', k === level);
    return b;
  });
  lv.append(...lvBtns);
  const seedRow = el('div', 'row');
  seedRow.append(button('🎲 New battlefield', () => {
    seed = randSeed();
    showSeed();
  }));
  c.append(
    el('h1', 'title', 'GEIGER'),
    el('div', 'sub', '&gt; WASTELAND ROBOT COMMAND TERMINAL v2.1<br>&gt; Build robots part by part. Seize factories. Take every enemy base.'),
    seedEl, seedRow, el('div', 'label', 'Enemy commander · Normal adapts to how you play'), lv,
    button('▶ DEPLOY', () => onStart({ seed, level }), 'go'),
    el('ul', 'help', [
      '<li>Tap your <b style="color:#35d6ff">base</b> to assemble a robot from chassis, weapons and systems.</li>',
      '<li>Robots standing on a factory pad capture it. Factories pay out every day: general credits plus their own part type.</li>',
      '<li>Tap a robot, then tap the map to move, an enemy to attack, or a structure to capture.</li>',
      '<li>Drag to pan, pinch to zoom, twist to rotate. Win by holding every base.</li>',
    ].join('')),
  );
  s.append(c);
  return s;
}

export function pauseScreen(onResume: () => void, onRestart: () => void, onNew: () => void): HTMLElement {
  const s = el('div', 'screen');
  const c = el('div', 'card glass');
  const row = el('div', 'row');
  row.append(button('↻ Restart map', onRestart), button('🎲 New battle', onNew));
  c.append(el('div', 'big', 'PAUSED'), button('RESUME', onResume, 'go'), el('div', '', '<br>'), row);
  s.append(c);
  return s;
}

export function endScreen(win: boolean, stats: string, onRestart: () => void, onNew: () => void): HTMLElement {
  const s = el('div', 'screen');
  const c = el('div', 'card glass');
  const row = el('div', 'row');
  row.append(button('↻ Rematch', onRestart), button('🎲 New battle', onNew, 'on'));
  c.append(el('div', 'big ' + (win ? 'win' : 'lose'), win ? 'VICTORY' : 'DEFEAT'), el('div', 'sub', stats), row);
  s.append(c);
  return s;
}
