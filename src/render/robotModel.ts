import * as THREE from 'three';
import type { Design } from '../core/types';
import { FACTIONS, type FactionId } from '../core/factions';
import { mergeByMaterial } from './merge';
import { beamMaterial } from './weather';
import { teamColor } from './palette';
import { bellows, coreCanister, digiLeg, factionHead, heavyLeg, materials, pauldron, rbox, ribbedTorso, stiltLeg, thruster, tor, trackUnit, weapon, cyl, type Mats } from './robotParts';

export interface RobotModel {
  root: THREE.Group; // positioned on the ground
  body: THREE.Group; // yaw = movement heading
  turret: THREE.Group; // yaw = aim, relative to body
  legs: THREE.Object3D[];
  treads: THREE.Texture[];
  flames: THREE.Mesh[];
  coreGlow?: THREE.Mesh;
  deck: number;
}

const flameMat = new THREE.MeshBasicMaterial({ color: new THREE.Color(1, 0.55, 0.2).multiplyScalar(2.5), transparent: true, opacity: 0.7, blending: THREE.AdditiveBlending, depthWrite: false });

function treadMaterial(): { mat: THREE.MeshStandardMaterial; tex: THREE.Texture } {
  const c = document.createElement('canvas');
  c.width = 32;
  c.height = 128;
  const g = c.getContext('2d')!;
  g.fillStyle = '#1d1a17';
  g.fillRect(0, 0, 32, 128);
  for (let y = 0; y < 128; y += 12) {
    g.fillStyle = '#4a4239';
    g.fillRect(0, y, 32, 6);
    g.fillStyle = '#6b5a48';
    g.fillRect(0, y, 32, 1);
  }
  const tex = new THREE.CanvasTexture(c);
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
  tex.colorSpace = THREE.SRGBColorSpace;
  return { mat: new THREE.MeshStandardMaterial({ map: tex, roughness: 0.9, metalness: 0.4 }), tex };
}

function arm(m: Mats, side: number, w: Design['weapons'][number] | undefined): THREE.Group {
  const g = new THREE.Group();
  g.position.set(0, 0.2, side * 0.24);
  g.add(bellows(m, 0.13, 0.034));
  const fore = new THREE.Group();
  fore.position.y = -0.15;
  if (w) {
    const wp = weapon(w, m);
    wp.position.x = 0.04;
    fore.add(wp);
  } else {
    // bare manipulator claw
    fore.add(new THREE.Mesh(rbox(0.1, 0.06, 0.06, 0.015), m.trim));
    for (const z of [-0.02, 0.02]) {
      const f = new THREE.Mesh(rbox(0.07, 0.015, 0.015, 0.005), m.steel);
      f.position.set(0.07, 0, z);
      fore.add(f);
    }
  }
  g.add(fore);
  return g;
}

/** Builds a robot from its design. Shared by the battlefield and the assembly-bay preview. */
export function buildRobotModel(d: Design, side: 0 | 1, id: number, factionId: FactionId): RobotModel {
  const faction = FACTIONS[factionId];
  const m = materials(faction, id);
  const team = teamColor(side);
  const lamp = new THREE.MeshStandardMaterial({ color: 0x000000, emissive: team, emissiveIntensity: 2.6 });
  const root = new THREE.Group();
  root.scale.setScalar(1.5);
  const body = new THREE.Group();
  const turret = new THREE.Group();
  const legs: THREE.Object3D[] = [];
  const treads: THREE.Texture[] = [];
  const flames: THREE.Mesh[] = [];
  const bodyStatic = new THREE.Group();
  root.add(body);
  let deck: number;

  if (d.chassis === 'walker' && faction.legs === 'digi') {
    // reverse-jointed bird legs
    const hipY = 0.46;
    bodyStatic.add(new THREE.Mesh(rbox(0.18, 0.1, 0.26, 0.03), m.trim).translateY(hipY + 0.02));
    for (const s of [-1, 1]) {
      const { g, knee } = digiLeg(m, hipY);
      g.position.set(0, hipY, s * 0.13);
      g.userData.knee = knee;
      g.userData.biped = s;
      body.add(g);
      legs.push(g);
    }
    deck = 0.5;
  } else if (d.chassis === 'walker' && faction.legs === 'biped') {
    // heavy two-legged mech
    const hipY = 0.46;
    bodyStatic.add(new THREE.Mesh(rbox(0.2, 0.11, 0.3, 0.03), m.trim).translateY(hipY + 0.02));
    for (const s of [-1, 1]) {
      const { g, knee } = heavyLeg(m, hipY);
      g.position.set(0, hipY, s * 0.14);
      g.userData.knee = knee;
      g.userData.biped = s;
      body.add(g);
      legs.push(g);
    }
    deck = 0.5;
  } else if (d.chassis === 'walker') {
    // enemy: four stilt legs arching over a hull slung low between them
    const hipY = 0.4;
    bodyStatic.add(new THREE.Mesh(cyl(0.2, 0.15, 0.12, 20), m.trim).translateY(0.36));
    bodyStatic.add(new THREE.Mesh(tor(0.2, 0.02), m.steel).rotateX(Math.PI / 2).translateZ(-0.42));
    for (let i = 0; i < 4; i++) {
      const yaw = Math.PI / 4 + (i * Math.PI) / 2;
      const l = mergeByMaterial(stiltLeg(m, hipY));
      const holder = new THREE.Group();
      holder.position.set(Math.cos(yaw) * 0.17, hipY, -Math.sin(yaw) * 0.17);
      holder.rotation.order = 'YZX';
      holder.rotation.y = yaw;
      holder.userData.yaw = yaw;
      holder.add(l);
      body.add(holder);
      legs.push(holder);
    }
    deck = 0.4;
  } else if (d.chassis === 'tracks') {
    const { mat, tex } = treadMaterial();
    treads.push(tex);
    for (const s of [-1, 1]) bodyStatic.add(trackUnit(m, mat).translateZ(s * 0.19));
    bodyStatic.add(new THREE.Mesh(rbox(0.46, 0.1, 0.28, 0.03), m.trim).translateY(0.24));
    bodyStatic.add(new THREE.Mesh(cyl(0.018, 0.022, 0.16, 8), m.dark).translateX(-0.22).translateY(0.32).translateZ(0.1)); // exhaust
    deck = 0.29;
  } else {
    bodyStatic.add(new THREE.Mesh(cyl(0.26, 0.22, 0.1, 24), m.trim).translateY(0.3));
    bodyStatic.add(new THREE.Mesh(tor(0.255, 0.018), m.steel).rotateX(Math.PI / 2).translateZ(-0.3));
    for (let i = 0; i < 4; i++) {
      const a = (i / 4) * Math.PI * 2 + Math.PI / 4;
      const t = thruster(m);
      t.position.set(Math.cos(a) * 0.2, 0.2, Math.sin(a) * 0.2);
      t.rotation.set(Math.sin(a) * 0.25, 0, -Math.cos(a) * 0.25);
      bodyStatic.add(t);
      const f = new THREE.Mesh(new THREE.ConeGeometry(0.055, 0.22, 12, 1, true).rotateX(Math.PI), flameMat);
      f.position.set(Math.cos(a) * 0.21, 0.07, Math.sin(a) * 0.21);
      body.add(f);
      flames.push(f);
    }
    deck = 0.35;
  }
  body.add(mergeByMaterial(bodyStatic));

  // upper body rides on the turret (aims independently of the legs)
  turret.position.y = deck;
  const upper = new THREE.Group();
  upper.add(ribbedTorso(m));
  upper.add(new THREE.Mesh(tor(0.197, 0.008), lamp).rotateX(Math.PI / 2).translateZ(-0.105)); // team light band
  for (const s of [-1, 1]) {
    const p = pauldron(m);
    p.position.set(0, 0.24, s * 0.21);
    p.rotation.x = s * 0.35;
    upper.add(p);
  }
  const ws = d.weapons;
  upper.add(arm(m, 1, ws[0]), arm(m, -1, ws[1]));
  if (ws[2]) {
    const top = weapon(ws[2], m);
    top.position.set(0.0, 0.36, 0.16);
    top.scale.setScalar(0.8);
    upper.add(top);
  }
  const hg = factionHead(faction.head, m, side === 0 ? 0xbfffa0 : 0xff4020);
  hg.position.y = 0.36;
  upper.add(hg);
  // twin headlamps; their beams appear in fog
  const lampMat = new THREE.MeshStandardMaterial({ color: 0x000000, emissive: 0xfff1c8, emissiveIntensity: 4 });
  const beamGeo = new THREE.ConeGeometry(0.22, 1.6, 12, 1, true).rotateZ(Math.PI / 2).translate(0.8, 0, 0);
  for (const z of [-0.07, 0.07]) {
    const lamp = new THREE.Mesh(new THREE.SphereGeometry(0.025, 8, 6), lampMat);
    lamp.position.set(0.16, 0.36 + 0.03, z);
    turret.add(lamp);
    const beam = new THREE.Mesh(beamGeo, beamMaterial);
    beam.position.set(0.17, 0.39, z);
    beam.rotation.z = -0.25;
    turret.add(beam);
  }
  if (d.circuit) {
    const dish = new THREE.Mesh(new THREE.SphereGeometry(0.06, 14, 6, 0, Math.PI * 2, 0, Math.PI / 3), m.steel);
    dish.rotation.z = Math.PI / 2.5;
    dish.position.set(-0.08, 0.4, -0.18);
    upper.add(dish, new THREE.Mesh(cyl(0.006, 0.006, 0.12, 6), m.steel).translateX(-0.06).translateY(0.34).translateZ(-0.18));
  }
  turret.add(mergeByMaterial(upper));
  let coreGlow: THREE.Mesh | undefined;
  if (d.core) {
    const c = coreCanister(m);
    c.g.position.set(-0.24, 0.2, 0);
    turret.add(c.g);
    coreGlow = c.glow;
  }
  body.add(turret);
  return { root, body, turret, legs, treads, flames, coreGlow, deck };
}

/** Shared idle/walk animation. `speed` in tiles per second. */
export function animateRobot(rm: RobotModel, t: number, speed: number, phase: number, moved: number) {
  const k = Math.min(1, speed);
  if (rm.legs.length) {
    if (rm.legs[0].userData.biped) {
      // heavy biped stride: thighs swing, the lifting leg bends at the knee
      rm.legs.forEach((l, i) => {
        const ph = phase * 0.6 + i * Math.PI;
        l.rotation.z = Math.sin(ph) * 0.38 * k;
        (l.userData.knee as THREE.Object3D).rotation.z = -Math.max(0, Math.cos(ph)) * 0.6 * k;
      });
      rm.body.position.y = -Math.abs(Math.sin(phase * 0.6)) * 0.03 * k;
      rm.turret.rotation.x = Math.sin(phase * 0.6) * 0.03 * k; // weight shifting side to side
      return finishAnim(rm, t, moved, phase);
    }
    // diagonal pairs step together: legs 0+2, then 1+3
    rm.legs.forEach((l, i) => {
      const ph = phase * 0.7 + (i % 2) * Math.PI;
      l.rotation.y = l.userData.yaw + Math.sin(ph) * 0.22 * k;
      l.rotation.z = Math.max(0, Math.cos(ph)) * 0.2 * k; // lift the swinging foot
    });
    rm.body.position.y = Math.abs(Math.sin(phase * 0.7)) * 0.02 * k;
  }
  finishAnim(rm, t, moved, phase);
}

function finishAnim(rm: RobotModel, t: number, moved: number, phase: number) {
  for (const tex of rm.treads) tex.offset.y -= moved * 2.5;
  if (rm.flames.length) {
    rm.body.position.y = 0.08 + Math.sin(t * 3 + phase) * 0.03;
    for (const f of rm.flames) {
      f.scale.set(1, 0.7 + Math.random() * 0.6, 1);
      (f.material as THREE.MeshBasicMaterial).opacity = 0.5 + Math.random() * 0.3;
    }
  }
  if (rm.coreGlow) {
    const mat = rm.coreGlow.material as THREE.MeshStandardMaterial;
    mat.emissiveIntensity = 2.2 + Math.sin(t * 6) * 1.2;
  }
}
