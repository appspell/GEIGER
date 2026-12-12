// Headless checks: map generator invariants + AI-vs-AI matches on many seeds.
declare const process: { argv: string[]; exit(c: number): never };
import { Tile } from '../src/core/types';
import { generateMap } from '../src/map/generate';
import { passable, reachable } from '../src/map/grid';
import { Commander, type Difficulty } from '../src/sim/ai';
import { World } from '../src/sim/world';

let failures = 0;
const fail = (msg: string) => {
  failures++;
  console.error('FAIL', msg);
};

// 1. maps
const mapSeeds = Number(process.argv[2] ?? 300);
let t0 = Date.now();
for (let seed = 1; seed <= mapSeeds; seed++) {
  const m = generateMap(seed);
  const N = m.w * m.h;
  for (let i = 0; i < N; i++) if (m.tiles[i] !== m.tiles[N - 1 - i]) { fail(`seed ${seed} not symmetric`); break; }
  const homes = m.structures.filter((s) => s.home !== -1);
  if (homes.length !== 2) fail(`seed ${seed} homes ${homes.length}`);
  const home = homes.find((s) => s.home === 0)!;
  for (const ch of ['walker', 'tracks', 'hover'] as const) {
    const seen = reachable(m, home.tx + 1, home.ty, ch);
    for (const s of m.structures) {
      let ok = false;
      for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) if (seen[(s.ty + dy) * m.w + s.tx + dx]) ok = true;
      if (!ok) fail(`seed ${seed} ${ch} cannot reach structure ${s.id}`);
    }
  }
  const kinds = new Set(m.structures.filter((s) => s.kind === 'factory').map((s) => s.ftype));
  if (kinds.size !== 6) fail(`seed ${seed} factory kinds ${kinds.size}`);
  const walls = m.tiles.filter((t) => t === Tile.Wall).length / N;
  if (walls > 0.45) fail(`seed ${seed} too many walls ${walls}`);
}
console.log(`maps: ${mapSeeds} ok in ${Date.now() - t0}ms`);

// 2. matches
const matches = Number(process.argv[3] ?? 12);
const results: string[] = [];
const wins = [0, 0, 0];
t0 = Date.now();
for (let seed = 1; seed <= matches; seed++) {
  const m = generateMap(seed * 31);
  const w = new World(m, seed);
  const levels: Difficulty[] = (process.argv[4] ?? 'normal,normal').split(',') as Difficulty[];
  const ai = [new Commander(w, 0, levels[0]), new Commander(w, 1, levels[1])];
  const maxT = 60 * 40;
  let maxRobots = 0;
  while (w.winner === -1 && w.time < maxT) {
    ai[0].update(1 / 30);
    ai[1].update(1 / 30);
    w.step();
    w.events.length = 0;
    maxRobots = Math.max(maxRobots, w.aliveCount(0) + w.aliveCount(1));
    for (const r of w.robots) {
      if (!r.alive) continue;
      if (!Number.isFinite(r.x) || !Number.isFinite(r.z)) fail(`match ${seed} NaN pos`);
      if (!passable(m, Math.floor(r.x), Math.floor(r.z), r.design.chassis)) {
        fail(`match ${seed} robot ${r.id} (${r.design.chassis}) inside obstacle at ${r.x.toFixed(2)},${r.z.toFixed(2)} t=${w.time.toFixed(1)}`);
        r.alive = false;
      }
    }
  }
  wins[w.winner === -1 ? 2 : w.winner]++;
  const owned = [0, 1].map((s) => w.structures.filter((x) => x.owner === s).length);
  results.push(`#${seed} ${m.w}x${m.h} winner=${w.winner} t=${(w.time / 60).toFixed(1)}m day=${w.day} built=${w.stats.built} lost=${w.stats.lost} owned=${owned} peak=${maxRobots}`);
}
console.log(results.join('\n'));
console.log(`matches: p0 ${wins[0]} / p1 ${wins[1]} / timeout ${wins[2]} in ${Date.now() - t0}ms`);
if (failures) {
  console.error(`${failures} failures`);
  process.exit(1);
}
