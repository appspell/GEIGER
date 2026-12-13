class_name World
extends RefCounted
## Deterministic fixed-step simulation. Rendering reads it; it never reads rendering.

signal event(kind: String, data: Dictionary)

var map: GameMap
var rng: GRng
var robots: Array = [] # Array[GData.Robot]
var projectiles: Array = []
var res := [Cfg.empty_res(), Cfg.empty_res()]
var income_mul := [1.0, 1.0]
var time := 0.0
var day := 1
var winner := -1
var factions := ["ironmark", "stiltborn"]
var spared := [{}, {}] # structure ids each side must not target (adaptive mercy)
var stats := {"built": [0, 0], "lost": [0, 0]}
var events: Array = [] # [kind, data] drained by the view each frame
var hazards: Hazards
var _next_id := 1000
var _day_t := 0.0
var _by_id := {}
var _base_cd := {}


func _init(m: GameMap, seed: int) -> void:
	map = m
	rng = GRng.new(seed ^ 0x9E3779B9)
	res[0].general = Cfg.START_GENERAL
	res[1].general = Cfg.START_GENERAL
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
	if bases_of(0).is_empty():
		winner = 1
	elif bases_of(1).is_empty():
		winner = 0


func day_progress() -> float:
	return _day_t / Cfg.DAY_SECONDS
