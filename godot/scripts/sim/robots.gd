class_name Robots
extends RefCounted
## Per-robot update: firing, fusion trigger, thinking, steering and unsticking.


static func set_goal(r: GData.Robot, g: Vector2) -> void:
	if is_nan(g.x):
		r.goal = Vector2(NAN, NAN)
		r.path = PackedVector2Array()
		return
	if not r.has_goal() or g.distance_to(r.goal) > 0.9:
		r.goal = g
		r.path = PackedVector2Array()
		r.repath_t = 0.0


static func update(w: World, r: GData.Robot, dt: float) -> void:
	Combat.fire(w, r, dt)
	if r.design.core and _should_detonate(w, r):
		Combat.detonate(w, r)
		return
	r.think_t -= dt
	if r.think_t <= 0.0:
		r.think_t = 0.4 + w.rng.next() * 0.3
		Orders.think(w, r)
	var k := r.order.kind
	var engaged := r.target != -1 and (k == "hunt" or k == "guard" or k == "hold")
	if r.has_goal() and not engaged:
		_move(w, r, dt)
	var aim := r.heading
	var t := w.robot(r.target) if r.target != -1 else null
	if t:
		aim = atan2(t.z - r.z, t.x - r.x)
	r.turret = _turn(r.turret, aim, 6.0 * dt)
	r.stuck_t += dt
	if r.stuck_t > 1.5:
		if r.has_goal() and not engaged and r.pos().distance_to(r.last) < 0.2:
			r.path = PackedVector2Array()
			r.repath_t = 0.0
			var a := w.rng.next() * TAU
			var n := r.pos() + Vector2(cos(a), sin(a)) * 0.3
			if w.map.passable_world(n, r.design.chassis):
				r.x = n.x
				r.z = n.y
		r.stuck_t = 0.0
		r.last = r.pos()


static func _should_detonate(w: World, r: GData.Robot) -> bool:
	if r.detonate:
		return true
	var near := 0
	for e in w.robots:
		if e.alive and e.side != r.side and e.pos().distance_to(r.pos()) < 2.6:
			near += 1
	if near >= 3 or (near >= 1 and r.hp < r.max_hp * 0.4):
		return true
	var s := w.structure(r.goal_structure) if r.goal_structure >= 0 else null
	return s != null and s.owner != -1 and s.owner != r.side and s.center().distance_to(r.pos()) < 2.2


static func _move(w: World, r: GData.Robot, dt: float) -> void:
	var m := w.map
	var ch := r.design.chassis
	if r.goal.distance_to(r.pos()) < 0.25:
		set_goal(r, Vector2(NAN, NAN))
		return
	r.repath_t -= dt
	if r.path.is_empty() or r.repath_t <= 0.0:
		var p := m.find_path(r.pos(), r.goal, ch)
		if p.is_empty():
			var alt := m.nearest_passable(int(floor(r.goal.x)), int(floor(r.goal.y)), ch, 4)
			if alt.x >= 0:
				r.goal = Vector2(alt.x + 0.5, alt.y + 0.5)
				p = m.find_path(r.pos(), r.goal, ch)
		if p.is_empty():
			set_goal(r, Vector2(NAN, NAN))
			return
		r.path = p
		r.path_idx = 0
		r.repath_t = 4.0 + w.rng.next() * 2.0
	while r.path_idx < r.path.size() and r.path[r.path_idx].distance_to(r.pos()) < 0.2:
		r.path_idx += 1
	if r.path_idx >= r.path.size():
		set_goal(r, Vector2(NAN, NAN))
		return
	var wp := r.path[r.path_idx]
	var d := wp - r.pos()
	var dist := d.length()
	var want := atan2(d.y, d.x)
	r.heading = _turn(r.heading, want, (4.0 if ch == "tracks" else 8.0) * dt)
	var align := maxf(0.0, cos(ang_diff(r.heading, want)))
	var v := r.speed * m.speed_mul(r.pos(), ch) * w.hazards.speed_mul(r.pos()) * (align * align if ch == "tracks" else 0.4 + 0.6 * align)
	var step := minf(dist, v * dt)
	var n := r.pos() + d / dist * step
	if m.passable_world(n, ch):
		r.x = n.x
		r.z = n.y
	elif m.passable_world(Vector2(n.x, r.z), ch):
		r.x = n.x
	elif m.passable_world(Vector2(r.x, n.y), ch):
		r.z = n.y
	else:
		r.repath_t = 0.0


## Soft separation so robots don't stack; never pushes into impassable tiles.
static func separate(w: World) -> void:
	var rs := w.robots.filter(func(r): return r.alive)
	var R := 0.62
	for i in rs.size():
		for j in range(i + 1, rs.size()):
			var a: GData.Robot = rs[i]
			var b: GData.Robot = rs[j]
			var d := b.pos() - a.pos()
			var l2 := d.length_squared()
			if l2 >= R * R:
				continue
			var l := sqrt(l2)
			if l < 0.0001:
				d = Vector2(cos(a.id), sin(a.id))
				l = 1.0
			var push := (R - minf(l, R)) * 0.25
			var nv := d / l * push
			_try_move(w, a, -nv)
			_try_move(w, b, nv)


static func _try_move(w: World, r: GData.Robot, d: Vector2) -> void:
	var n := r.pos() + d
	if w.map.passable_world(n, r.design.chassis):
		r.x = n.x
		r.z = n.y


static func ang_diff(a: float, b: float) -> float:
	return wrapf(b - a, -PI, PI)


static func _turn(a: float, b: float, max_step: float) -> float:
	return a + clampf(ang_diff(a, b), -max_step, max_step)
