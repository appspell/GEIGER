class_name Orders
extends RefCounted
## Turns a robot's standing order into a navigation goal.


static func think(w: World, r: GData.Robot) -> void:
	var o := r.order
	match o.kind:
		"hold":
			Robots.set_goal(r, Vector2(NAN, NAN))
			r.goal_structure = -1
		"move":
			if Vector2(o.x, o.z).distance_to(r.pos()) < 0.5:
				r.order = GData.Order.make("hold")
				Robots.set_goal(r, Vector2(NAN, NAN))
			else:
				Robots.set_goal(r, Vector2(o.x, o.z))
		"capture":
			_capture(w, r, false)
		"assault":
			_capture(w, r, true)
		"hunt":
			_hunt(w, r)
		"guard":
			_guard(w, r)


static func _hunt(w: World, r: GData.Robot) -> void:
	var t := w.robot(r.order.target_id) if r.order.target_id >= 0 else null
	if t == null:
		r.order.target_id = -1
		t = Combat.nearest_enemy(w, r)
	if t == null:
		r.order = GData.Order.make("assault")
		_capture(w, r, true)
		return
	r.goal_structure = -1
	Robots.set_goal(r, t.pos())


static func _guard(w: World, r: GData.Robot) -> void:
	if is_nan(r.order.x):
		var best: GData.Struct = null
		var bd := INF
		for s in w.bases_of(r.side):
			var d: float = s.center().distance_to(r.pos())
			if d < bd:
				bd = d
				best = s
		if best == null:
			r.order = GData.Order.make("hunt")
			return
		r.order.x = best.tx + 0.5
		r.order.z = best.ty + 0.5
	var anchor := Vector2(r.order.x, r.order.z)
	var threat: GData.Robot = null
	var td := INF
	for e in w.robots:
		if e.alive and e.side != r.side and e.pos().distance_to(anchor) < 8.0:
			var d: float = e.pos().distance_to(r.pos())
			if d < td:
				td = d
				threat = e
	if threat:
		Robots.set_goal(r, threat.pos())
	elif anchor.distance_to(r.pos()) > 3.5:
		var a := fmod(r.id * 2.399, TAU)
		var p := w.map.nearest_passable(int(floor(anchor.x + cos(a) * 2.5)), int(floor(anchor.y + sin(a) * 2.5)), r.design.chassis, 3)
		Robots.set_goal(r, Vector2(p.x + 0.5, p.y + 0.5) if p.x >= 0 else Vector2(NAN, NAN))
	else:
		Robots.set_goal(r, Vector2(NAN, NAN))


static func _capture(w: World, r: GData.Robot, assault: bool) -> void:
	var enemy: int = w.focus[r.side]
	var s := w.structure(r.order.target_id) if r.order.target_id >= 0 else null
	if s and s.owner == r.side:
		r.order.target_id = -1
		s = null
	if s == null:
		var cur := w.structure(r.goal_structure) if r.goal_structure >= 0 else null
		if cur and cur.owner != r.side and _near(r, cur):
			s = cur
		else:
			s = _choose(w, r, assault, enemy)
	if s == null:
		r.order = GData.Order.make("hunt" if Combat.nearest_enemy(w, r) else "guard")
		return
	if r.goal_structure != s.id:
		r.goal_structure = s.id
		Robots.set_goal(r, _pad_point(w, r, s))
	elif _near(r, s):
		Robots.set_goal(r, Vector2(NAN, NAN))
	elif not r.has_goal():
		Robots.set_goal(r, _pad_point(w, r, s))


static func _near(r: GData.Robot, s: GData.Struct) -> bool:
	return s.center().distance_to(r.pos()) < Economy.capture_radius(s) * 0.95


static func _choose(w: World, r: GData.Robot, assault: bool, enemy: int) -> GData.Struct:
	var best: GData.Struct = null
	var bs := INF
	for s in w.map.structures:
		if s.owner == r.side or w.spared[r.side].has(s.id):
			continue
		if assault and (s.owner == -1 or (enemy >= 0 and s.owner != enemy) or s.kind != "base"):
			continue # an assault goes for bases: that is how a rival is beaten
		var score: float = s.center().distance_to(r.pos())
		if assault:
			score *= 0.6 if s.kind == "base" else 1.0
		else:
			score *= (1.1 if s.owner == -1 else 1.6) if s.kind == "base" else 1.0
		for a in w.robots:
			if a.alive and a.side == r.side and a.id != r.id and a.goal_structure == s.id:
				score += 6.0
		if score < bs:
			bs = score
			best = s
	if best == null and assault and enemy >= 0:
		return _choose(w, r, true, -1) # focused enemy has no base left: any enemy base
	if best == null and assault:
		return _choose(w, r, false, -1)
	return best


static func _pad_point(w: World, r: GData.Robot, s: GData.Struct) -> Vector2:
	var R := Economy.capture_radius(s) * 0.55
	var c := s.center()
	var a := atan2(r.z - c.y, r.x - c.x) + ((r.id % 5) - 2) * 0.5
	var p := w.map.nearest_passable(int(floor(c.x + cos(a) * R)), int(floor(c.y + sin(a) * R)), r.design.chassis, 2)
	return Vector2(p.x + 0.5, p.y + 0.5) if p.x >= 0 else Vector2(NAN, NAN)
