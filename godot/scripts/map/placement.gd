class_name Placement
extends RefCounted
## Places structures in mirrored pairs (180° rotation). Player home in the
## bottom-left area, enemy home mirrors it; one factory of each kind per
## backyard; neutral bases and bonus factories where both homes are about
## equally far away.


static func place(m: GameMap, rng: GRng) -> Array:
	var placed: Array = [] # [Vector2i, radius]
	var out: Array = []
	var next_id := [1]
	var mir := func(p: Vector2i) -> Vector2i: return Vector2i(m.w - 1 - p.x, m.h - 1 - p.y)

	var free := func(p: Vector2i, r: float) -> bool:
		var q: Vector2i = mir.call(p)
		if Vector2(p).distance_to(Vector2(q)) < r * 2:
			return false
		for o in placed:
			var rr := maxf(r, o[1])
			if Vector2(o[0]).distance_to(Vector2(p)) < rr or Vector2(o[0]).distance_to(Vector2(q)) < rr:
				return false
		return true

	var add := func(p: Vector2i, r: float, kind: String, owners: Array, homes: Array, ftype := "") -> void:
		var q: Vector2i = mir.call(p)
		placed.append([p, r])
		placed.append([q, r])
		for k in 2:
			var s := GData.Struct.new()
			s.id = next_id[0]
			next_id[0] += 1
			s.kind = kind
			s.ftype = ftype
			var c: Vector2i = p if k == 0 else q
			s.tx = c.x
			s.ty = c.y
			s.owner = owners[k]
			s.home = homes[k]
			out.append(s)

	var sample := func(test: Callable, r: float) -> Vector2i:
		for i in 500:
			var p := Vector2i(rng.range_i(4, m.w - 5), rng.range_i(4, m.h - 5))
			if test.call(p) and free.call(p, r):
				return p
		return Vector2i(-1, -1)

	var home: Vector2i = sample.call(func(p: Vector2i) -> bool: return p.x <= m.w * 0.3 and p.y >= m.h * 0.7 and p.y <= m.h - 6 and p.x >= 5, 10.0)
	if home.x < 0:
		return []
	add.call(home, 10.0, "base", [0, 1], [0, 1])
	var enemy: Vector2i = mir.call(home)
	var D := Vector2(home).distance_to(Vector2(enemy))
	var dP := func(p: Vector2i) -> float: return Vector2(p).distance_to(Vector2(home))
	var dE := func(p: Vector2i) -> float: return Vector2(p).distance_to(Vector2(enemy))

	for i in rng.range_i(1, 2):
		var p: Vector2i = sample.call(func(q: Vector2i) -> bool:
			var a: float = dP.call(q)
			var b: float = dE.call(q)
			return a >= D * 0.33 and b / a > 0.85 and b / a < 1.35, 9.0)
		if p.x < 0:
			return []
		add.call(p, 9.0, "base", [-1, -1], [-1, -1])

	var kinds: Array = Cfg.FACTORY_KINDS.duplicate()
	for i in range(kinds.size() - 1, 0, -1):
		var j := int(rng.next() * (i + 1))
		var t = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = t
	for k in kinds:
		var p: Vector2i = sample.call(func(q: Vector2i) -> bool:
			var a: float = dP.call(q)
			return a >= 5 and a <= D * 0.5 and a < dE.call(q) * 0.72, 5.5)
		if p.x < 0:
			return []
		add.call(p, 5.5, "factory", [-1, -1], [-1, -1], k)

	for i in rng.range_i(2, 3):
		var p: Vector2i = sample.call(func(q: Vector2i) -> bool:
			var r: float = dP.call(q) / dE.call(q)
			return dP.call(q) >= D * 0.3 and r > 0.72 and r < 1.0, 5.5)
		if p.x < 0:
			return []
		add.call(p, 5.5, "factory", [-1, -1], [-1, -1], rng.pick(Cfg.FACTORY_KINDS))
	return out
