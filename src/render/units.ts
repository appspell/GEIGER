import * as THREE from 'three';
import type { FactionId } from '../core/factions';
import type { Robot } from '../core/types';
import { teamColor } from './palette';
import { animateRobot, buildRobotModel, type RobotModel } from './robotModel';

export interface UnitView {
  id: number;
  group: THREE.Group;
  model: RobotModel;
  select: THREE.Mesh;
  hpBar: THREE.Group;
  hpFill: THREE.Mesh;
  phase: number;
  lastX: number;
  lastZ: number;
}

const selectMat = new THREE.MeshBasicMaterial({ color: 0xfff0b0, transparent: true, opacity: 0.9, depthWrite: false });
const hpBg = new THREE.MeshBasicMaterial({ color: 0x000000, transparent: true, opacity: 0.6, depthTest: false });

export function buildUnit(r: Robot, faction: FactionId): UnitView {
  const model = buildRobotModel(r.design, r.side, r.id, faction);
  const g = model.root;
  const select = new THREE.Mesh(new THREE.RingGeometry(0.34, 0.4, 32).rotateX(-Math.PI / 2), selectMat);
  select.position.y = 0.04;
  select.visible = false;
  g.add(select);
  const hpBar = new THREE.Group();
  hpBar.position.y = model.deck + 0.65;
  const bg = new THREE.Mesh(new THREE.PlaneGeometry(0.5, 0.06), hpBg);
  const fill = new THREE.Mesh(new THREE.PlaneGeometry(0.48, 0.04).translate(0.24, 0, 0), new THREE.MeshBasicMaterial({ color: teamColor(r.side), depthTest: false }));
  fill.position.set(-0.24, 0, 0.001);
  bg.renderOrder = 10;
  fill.renderOrder = 11;
  hpBar.add(bg, fill);
  g.add(hpBar);
  return { id: r.id, group: g, model, select, hpBar, hpFill: fill, phase: Math.random() * 6, lastX: r.x, lastZ: r.z };
}

/** Per-frame update; x/z/y already interpolated by the caller. */
export function animateUnit(v: UnitView, r: Robot, x: number, z: number, y: number, t: number, dt: number, cam: THREE.Camera) {
  const moved = Math.hypot(x - v.lastX, z - v.lastZ);
  v.lastX = x;
  v.lastZ = z;
  const speed = dt > 0 ? moved / dt : 0;
  v.group.position.set(x, y, z);
  // rotation.y = -heading so local +x faces the heading on the x/z plane
  v.model.body.rotation.y = -r.heading;
  v.model.turret.rotation.y = -(r.turret - r.heading);
  v.phase += speed * dt * 9;
  animateRobot(v.model, t, speed, v.phase, moved);
  v.hpBar.quaternion.copy(cam.quaternion);
  const f = Math.max(0, r.hp / r.maxHp);
  v.hpFill.scale.x = Math.max(0.001, f);
  if (f < 0.35) (v.hpFill.material as THREE.MeshBasicMaterial).color.set(0xff3b3b);
  v.hpBar.visible = f < 0.999 || v.select.visible;
  v.select.rotation.y = t;
}
