class_name Combat
extends RefCounted
## Targeting, firing, projectiles, base turrets and the fusion blast.


static func weapon_range(r: GData.Robot, i: int, w: World = null) -> float:
	var base: float = Cfg.WEAPONS[r.design.weapons[i]].range + (Cfg.CIRCUIT.range if r.design.circuit else 0.0)
	return base * (w.hazards.range_mul() if w else 1.0)


static func max_range(r: GData.Robot) -> float:
	var m := 0.0
	for i in r.design.weapons.size():
		m = maxf(m, weapon_range(r, i))
	return m


## Nearest (or, with a targeting computer, most damaged) enemy within range.
static func pick_target(w: World, r: GData.Robot, rng: float) -> GData.Robot:
	var best: GData.Robot = null
	var best_score := INF
	for e in w.robots:
		if not e.alive or e.side == r.side:
			continue
		var d := r.pos().distance_to(e.pos())
		if d > rng:
			continue
		var score: float = (e.hp / e.max_hp + d * 0.05) if r.design.circuit else d
		if score < best_score:
			best_score = score
			best = e
	return best


static func nearest_enemy(w: World, r: GData.Robot, within := INF) -> GData.Robot:
	var best: GData.Robot = null
	var bd := within
	for e in w.robots:
		if not e.alive or e.side == r.side:
			continue
		var d := r.pos().distance_to(e.pos())
		if d < bd:
			bd = d
			best = e
	return best


static func fire(w: World, r: GData.Robot, dt: float) -> void:
	var rank := r.combat_rank()
	var acc := Cfg.BASE_ACCURACY + (Cfg.CIRCUIT.acc if r.design.circuit else 0.0) + rank * Cfg.COMBAT_RANK_ACC
	var dmg_mul := 1.0 + rank * Cfg.COMBAT_RANK_DMG
	r.target = -1
	for i in r.design.weapons.size():
		r.cooldowns[i] -= dt
		var kind: String = r.design.weapons[i]
		var spec: Dictionary = Cfg.WEAPONS[kind]
		var t := pick_target(w, r, weapon_range(r, i, w))
		if t == null:
			continue
		r.target = t.id
		if r.cooldowns[i] > 0.0:
			continue
		r.cooldowns[i] = spec.cooldown * (0.9 + w.rng.next() * 0.2)
		var moving := Vector2(t.x - t.px, t.z - t.pz).length() > 0.01
		var hit := w.rng.next() < acc - (0.1 if moving and t.design.chassis == "hover" else 0.0)
		if spec.proj_speed == 0.0:
			w.emit("shot", {"weapon": kind, "from": r.id, "x": r.x, "z": r.z, "tx": t.x, "tz": t.z, "hit": hit, "side": r.side})
			if hit:
				damage(w, t, spec.dmg * dmg_mul, r.id)
			continue
		var d := r.pos().distance_to(t.pos())
		var dur := maxf(0.05, d / spec.proj_speed)
		var steps := dur * 30.0
		var aim := Vector2(t.x + (t.x - t.px) * steps, t.z + (t.z - t.pz) * steps)
		if not hit:
			var a := w.rng.next() * TAU
			aim += Vector2(cos(a), sin(a)) * (0.7 + w.rng.next() * 0.6)
		var p := GData.Projectile.new()
		p.side = r.side
		p.weapon = kind
		p.s = r.pos()
		p.p = r.pos()
		p.t_pos = aim
		p.dur = dur
		p.target = t.id
		p.hit = hit
		p.dmg = spec.dmg * dmg_mul
		p.owner = r.id
		w.projectiles.append(p)
		w.emit("shot", {"weapon": kind, "from": r.id, "x": r.x, "z": r.z, "tx": aim.x, "tz": aim.y, "hit": hit, "side": r.side})


static func damage(w: World, r: GData.Robot, dmg: float, src := -1) -> void:
	if not r.alive:
		return
	r.hp -= dmg
	if r.hp <= 0.0:
		w.kill(r, src)


static func update_projectiles(w: World, dt: float) -> void:
	var keep: Array = []
	for p in w.projectiles:
		p.t += dt
		var k := minf(1.0, p.t / p.dur)
		p.p = p.s.lerp(p.t_pos, k)
		if k < 1.0:
			keep.append(p)
			continue
		w.emit("impact", {"weapon": p.weapon, "x": p.p.x, "z": p.p.y, "hit": p.hit})
		var t := w.robot(p.target)
		if p.hit and t and t.pos().distance_to(p.p) < 1.0:
			damage(w, t, p.dmg, p.owner)
		var splash: float = Cfg.WEAPONS[p.weapon].splash
		if splash > 0.0:
			for e in w.robots:
				if e.alive and e.side != p.side and e.id != p.target and e.pos().distance_to(p.p) <= splash:
					damage(w, e, p.dmg * 0.5, p.owner)
	w.projectiles = keep


## Owned bases carry a turret (upgradable marks) so a lone robot cannot walk
## in; factories may carry a weaker defence tower.
static func base_defense(w: World, dt: float, cds: Dictionary) -> void:
	for s in w.map.structures:
		if s.owner == -1 or not (s.kind == "base" or s.tower):
			continue
		var gun: Dictionary = Cfg.GUN_LEVELS[s.gun_level - 1] if s.kind == "base" else Cfg.TOWER
		var cd: float = cds.get(s.id, 0.0) - dt
		cds[s.id] = cd
		if cd > 0.0:
			continue
		var c: Vector2 = s.center()
		var best: GData.Robot = null
		var bd: float = gun.range * w.hazards.range_mul()
		for e in w.robots:
			if e.alive and e.side != s.owner:
				var d: float = e.pos().distance_to(c)
				if d < bd:
					bd = d
					best = e
		if best == null:
			continue
		cds[s.id] = gun.cooldown
		var hit := w.rng.next() < Cfg.BASE_ACCURACY
		w.emit("shot", {"weapon": "laser", "from": -s.id, "x": c.x, "z": c.y, "tx": best.x, "tz": best.z, "hit": hit, "side": s.owner})
		if hit:
			damage(w, best, gun.dmg)


## Fusion blast: wipes every robot nearby (both sides) and neutralises structures.
static func detonate(w: World, r: GData.Robot) -> void:
	var R: float = Cfg.CORE.radius
	w.emit("blast", {"x": r.x, "z": r.z, "r": R})
	for e in w.robots:
		if e.alive and e.pos().distance_to(r.pos()) <= R:
			w.kill(e)
	w.kill(r)
	for s in w.map.structures:
		if s.owner == -1 or s.center().distance_to(r.pos()) > R + 0.5:
			continue
		var prev: int = s.owner
		s.owner = -1
		s.progress = 0.0
		s.cap_side = -1
		s.tower = false
		w.emit("capture", {"id": s.id, "owner": -1, "prev": prev})
