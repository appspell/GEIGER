// Adaptive difficulty check: the enemy should ease off against weak or idle
// players and ramp up against strong ones.
import { generateMap } from '../src/map/generate';
import { Commander, type Difficulty } from '../src/sim/ai';
import { World } from '../src/sim/world';

type PlayerKind = Difficulty | 'idle';

function run(seed: number, player: PlayerKind, minutes = 20) {
  const w = new World(generateMap(seed), seed);
  const enemy = new Commander(w, 1, 'adaptive');
  const me = player === 'idle' ? null : new Commander(w, 0, player);
  const skills: number[] = [];
  let firstAttack = -1;
  while (w.winner === -1 && w.time < minutes * 60) {
    me?.update(1 / 30);
    enemy.update(1 / 30);
    w.step();
    w.events.length = 0;
    if (firstAttack < 0 && w.robots.some((r) => r.alive && r.side === 1 && (r.order.kind === 'assault' || r.order.kind === 'hunt'))) firstAttack = w.time;
    if (Math.floor(w.time) % 60 === 0 && Math.abs(w.time - Math.round(w.time)) < 1 / 60) skills.push(enemy.director.skill);
  }
  return { winner: w.winner, min: (w.time / 60).toFixed(1), firstAttackMin: firstAttack < 0 ? '-' : (firstAttack / 60).toFixed(1), skill: skills.map((s) => s.toFixed(2)).join(' ') };
}

for (const p of ['hard', 'normal', 'easy', 'idle'] as PlayerKind[]) {
  const rows = [3, 7, 11].map((s) => run(s * 17, p));
  console.log(`player=${p}`);
  for (const r of rows) console.log(`  winner=${r.winner} t=${r.min}m firstAttack=${r.firstAttackMin}m skill/min: ${r.skill}`);
}
