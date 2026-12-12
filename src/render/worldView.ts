import * as THREE from 'three';
import type { Robot, SimEvent, Structure } from '../core/types';
import type { World } from '../sim/world';
import type { CameraRig } from './cameraRig';
import { Decor } from './decor';
import { buildSky } from './sky';
import { Weather } from './weather';
import { buildVegetation } from './vegetation';
import { Fx } from './fx';
import { Heightfield } from './heightfield';
import { teamColor } from './palette';
import type { Stage } from './stage';
import { buildStructure, updateStructure, type StructureView } from './structures';
import { buildProps, buildRift, buildTerrain, makeTerritory } from './terrain';
import { animateUnit, buildUnit, type UnitView } from './units';

/** Owns every 3D object for one match and keeps it in sync with the simulation. */
export class WorldView {
  readonly hf: Heightfield;
  readonly fx: Fx;
  private time = { value: 0 };
  private root = new THREE.Group();
  private units = new Map<number, UnitView>();
  private structs = new Map<number, StructureView>();
  private territory: ReturnType<typeof makeTerritory>;
  selected = new Set<number>();
  selectedStructure = -1;
  private marker: THREE.Mesh;
  private decor: Decor;
  private sky: THREE.Mesh;
  private weather: Weather;
  private markerT = 0;

  constructor(private w: World, private stage: Stage, private rig: CameraRig) {
    const m = w.map;
    this.hf = new Heightfield(m);
    this.territory = makeTerritory(m);
    this.root.add(buildTerrain(m, this.hf, this.territory.tex, this.time));
    this.root.add(buildRift(m, this.time));
    this.root.add(buildProps(m, this.hf));
    this.root.add(buildVegetation(m, this.hf, this.time));
    this.sky = buildSky(this.time);
    this.root.add(this.sky);
    this.weather = new Weather(stage.scene, m.w, m.h, this.time);
    this.root.add(this.weather.mist);
    this.decor = new Decor(m, this.hf);
    this.root.add(this.decor.root);
    const under = new THREE.Mesh(new THREE.PlaneGeometry(400, 400).rotateX(-Math.PI / 2), new THREE.MeshBasicMaterial({ color: 0x4a4a38 }));
    under.position.set(m.w / 2, -2, m.h / 2);
    this.root.add(under);
    for (const s of m.structures) {
      const v = buildStructure(s, this.time, 0);
      this.structs.set(s.id, v);
      this.root.add(v.group);
    }
    this.fx = new Fx(stage.pixelRatio);
    this.root.add(this.fx.root);
    this.marker = new THREE.Mesh(new THREE.RingGeometry(0.3, 0.42, 32).rotateX(-Math.PI / 2), new THREE.MeshBasicMaterial({ color: 0x9ff3ff, transparent: true, depthWrite: false }));
    this.marker.visible = false;
    this.root.add(this.marker);
    stage.scene.add(this.root);
  }

  get clock() {
    return this.time.value;
  }

  dispose() {
    this.stage.scene.remove(this.root);
    this.root.traverse((o) => {
      const m = o as THREE.Mesh;
      if (m.geometry) m.geometry.dispose();
    });
  }

  showMarker(x: number, z: number) {
    this.marker.position.set(x, 0.06, z);
    this.marker.visible = true;
    this.markerT = 0.8;
  }

  handleEvents(events: SimEvent[]) {
    let terr = false;
    for (const e of events) {
      if (e.type === 'shot') {
        const from = this.units.get(e.from)?.group.position;
        const y0 = e.from < 0 ? 1.1 : (from?.y ?? 0) + 0.65;
        const ty = this.hf.ground(e.tx, e.tz) + 0.5;
        if (e.weapon === 'laser') this.fx.beam(e.x, y0, e.z, e.tx, ty, e.tz, e.from < 0 ? teamColor(e.side) : new THREE.Color(1, 0.3, 0.85));
        else this.fx.muzzle(e.x, y0, e.z, e.weapon);
        if (e.from < 0) {
          const sv = this.structs.get(-e.from);
          if (sv?.turret) sv.turret.rotation.y = -Math.atan2(e.tz - e.z, e.tx - e.x);
        }
      } else if (e.type === 'impact') this.fx.impact(e.x, e.z, e.weapon, e.hit);
      else if (e.type === 'death') this.fx.explosion(e.x, e.z, teamColor(e.side));
      else if (e.type === 'blast') this.fx.blast(e.x, e.z, e.r);
      else if (e.type === 'capture') {
        terr = true;
        const s = this.w.structure(e.id)!;
        this.fx.captured(s.tx + 0.5, s.ty + 0.5, teamColor(e.owner));
      } else if (e.type === 'built') {
        const r = this.w.robot(e.id);
        if (r) this.fx.spawn(r.x, r.z, teamColor(r.side));
      }
    }
    if (terr) this.territory.update();
  }

  update(alpha: number, dt: number) {
    this.time.value += dt;
    const t = this.time.value;
    const seen = new Set<number>();
    for (const r of this.w.robots) {
      if (!r.alive) continue;
      seen.add(r.id);
      let v = this.units.get(r.id);
      if (!v) {
        v = buildUnit(r, this.w.factions[r.side]);
        this.units.set(r.id, v);
        this.root.add(v.group);
      }
      const x = r.px + (r.x - r.px) * alpha;
      const z = r.pz + (r.z - r.pz) * alpha;
      const y = this.hf.ground(x, z);
      v.select.visible = this.selected.has(r.id);
      animateUnit(v, r, x, z, y, t, dt, this.stage.camera);
      if (r.design.chassis === 'hover' && Math.random() < dt * 10) this.fx.dust(x, z, new THREE.Color(0.45, 0.3, 0.18));
    }
    for (const [id, v] of this.units) {
      if (seen.has(id)) continue;
      this.root.remove(v.group);
      this.units.delete(id);
      this.selected.delete(id);
    }
    for (const v of this.structs.values()) {
      updateStructure(v, t);
      v.ring.uniforms.uColor.value.copy(teamColor(v.s.owner)).multiplyScalar(this.selectedStructure === v.s.id ? 2.2 : 1);
    }
    this.fx.syncProjectiles(this.w.projectiles, alpha, (x, z) => this.hf.ground(x, z));
    this.fx.update(dt);
    this.decor.update(t, dt);
    this.weather.update(dt, 0.011);
    this.smoke(dt);
    if (this.markerT > 0) {
      this.markerT -= dt;
      this.marker.scale.setScalar(1 + (0.8 - this.markerT) * 1.5);
      (this.marker.material as THREE.MeshBasicMaterial).opacity = Math.max(0, this.markerT / 0.8);
      this.marker.visible = this.markerT > 0;
    }
    this.stage.followSun(this.rig.target.x, this.rig.target.z);
    this.sky.position.copy(this.stage.camera.position);
  }

  /** Diesel exhaust from walkers and crawlers, chimney smoke from owned factories. */
  private smokeT = 0;
  private smoke(dt: number) {
    this.smokeT -= dt;
    if (this.smokeT > 0) return;
    this.smokeT = 0.12;
    for (const v of this.units.values()) {
      if (v.model.flames.length || Math.random() > 0.35) continue;
      const p = v.group.position;
      this.fx.smoke(p.x - Math.cos(-v.model.body.rotation.y) * 0.25, p.y + 1.15, p.z - Math.sin(-v.model.body.rotation.y) * 0.25);
    }
    for (const c of this.decor.chimneys) if (Math.random() < 0.3) this.fx.smoke(c.x, c.y, c.z);
    for (const s of this.w.structures) if (s.kind === 'factory' && s.owner !== -1 && Math.random() < 0.5) this.fx.smoke(s.tx + 0.88, 1.35, s.ty + 0.12);
  }

  /** Screen-space pick: nearest robot within 34px, else structure within its footprint. */
  pick(sx: number, sy: number, ground: THREE.Vector3 | null): { robot?: Robot; structure?: Structure } {
    let best: Robot | undefined;
    let bd = 34;
    for (const r of this.w.robots) {
      if (!r.alive) continue;
      const p = this.rig.project(r.x, this.hf.ground(r.x, r.z) + 0.4, r.z);
      if (!p) continue;
      const d = Math.hypot(p.x - sx, p.y - sy);
      if (d < bd) {
        bd = d;
        best = r;
      }
    }
    if (best) return { robot: best };
    for (const s of this.w.structures) {
      const p = this.rig.project(s.tx + 0.5, 0.6, s.ty + 0.5);
      const near = p && Math.hypot(p.x - sx, p.y - sy) < (s.kind === 'base' ? 60 : 44);
      const onPad = ground && Math.hypot(ground.x - s.tx - 0.5, ground.z - s.ty - 0.5) < (s.kind === 'base' ? 1.9 : 1.1);
      if (near || onPad) return { structure: s };
    }
    return {};
  }
}
