class_name UnitViews
extends Node3D
## Keeps one robot model per live robot, interpolated between sim ticks.

var world: World
var hf: Heightfield
var _views := {} # id -> {model, phase, last}


func sync(alpha: float, dt: float, t: float) -> void:
	var seen := {}
	for r in world.robots:
		if not r.alive:
			continue
		seen[r.id] = true
		var v: Dictionary = _views.get(r.id, {})
		if v.is_empty():
			var model := RobotFactory.build(r.design, r.side, world.factions[r.side])
			add_child(model.root)
			v = {"model": model, "phase": randf() * TAU, "last": Vector2(r.x, r.z), "speed": 0.0}
			_views[r.id] = v
		var x := lerpf(r.px, r.x, alpha)
		var z := lerpf(r.pz, r.z, alpha)
		var moved := Vector2(x, z).distance_to(v.last)
		v.last = Vector2(x, z)
		# smoothed so frame-time jitter does not stutter the legs
		var inst := moved / dt if dt > 0.0 else 0.0
		v.speed = lerpf(v.speed, inst, 1.0 - exp(-dt * 12.0)) if dt > 0.0 else 0.0
		var speed: float = v.speed
		# the gait advances by distance walked, so feet stay planted at any speed
		v.phase += moved / maxf(m_stride(v), 0.05) * TAU
		var m: Dictionary = v.model
		(m.root as Node3D).position = Vector3(x, hf.ground(x, z), z)
		(m.body as Node3D).rotation.y = -r.heading
		(m.turret as Node3D).rotation.y = -(r.turret - r.heading)
		RobotFactory.animate(m, t, speed, v.phase)
	for id in _views.keys():
		if not seen.has(id):
			_views[id].model.root.queue_free()
			_views.erase(id)


func m_stride(v: Dictionary) -> float:
	return float(v.model.get("stride", 1.0))


## Centre of the largest cluster of robots (for the demo camera).
func hotspot() -> Vector3:
	var best := Vector3.ZERO
	var best_n := -1
	for r in world.robots:
		if not r.alive:
			continue
		var n := 0
		for o in world.robots:
			if o.alive and Vector2(r.x, r.z).distance_to(Vector2(o.x, o.z)) < 6.0:
				n += 1
		if n > best_n:
			best_n = n
			best = Vector3(r.x, 0, r.z)
	return best
