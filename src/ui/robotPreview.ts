import * as THREE from 'three';
import type { FactionId } from '../core/factions';
import type { Design } from '../core/types';
import { animateRobot, buildRobotModel, type RobotModel } from '../render/robotModel';

const SIZE = 192;

/**
 * Turntable preview of the robot being assembled. It is drawn by the game's
 * own renderer into a small offscreen target and copied into a 2D canvas, so
 * there is only ever one WebGL context (a second one breaks some mobile GPUs).
 */
class Preview {
  readonly canvas = document.createElement('canvas');
  private ctx2d = this.canvas.getContext('2d')!;
  private scene = new THREE.Scene();
  private cam = new THREE.PerspectiveCamera(30, 1, 0.1, 20);
  private rt = new THREE.WebGLRenderTarget(SIZE, SIZE);
  private pixels = new Uint8Array(SIZE * SIZE * 4);
  private image = new ImageData(SIZE, SIZE);
  private model: RobotModel | null = null;
  private key = '';
  private active = false;
  private t = 0;

  constructor() {
    this.canvas.className = 'preview';
    this.canvas.width = this.canvas.height = SIZE;
    this.rt.texture.colorSpace = THREE.SRGBColorSpace;
    this.cam.position.set(2.1, 1.3, 2.1);
    this.cam.lookAt(0, 0.45, 0);
    this.scene.background = new THREE.Color(0x15120e);
    this.scene.add(new THREE.HemisphereLight(0xffe2b8, 0x3a2a1a, 0.9));
    const key = new THREE.DirectionalLight(0xffd9a8, 1.8);
    key.position.set(3, 4, 2);
    const rim = new THREE.DirectionalLight(0x9fd0ff, 0.9);
    rim.position.set(-3, 2, -2);
    const floor = new THREE.Mesh(new THREE.CylinderGeometry(0.75, 0.8, 0.06, 40), new THREE.MeshStandardMaterial({ color: 0x2c2620, roughness: 0.8, metalness: 0.3 }));
    floor.position.y = -0.03;
    this.scene.add(key, rim, floor);
  }

  show(d: Design, faction: FactionId) {
    const key = JSON.stringify(d) + faction;
    if (key === this.key) return;
    this.key = key;
    if (this.model) this.scene.remove(this.model.root);
    this.model = buildRobotModel(d, 0, 7, faction);
    this.scene.add(this.model.root);
  }

  start() {
    this.active = true;
  }

  stop() {
    this.active = false;
  }

  /** Called from the main loop after the world has been drawn. */
  render(renderer: THREE.WebGLRenderer, dt: number) {
    if (!this.active || !this.model || !this.canvas.isConnected) return;
    this.t += dt;
    this.model.root.rotation.y = this.t * 0.6;
    this.model.turret.rotation.y = Math.sin(this.t * 0.9) * 0.4;
    animateRobot(this.model, this.t, 0.8, this.t * 4, 0.01); // shows the gait
    const prevTarget = renderer.getRenderTarget();
    renderer.setRenderTarget(this.rt);
    renderer.render(this.scene, this.cam);
    renderer.readRenderTargetPixels(this.rt, 0, 0, SIZE, SIZE, this.pixels);
    renderer.setRenderTarget(prevTarget);
    // GL rows are bottom-up
    const row = SIZE * 4;
    for (let y = 0; y < SIZE; y++) this.image.data.set(this.pixels.subarray((SIZE - 1 - y) * row, (SIZE - y) * row), y * row);
    this.ctx2d.putImageData(this.image, 0, 0);
  }
}

export const robotPreview = new Preview();
