class_name Commander
extends RefCounted
## Computer commander: builds robots and hands out orders, tuned by the Director.

const FIXED_SKILL := {"easy": 0.08, "normal": 0.5, "hard": 0.95, "adaptive": 0.2}

var side := 1
var level := "adaptive"
var director: Director
var _w: World
var _t := 0.0
var _review_t := 0.0
var _planned: GDesign = null
var _waited := 0.0
var _templates: Array = []


func _init(w: World, s: int, lvl := "adaptive") -> void:
	_w = w
	side = s
	level = lvl
	director = Director.new(w, lvl == "adaptive", FIXED_SKILL[lvl])
	# weakest first; the director unlocks more tiers as skill rises
	_templates = [
		[GDesign.make("walker", ["cannon"]), 0, 3],
		[GDesign.make("hover", ["cannon"]), 0, 2],
		[GDesign.make("walker", ["rocket"]), 2, 2],
		[GDesign.make("tracks", ["cannon", "rocket"]), 4, 3],
		[GDesign.make("hover", ["laser"]), 5, 2],
		[GDesign.make("tracks", ["laser", "rocket"], false, true), 8, 3],
		[GDesign.make("walker", ["cannon", "laser"], false, true), 7, 2],
		[GDesign.make("tracks", ["cannon", "rocket", "laser"], false, true), 12, 2],
		[GDesign.make("hover", [], true), 10, 1],
	]


func update(dt: float) -> void:
	director.update(dt)
	_t -= dt
	_review_t -= dt
	if _t > 0.0:
		return
	var tune := director.tuning()
	_w.income_mul[side] = tune.income
	var spared: Dictionary = _w.spared[side]
	spared.clear()
	if tune.spare_home or director.stuck:
		for s in _w.map.structures:
			if s.home == 0 and side != 0: # mercy is for the human player only
				spared[s.id] = true
	_t = tune.think
	_waited += tune.think
	_try_build(tune)
	_defend(tune)
	if _review_t <= 0.0:
		_review_t = 6.0
		_pick_focus(tune)
		_review(tune)


## Chooses which enemy to go after: the weakest nearby rival, except that a
## human who is ahead draws everyone's attention.
func _pick_focus(tune: Dictionary) -> void:
	var mine := _w.bases_of(side)
	if mine.is_empty():
		return
	var me: Vector2 = mine[0].center()
	var best := -1
	var best_score := -INF
	for e in _w.alive_sides():
		if e == side:
			continue
		var strength := 0.0
		var near := INF
		for s in _w.map.structures:
			if s.owner == e:
				strength += 3.0 if s.kind == "base" else 1.0
				near = minf(near, s.center().distance_to(me))
		# vultures: finish the weakest neighbour so rivals drop out and the
		# match moves towards an end; a leading human draws extra fire
		var score := 1.0 / ((strength + 2.0) * (1.0 + near / 30.0))
		if e == 0 and director.performance() > 0.55:
			score *= 4.0
		if e == 0:
			# mercy for a struggling human; pressure on a leading one
			if tune.peaceful or tune.spare_home or director.stuck:
				score *= 0.05
			else:
				score *= 1.0 + tune.aggression * (1.5 if director.performance() > 0.55 else 0.6)
		if score > best_score:
			best_score = score
			best = e
	_w.focus[side] = best


## Spends spare credits on citadel turret marks and factory towers, mostly
## when under threat, so the computer defends like a player would.
func _defend(tune: Dictionary) -> void:
	var r: Dictionary = _w.res[side]
	var threatened := _threatened()
	for b in _w.bases_of(side):
		if b.gun_level >= Cfg.GUN_LEVELS.size():
			continue
		var cost: float = Cfg.GUN_LEVELS[b.gun_level].cost
		if (b == threatened and r.general >= cost + 8) or r.general >= cost + 60:
			_w.upgrade_gun(side, b.id)
			return
	if r.general < 50 or _w.rng.next() > tune.aggression:
		return
	for s in _w.map.structures:
		if s.kind == "factory" and s.owner == side and not s.tower:
			for e in _w.robots:
				if e.alive and e.side != side and e.pos().distance_to(s.center()) < 8.0:
					_w.build_tower(side, s)
					return


func _mine() -> Array:
	return _w.robots.filter(func(r): return r.alive and r.side == side)


func _pool(tune: Dictionary) -> Array:
	var lic := _w.licences(side)
	return _templates.slice(0, tune.max_tier).filter(func(t): return t[1] <= _w.day and (tune.max_tier > 7 or not t[0].core) and Cfg.missing_licences(t[0], lic).is_empty())


func _try_build(tune: Dictionary) -> void:
	var bases := _w.bases_of(side)
	if bases.is_empty() or _w.alive_count(side) >= mini(Cfg.ROBOT_CAP, tune.cap):
		return
	var res: Dictionary = _w.res[side]
	var pool := _pool(tune)
	if pool.is_empty():
		return
	if _planned == null:
		var sum := 0.0
		for t in pool:
			sum += t[2]
		var roll := _w.rng.next() * sum
		_planned = pool[0][0]
		for t in pool:
			roll -= t[2]
			if roll <= 0.0:
				_planned = t[0]
				break
		_waited = 0.0
	var d := _planned
	if not Cfg.missing_licences(d, _w.licences(side)).is_empty():
		_planned = null
		return
	if not Cfg.can_afford(res, d):
		if _waited < 25.0 and _mine().size() >= 2:
			return
		var ok := pool.filter(func(t): return Cfg.can_afford(res, t[0]))
		if ok.is_empty():
			return
		ok.sort_custom(func(a, b): return Cfg.design_total(a[0]) > Cfg.design_total(b[0]))
		d = ok[0][0]
	var r = _w.build(side, d, _pick_base(bases).id)
	if r is String:
		return
	_planned = null
	_w.set_order(r, GData.Order.make(_order_for(r, tune)))


func _pick_base(bases: Array) -> GData.Struct:
	var enemy_home: GData.Struct = null
	var target: int = _w.focus[side]
	for s in _w.map.structures:
		if s.kind == "base" and s.owner != side and s.owner >= 0 and (target < 0 or s.owner == target):
			enemy_home = s
	if enemy_home == null:
		return bases[0]
	var best: GData.Struct = bases[0]
	var bd := INF
	for b in bases:
		var d: float = b.center().distance_to(enemy_home.center())
		if d < bd:
			bd = d
			best = b
	return best


func _threatened() -> GData.Struct:
	for b in _w.bases_of(side):
		for e in _w.robots:
			if e.alive and e.side != side and e.pos().distance_to(b.center()) < 9.0:
				return b
	return null


func _order_for(r: GData.Robot, tune: Dictionary) -> String:
	if r.design.core:
		return "guard" if tune.peaceful else "assault"
	var mine := _mine()
	var count := func(k: String) -> int: return mine.filter(func(m): return m.id != r.id and m.order.kind == k).size()
	var open := _w.map.structures.filter(func(s): return s.owner == -1 or (not tune.peaceful and s.owner != side)).size()
	if count.call("capture") < mini(open, tune.capture_bots):
		return "capture"
	if _threatened() and count.call("guard") < 3:
		return "guard"
	if tune.peaceful and _w.focus[side] <= 0:
		return "guard" # holds back only when the human is the one in reach
	# stage at home until a full wave is ready; a few roam as hunters
	return "hunt" if _w.rng.next() < 0.2 else "guard"


## Re-task idle robots and pull defenders back when a base is attacked.
func _review(tune: Dictionary) -> void:
	var mine := _mine()
	for r in mine:
		if r.order.kind == "hold":
			_w.set_order(r, GData.Order.make(_order_for(r, tune)))
	var b := _threatened()
	if b:
		var guards := mine.filter(func(r): return r.order.kind == "guard").size()
		var helpers := mine.filter(func(r): return r.order.kind == "hunt" and not r.design.core)
		helpers.sort_custom(func(a, c): return a.pos().distance_to(b.center()) < c.pos().distance_to(b.center()))
		for r in helpers.slice(0, maxi(0, 2 - guards)):
			_w.set_order(r, GData.Order.make("guard", b.tx + 0.5, b.ty + 0.5))
	# send the staged wave together so it can break a defended citadel
	var staged := mine.filter(func(r): return r.order.kind == "guard" and not r.design.core)
	var may_attack: bool = not tune.peaceful or _w.focus[side] > 0
	var home_threat := _threatened()
	if home_threat:
		# two stay to defend the threatened base, the rest may still go
		staged.sort_custom(func(a, c): return a.pos().distance_to(home_threat.center()) < c.pos().distance_to(home_threat.center()))
		staged = staged.slice(2)
	if may_attack and staged.size() >= tune.wave:
		for r in staged:
			_w.set_order(r, GData.Order.make("assault"))
		for r in mine.filter(func(r): return r.design.core and r.order.kind == "guard"):
			_w.set_order(r, GData.Order.make("assault"))
