class_name Hazards
extends RefCounted
## Rare natural disasters, deterministic like the rest of the simulation.
## Never in the first minutes, then one every few minutes, always announced
## before it starts so players can react. Home bases are never the target.
##   storm: lightning strikes a region; each strike is marked 1.5 s ahead.
##   tremor: the ground shakes a region; robots crawl, half-done captures reset.
##   blizzard (or dust storm off the winter side): everyone is slower and
##   sees less far, so weapon ranges shrink.

const FIRST_AT := 180.0
const GAP_MIN := 120.0
const GAP_MAX := 240.0
const WARN := 6.0
const STRIKE_DMG := 5.0
const STRIKE_R := 1.3

var w: World
var next_at := FIRST_AT
var active := {} # kind, x, z, r, t_end, started
var _strike_t := 0.0
var _pending: Array = [] # [x, z, t]


func _init(world: World) -> void:
	w = world


func speed_mul(p: Vector2) -> float:
	if not active.get("started", false):
		return 1.0
	match active.kind:
		"blizzard":
			return 0.7
		"tremor":
			return 0.35 if p.distance_to(Vector2(active.x, active.z)) < active.r else 1.0
	return 1.0


func range_mul() -> float:
	return 0.75 if active.get("started", false) and active.kind == "blizzard" else 1.0


func update(dt: float) -> void:
	if active.is_empty():
		if w.time >= next_at:
			_announce()
		return
	if not active.started:
		if w.time >= active.t_start:
			active.started = true
			w.emit("hazard", {"kind": active.kind, "phase": "start", "x": active.x, "z": active.z, "r": active.r})
		return
	match active.kind:
		"storm":
			_storm(dt)
		"tremor":
			_tremor()
	if w.time >= active.t_end:
		w.emit("hazard", {"kind": active.kind, "phase": "end", "x": active.x, "z": active.z, "r": active.r})
		active = {}
		_pending.clear()
		next_at = w.time + GAP_MIN + w.rng.next() * (GAP_MAX - GAP_MIN)


func _announce(forced := "", at := Vector2(NAN, NAN)) -> void:
	var roll := w.rng.next()
	var kind := "storm" if roll < 0.4 else ("tremor" if roll < 0.7 else "blizzard")
	var spot := _spot()
	if forced != "":
		kind = forced
		spot = at
	var dur: float = {"storm": 16.0, "tremor": 8.0, "blizzard": 28.0}[kind]
	active = {"kind": kind, "x": spot.x, "z": spot.y, "r": 7.0 if kind == "storm" else 8.0,
		"t_start": w.time + WARN, "t_end": w.time + WARN + dur, "started": false}
	w.emit("hazard", {"kind": kind, "phase": "warn", "x": spot.x, "z": spot.y, "r": active.r})


## A point in the contested band, away from both home bases.
## Debug: start a given hazard at a point right away (after the warning).
func force(kind: String, at: Vector2) -> void:
	_announce(kind, at)


func _spot() -> Vector2:
	var homes: Array = w.map.structures.filter(func(s): return s.home >= 0)
	for i in 20:
		var p := Vector2(w.map.w * (0.2 + w.rng.next() * 0.6), w.map.h * (0.2 + w.rng.next() * 0.6))
		var ok := true
		for h in homes:
			if p.distance_to(h.center()) < 12.0:
				ok = false
		if ok:
			return p
	return Vector2(w.map.w, w.map.h) * 0.5


func _storm(dt: float) -> void:
	_strike_t -= dt
	if _strike_t <= 0.0:
		_strike_t = 0.9 + w.rng.next() * 0.6
		var a := w.rng.next() * TAU
		var d: float = sqrt(w.rng.next()) * active.r
		# half of the bolts seek a robot in the region, so standing still is risky
		var targets: Array = w.robots.filter(func(r): return r.alive and r.pos().distance_to(Vector2(active.x, active.z)) < active.r)
		var p := Vector2(active.x + cos(a) * d, active.z + sin(a) * d)
		if not targets.is_empty() and w.rng.next() < 0.5:
			var t: GData.Robot = targets[int(w.rng.next() * targets.size()) % targets.size()]
			p = t.pos()
		_pending.append([p.x, p.y, w.time + 1.5])
		w.emit("strike_warn", {"x": p.x, "z": p.y, "r": STRIKE_R})
	for i in range(_pending.size() - 1, -1, -1):
		var s: Array = _pending[i]
		if w.time < s[2]:
			continue
		_pending.remove_at(i)
		w.emit("strike", {"x": s[0], "z": s[1], "r": STRIKE_R})
		for r in w.robots:
			if r.alive and r.pos().distance_to(Vector2(s[0], s[1])) <= STRIKE_R:
				Combat.damage(w, r, STRIKE_DMG)


func _tremor() -> void:
	var c := Vector2(active.x, active.z)
	for s in w.map.structures:
		if s.cap_side != -1 and s.center().distance_to(c) < active.r:
			s.progress = 0.0
			s.cap_side = -1
