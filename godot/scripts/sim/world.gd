class_name World
extends RefCounted
## Deterministic fixed-step simulation. Rendering reads it; it never reads rendering.

signal event(kind: String, data: Dictionary)

var map: GameMap
var rng: GRng
var robots: Array = [] # Array[GData.Robot]
var projectiles: Array = []
var res: Array = []
var income_mul: Array = []
var time := 0.0
var day := 1
var winner := -1
var factions := ["ironmark", "stiltborn", "kettle", "hoarfrost"]
var spared: Array = [] # per side: structure ids it must not target (adaptive mercy)
var focus: Array = [] # per side: the enemy side its commander is going after (-1 = any)
var stats := {"built": Cfg.zeros(), "lost": Cfg.zeros(), "kills": Cfg.zeros()}
var events: Array = [] # [kind, data] drained by the view each frame
var hazards: Hazards
var _next_id := 1000
var _day_t := 0.0
var _by_id := {}
var _base_cd := {}
var _out := {} # sides already eliminated
var dominant := -1 # side counting down to a dominance victory
var dominance_t := 0.0


func _init(m: GameMap, seed: int) -> void:
	map = m
	rng = GRng.new(seed ^ 0x9E3779B9)
	for i in Cfg.SIDES:
		var r := Cfg.empty_res()
		r.general = Cfg.START_GENERAL
		res.append(r)
		income_mul.append(1.0)
		spared.append({})
		focus.append(-1)
	hazards = Hazards.new(self)


func emit(kind: String, data := {}) -> void:
	events.append([kind, data])


func robot(id: int) -> GData.Robot:
	var r: GData.Robot = _by_id.get(id)
	return r if r and r.alive else null


func structure(id: int) -> GData.Struct:
	for s in map.structures:
		if s.id == id:
			return s
	return null


func alive_count(side: int) -> int:
	var n := 0
	for r in robots:
		if r.alive and r.side == side:
			n += 1
	return n


func bases_of(side: int) -> Array:
	return map.structures.filter(func(s): return s.kind == "base" and s.owner == side)


## Factory types `side` holds: these licence advanced parts.
func licences(side: int) -> Dictionary:
	var out := {}
	for s in map.structures:
		if s.kind == "factory" and s.owner == side:
			out[s.ftype] = true
	return out


## Sides that still hold a base.
func alive_sides() -> Array:
	var out: Array = []
	for i in Cfg.SIDES:
		if not bases_of(i).is_empty():
			out.append(i)
	return out


func towers_of(side: int) -> int:
	return map.structures.filter(func(s): return s.tower and s.owner == side).size()


## Upgrade a citadel turret. Returns "" or the reason it cannot.
func upgrade_gun(side: int, base_id: int) -> String:
	var b := structure(base_id)
	if b == null or b.kind != "base" or b.owner != side:
		return "Not your base"
	if b.gun_level >= Cfg.GUN_LEVELS.size():
		return "Turret fully upgraded"
	var cost: float = Cfg.GUN_LEVELS[b.gun_level].cost
	if res[side].general < cost:
		return "Need %d credits" % cost
	res[side].general -= cost
	b.gun_level += 1
	emit("upgrade", {"id": b.id, "side": side, "level": b.gun_level})
	return ""


## Why a tower cannot go up on this factory, or "" when it can.
func tower_block(side: int, f: GData.Struct) -> String:
	if f == null or f.kind != "factory" or f.owner != side:
		return "Only on your own factory"
	if f.tower:
		return "Tower already built"
	if towers_of(side) >= Cfg.TOWER_CAP:
		return "Tower limit %d reached" % Cfg.TOWER_CAP
	var r: Dictionary = res[side]
	var cannon_short := maxf(0.0, Cfg.TOWER.cannon - r.cannon)
	if r.general < Cfg.TOWER.credits + cannon_short * Cfg.PART_MARKUP:
		return "Need %d credits" % ceili(Cfg.TOWER.credits + cannon_short * Cfg.PART_MARKUP)
	return ""


func build_tower(side: int, f: GData.Struct) -> String:
	var why := tower_block(side, f)
	if why != "":
		return why
	var r: Dictionary = res[side]
	var use := minf(r.cannon, Cfg.TOWER.cannon)
	r.cannon -= use
	r.general -= Cfg.TOWER.credits + (Cfg.TOWER.cannon - use) * Cfg.PART_MARKUP
	f.tower = true
	emit("tower", {"id": f.id, "side": side})
	return ""


## Build at one of `side`'s bases. Returns the robot or an error string.
func build(side: int, d: GDesign, base_id: int):
	if winner != -1:
		return "Game over"
	if not Cfg.is_valid(d):
		return "Needs a weapon"
	var base := structure(base_id)
	if base == null or base.owner != side or base.kind != "base":
		return "Not your base"
	var need := Cfg.missing_licences(d, licences(side))
	if not need.is_empty():
		return "Needs a %s factory" % Cfg.PART_LABELS[need[0]]
	if alive_count(side) >= Cfg.ROBOT_CAP:
		return "Unit cap (%d)" % Cfg.ROBOT_CAP
	if not Cfg.can_afford(res[side], d):
		return "Not enough resources"
	var spot := _spawn_spot(base, d)
	if is_nan(spot.x):
		return "Base exit blocked"
	Cfg.pay(res[side], d)
	var st := Cfg.stats(d)
	var r := GData.Robot.new()
	r.id = _next_id
	_next_id += 1
	r.side = side
	r.design = d.copy()
	r.x = spot.x
	r.z = spot.y
	r.px = r.x
	r.pz = r.z
	r.heading = -PI / 2 if side == 0 else PI / 2
	r.turret = r.heading
	r.hp = st.max_hp
	r.max_hp = st.max_hp
	r.speed = st.speed
	r.cooldowns.resize(d.weapons.size())
	r.cooldowns.fill(0.5)
	r.last = r.pos()
	r.born_at = time
	robots.append(r)
	_by_id[r.id] = r
	stats.built[side] += 1
	emit("built", {"id": r.id, "side": side})
	return r


func _spawn_spot(base: GData.Struct, d: GDesign) -> Vector2:
	var best := Vector2(NAN, NAN)
	var best_score := -INF
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if maxi(absi(dx), absi(dy)) < 1:
				continue
			var t := map.nearest_passable(base.tx + dx, base.ty + dy, d.chassis, 0)
			if t.x < 0:
				continue
			var c := Vector2(t.x + 0.5, t.y + 0.5)
			var near := INF
			for r in robots:
				if r.alive:
					near = minf(near, r.pos().distance_to(c))
			var score := near + rng.next() * 0.1
			if score > best_score:
				best_score = score
				best = c
	return best


func set_order(r: GData.Robot, o: GData.Order) -> void:
	if not r.alive:
		return
	r.order = o
	r.goal = Vector2(NAN, NAN)
	r.goal_structure = -1
	r.path = PackedVector2Array()
	r.think_t = 0.0
	r.repath_t = 0.0


func kill(r: GData.Robot, killer := -1) -> void:
	if not r.alive:
		return
	var k := robot(killer) if killer >= 0 else null
	if k and k.side != r.side:
		award(k, "combat")
		stats.kills[k.side] += 1
	r.alive = false
	r.hp = 0.0
	stats.lost[r.side] += 1
	emit("death", {"id": r.id, "x": r.x, "z": r.z, "side": r.side})


## Counts a kill or a finished capture and announces a new rank.
func award(r: GData.Robot, kind: String) -> void:
	var before := r.combat_rank() if kind == "combat" else r.capture_rank()
	if kind == "combat":
		r.kills += 1
	else:
		r.captures += 1
	var after := r.combat_rank() if kind == "combat" else r.capture_rank()
	if after > before:
		emit("rank", {"id": r.id, "side": r.side, "kind": kind, "rank": after})


func step() -> void:
	if winner != -1:
		return
	var dt := Cfg.TICK
	time += dt
	_day_t += dt
	if _day_t >= Cfg.DAY_SECONDS:
		_day_t -= Cfg.DAY_SECONDS
		day += 1
		Economy.pay_income(self)
		emit("day", {"day": day})
	for r in robots:
		r.px = r.x
		r.pz = r.z
	for r in robots:
		if r.alive:
			Robots.update(self, r, dt)
	Robots.separate(self)
	hazards.update(dt)
	Combat.update_projectiles(self, dt)
	Combat.base_defense(self, dt, _base_cd)
	Economy.update_capture(self, dt)
	if robots.size() > 64:
		robots = robots.filter(func(r): return r.alive)
		for id in _by_id.keys():
			if not _by_id[id].alive:
				_by_id.erase(id)
	_check_winner()


## A side without bases loses its army (the robots power down) and its
## factories fall neutral, so the survivors fight over them.
func _eliminate(sd: int) -> void:
	_out[sd] = true
	for r in robots:
		if r.alive and r.side == sd:
			kill(r)
	for s in map.structures:
		if s.owner == sd:
			s.owner = -1
			s.tower = false
			emit("capture", {"id": s.id, "owner": -1, "prev": sd})
	emit("eliminated", {"side": sd})


## A side holding DOMINANCE_SHARE of all structures for DOMINANCE_TIME wins,
## so a lopsided match cannot drag on around one stubborn citadel.
func _dominance() -> void:
	var count := Cfg.zeros()
	for s in map.structures:
		if s.owner >= 0:
			count[s.owner] += 1
	var lead := -1
	for sd in Cfg.SIDES:
		if count[sd] >= map.structures.size() * Cfg.DOMINANCE_SHARE:
			lead = sd
	if lead != dominant:
		if dominant != -1:
			emit("dominance", {"side": dominant, "phase": "lost"})
		dominant = lead
		dominance_t = 0.0
		if lead != -1:
			emit("dominance", {"side": lead, "phase": "start"})
	elif lead != -1:
		dominance_t += Cfg.TICK
		if dominance_t >= Cfg.DOMINANCE_TIME:
			winner = lead


## The match ends when one side holds every remaining base, or when the
## player (side 0) has lost all of theirs.
func _check_winner() -> void:
	var alive := alive_sides()
	for sd in Cfg.SIDES:
		if not alive.has(sd) and not _out.has(sd):
			_eliminate(sd)
	_dominance()
	if alive.size() == 1:
		winner = alive[0]
	elif not alive.has(0):
		var best: int = alive[0]
		for sd in alive:
			if bases_of(sd).size() > bases_of(best).size():
				best = sd
		winner = best


func day_progress() -> float:
	return _day_t / Cfg.DAY_SECONDS
