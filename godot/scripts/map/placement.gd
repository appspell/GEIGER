class_name Placement
extends RefCounted
## Places structures in groups of four, one per quarter-turn of the map, so
## every commander gets the same layout. The player's home is in the
## bottom-left corner; one factory of each kind sits in every backyard;
## neutral bases and bonus factories lie between neighbouring homes.


static func place(m: GameMap, rng: GRng) -> Array:
	var placed: Array = [] # [Vector2i, radius]
	var out: Array = []
	var next_id := [1]
	var orbit := func(p: Vector2i) -> Array: return [p, m.rot(p, 1), m.rot(p, 2), m.rot(p, 3)]

	var free := func(p: Vector2i, r: float) -> bool:
		var imgs: Array = orbit.call(p)
		for i in range(1, 4):
			if Vector2(p).distance_to(Vector2(imgs[i])) < r * 2:
				return false
		for o in placed:
			var rr := maxf(r, o[1])
			for q in imgs:
				if Vector2(o[0]).distance_to(Vector2(q)) < rr:
					return false
		return true

	## owners/homes: -1 for neutral, or "own" to give each copy to its corner.
	var add := func(p: Vector2i, r: float, kind: String, own: bool, ftype := "") -> void:
		var imgs: Array = orbit.call(p)
		for k in 4:
			placed.append([imgs[k], r])
			var s := GData.Struct.new()
			s.id = next_id[0]
			next_id[0] += 1
			s.kind = kind
			s.ftype = ftype
			var c: Vector2i = imgs[k]
			s.tx = c.x
			s.ty = c.y
			s.owner = k if own else -1
			s.home = k if own else -1
			out.append(s)

	var sample := func(test: Callable, r: float) -> Vector2i:
		for i in 600:
			var p := Vector2i(rng.range_i(4, m.w - 5), rng.range_i(4, m.h - 5))
			if test.call(p) and free.call(p, r):
				return p
		return Vector2i(-1, -1)

	var home: Vector2i = sample.call(func(p: Vector2i) -> bool: return p.x <= m.w * 0.22 and p.y >= m.h * 0.78 and p.y <= m.h - 6 and p.x >= 5, 12.0)
	if home.x < 0:
		return []
	add.call(home, 12.0, "base", true)
	var homes: Array = orbit.call(home)
	var D := Vector2(home).distance_to(Vector2(homes[1])) # to a neighbour
	var dP := func(p: Vector2i) -> float: return Vector2(p).distance_to(Vector2(home))
	var dE := func(p: Vector2i) -> float:
		var best := INF
		for i in range(1, 4):
			best = minf(best, Vector2(p).distance_to(Vector2(homes[i])))
		return best

	# neutral bases between neighbours, a bit closer to the map centre
	var p0: Vector2i = sample.call(func(q: Vector2i) -> bool:
		var a: float = dP.call(q)
		var b: float = dE.call(q)
		return a >= D * 0.35 and b / a > 0.85 and b / a < 1.3, 10.0)
	if p0.x < 0:
		return []
	add.call(p0, 10.0, "base", false)

	var kinds: Array = Cfg.FACTORY_KINDS.duplicate()
	for i in range(kinds.size() - 1, 0, -1):
		var j := int(rng.next() * (i + 1))
		var t = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = t
	for k in kinds:
		var p: Vector2i = sample.call(func(q: Vector2i) -> bool:
			var a: float = dP.call(q)
			return a >= 6 and a <= D * 0.42 and a < dE.call(q) * 0.6, 6.0)
		if p.x < 0:
			return []
		add.call(p, 6.0, "factory", false, k)

	for i in rng.range_i(1, 2):
		var p: Vector2i = sample.call(func(q: Vector2i) -> bool:
			var r: float = dP.call(q) / dE.call(q)
			return dP.call(q) >= D * 0.3 and r > 0.75 and r < 1.0, 6.0)
		if p.x < 0:
			return []
		add.call(p, 6.0, "factory", false, rng.pick(Cfg.FACTORY_KINDS))
	return out
