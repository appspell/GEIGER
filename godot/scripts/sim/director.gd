class_name Director
extends RefCounted
## Adaptive difficulty: eases when the player struggles or is stuck, ramps up
## quickly while the player is ahead. The player is compared with the average
## enemy commander, so three rivals do not read as "the player is losing".

var skill := 0.2
var trend := 0
var stuck := false
var adaptive := true
var _w: World
var _t := 0.0
var _last_built := 0
var _last_build_time := 0.0


func _init(w: World, is_adaptive: bool, fixed := 0.25) -> void:
	_w = w
	adaptive = is_adaptive
	skill = 0.35 if is_adaptive else fixed


func tuning() -> Dictionary:
	var s := clampf(skill, 0.0, 1.0)
	return {
		"income": 0.35 + 1.05 * s,
		"think": 4.2 - 3.2 * s,
		"aggression": 0.05 + 0.6 * s,
		# a floor so a merciful AI can still fight the other AIs
		"cap": int(round(10 + 6 * s)),
		"wave": 4 + int(round(4 * s)), # robots massed before an assault
		"max_tier": 3 + int(round(6 * s)),
		"capture_bots": 2 + int(round(3 * s)),
		"peaceful": _w.day < 24 - 17 * s,
		"spare_home": s < 0.15,
	}


## Player performance in 0..1 (0.5 = even).
func performance() -> float:
	var rivals := float(maxi(1, _w.alive_sides().size() - 1))
	var p := 0.0
	var e := 0.0
	for s in _w.map.structures:
		var v := 3.0 if s.kind == "base" else 1.0
		if s.owner == 0:
			p += v
		elif s.owner > 0:
			e += v
	e /= rivals
	var share := p / (p + e if p + e > 0 else 1.0)
	var ap := 0.0
	var ae := 0.0
	for r in _w.robots:
		if r.alive:
			if r.side == 0:
				ap += Cfg.design_total(r.design)
			else:
				ae += Cfg.design_total(r.design)
	ae /= rivals
	var army := (ap + 10.0) / (ap + ae + 20.0)
	var kills: float = (_w.stats.kills[0] + 1.0) / (_w.stats.kills[0] + _w.stats.lost[0] + 2.0)
	return share * 0.5 + army * 0.3 + kills * 0.2


func update(dt: float) -> void:
	if not adaptive:
		return
	if _w.stats.built[0] != _last_built:
		_last_built = _w.stats.built[0]
		_last_build_time = _w.time
	_t -= dt
	if _t > 0.0:
		return
	_t = 2.0
	stuck = _w.alive_count(0) == 0 and _w.res[0].general >= Cfg.CHASSIS.walker.cost + 5 and _w.time - _last_build_time > 20.0
	var perf := performance()
	var d := 0.0
	if stuck:
		d = -0.06
	elif perf < 0.38:
		d = -0.05 * (1.0 + (0.38 - perf) * 4.0)
	elif perf < 0.48:
		d = -0.015
	elif perf > 0.6:
		d = 0.045 * (1.0 + (perf - 0.6) * 5.0)
	elif perf > 0.52:
		d = 0.02
	var ceiling := minf(1.0, 0.5 + _w.day * 0.05)
	skill = clampf(skill + d, 0.0, ceiling)
	trend = 1 if d > 0.004 else (-1 if d < -0.004 else 0)
