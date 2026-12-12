import './ui/style.css';
import { CameraRig } from './render/cameraRig';
import { Stage } from './render/stage';
import { Game } from './game';
import { radio } from './audio/radio';
import { robotPreview } from './ui/robotPreview';
import { endScreen, pauseScreen, startScreen, type StartOptions } from './ui/menus';

const canvas = document.getElementById('view') as HTMLCanvasElement;
const ui = document.getElementById('ui')!;
const stage = new Stage(canvas);
(window as any).__stage = stage;
const rig = new CameraRig(stage.camera, canvas, { w: 64, h: 64 });
let game: Game | null = null;
let overlay: HTMLElement | null = null;

const show = (el: HTMLElement | null) => {
  overlay?.remove();
  overlay = el;
  if (el) ui.append(el);
};

function start(o: StartOptions) {
  radio.start();
  game?.dispose();
  show(null);
  game = new Game(o, stage, rig, ui);
  game.onPause = () => pause();
  game.onEnd = (win, stats) =>
    show(endScreen(win, stats, () => start(o), () => start({ ...o, seed: Math.floor(Math.random() * 999999) + 1 })));
  (window as any).__game = game;
}

function pause() {
  if (!game || game.world.winner !== -1 || overlay) return;
  game.paused = true;
  const o = game.opts;
  show(pauseScreen(
    () => { radio.start(); show(null); if (game) game.paused = false; },
    () => start(o),
    () => start({ ...o, seed: Math.floor(Math.random() * 999999) + 1 }),
  ));
}

function menu() {
  show(startScreen((o) => start(o)));
}

// a demo battlefield renders behind the title screen
game = new Game({ seed: 4242, level: 'normal' }, stage, rig, ui);
game.paused = true;
menu();

document.addEventListener('visibilitychange', () => {
  if (document.hidden) {
    pause();
    radio.suspend();
  }
});

let last = performance.now();
let demoT = 0;
function loop(now: number) {
  const dt = Math.min(0.1, (now - last) / 1000);
  last = now;
  if (game) {
    if (game.paused && overlay && game.opts.seed === 4242 && game.world.time === 0) {
      demoT += dt;
      rig.yaw = -Math.PI / 4 + demoT * 0.05; // slow orbit on the title screen
    }
    game.frame(dt);
    robotPreview.render(stage.renderer, dt);
  }
  requestAnimationFrame(loop);
}
requestAnimationFrame(loop);
