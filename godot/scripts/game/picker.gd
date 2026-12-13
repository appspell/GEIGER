class_name Picker
extends RefCounted
## Screen-space picking: which robot or structure is under a tap, and where
## the tap ray meets the terrain (not a flat plane, so hills pick correctly).


## Ray against the heightfield; returns NAN vector on a miss.
static func ground(cam: Camera3D, hf: Heightfield, sp: Vector2) -> Vector3:
	var o := cam.project_ray_origin(sp)
	var d := cam.project_ray_normal(sp)
	var t := 0.0
	var prev := 0.0
	while t < 400.0:
		var p := o + d * t
		if p.y <= hf.at(p.x, p.z):
			var lo := prev
			var hi := t
			for i in 8:
				var mid := (lo + hi) * 0.5
				var q := o + d * mid
				if q.y <= hf.at(q.x, q.z):
					hi = mid
				else:
					lo = mid
			return o + d * hi
		prev = t
		t += 0.4
	return Vector3(NAN, NAN, NAN)


## Nearest live robot whose body projects within `radius` canvas units.
static func robot(cam: Camera3D, w: World, hf: Heightfield, sp: Vector2, radius: float) -> GData.Robot:
	var best: GData.Robot = null
	var bd := radius
	for r in w.robots:
		if not r.alive:
			continue
		var p := Vector3(r.x, hf.ground(r.x, r.z) + 0.7, r.z)
		if cam.is_position_behind(p):
			continue
		var d := cam.unproject_position(p).distance_to(sp)
		# own robots win ties so a crowded tap selects rather than attacks
		if r.side == 0:
			d *= 0.85
		if d < bd:
			bd = d
			best = r
	return best


static func structure(cam: Camera3D, w: World, hf: Heightfield, sp: Vector2, radius: float, g: Vector3) -> GData.Struct:
	var best: GData.Struct = null
	var bd := radius
	for s in w.map.structures:
		var c: Vector2 = s.center()
		var p := Vector3(c.x, hf.at(c.x, c.y) + 0.9, c.y)
		if cam.is_position_behind(p):
			continue
		var d := cam.unproject_position(p).distance_to(sp)
		if not is_nan(g.x) and Vector2(g.x, g.z).distance_to(c) < (1.6 if s.kind == "base" else 1.2):
			d = minf(d, radius * 0.5)
		if d < bd:
			bd = d
			best = s
	return best
