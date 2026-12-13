class_name MapGen
extends RefCounted
## Procedural battlefield for four commanders, symmetric under 90° turns so
## every corner is equally fair. Each home has one factory of every kind in its
## backyard; neutral bases and bonus factories sit between neighbours; ridges
## and ponds split the field into lanes.


static func generate(seed: int) -> GameMap:
	for attempt in 20:
		var m := _try(seed + attempt * 7919)
		if m:
			m.seed = seed
			m.build_nav()
			return m
	push_error("map generation failed for seed %d" % seed)
	return null


static func _try(seed: int) -> GameMap:
	var rng := GRng.new(seed)
	var m := GameMap.new()
	m.w = 2 * rng.range_i(40, 46)
	m.h = m.w
	var n := m.w * m.h
	m.tiles.resize(n)
	m.blocked.resize(n)
	m.height.resize(n)
	var noise := GRng.VNoise.new(rng)
	var rough := GRng.VNoise.new(rng)
	var scale := rng.range_f(0.07, 0.11)
	var wall_t := rng.range_f(0.64, 0.7)
	var chasm_t := rng.range_f(0.27, 0.33)
	for i in n:
		var p0 := Vector2i(i % m.w, i / m.w)
		var j := i # canonical member of the 4-fold orbit → symmetric
		for k in range(1, 4):
			var q := m.rot(p0, k)
			j = mini(j, m.idx(q.x, q.y))
		var x := j % m.w
		var y := j / m.w
		var v := noise.fbm(x * scale, y * scale, 4)
		var r := rough.fbm(x * 0.18, y * 0.18, 2)
		var t := Cfg.Tile.FLAT
		if x == 0 or y == 0 or x == m.w - 1 or y == m.h - 1 or v > wall_t:
			t = Cfg.Tile.WALL
		elif v < chasm_t:
			t = Cfg.Tile.CHASM
		elif v > wall_t - 0.06 or r > 0.68:
			t = Cfg.Tile.ROUGH
		m.tiles[i] = t
		m.height[i] = (0.9 + (v - wall_t) * 4.0) if t == Cfg.Tile.WALL else (-1.2 if t == Cfg.Tile.CHASM else (0.12 if t == Cfg.Tile.ROUGH else 0.0))
	var structs := Placement.place(m, rng)
	if structs.is_empty():
		return null
	m.structures = structs
	for s in structs:
		_clear_disk(m, s.tx, s.ty, 3.2 if s.kind == "base" else 2.2)
	for s in structs:
		m.blocked[m.idx(s.tx, s.ty)] = 1
	if not _connect(m):
		return null
	return m


static func _clear_disk(m: GameMap, cx: int, cy: int, r: float) -> void:
	for y in range(int(floor(cy - r)), int(cy + r) + 1):
		for x in range(int(floor(cx - r)), int(cx + r) + 1):
			if x <= 0 or y <= 0 or x >= m.w - 1 or y >= m.h - 1:
				continue
			if (x - cx) * (x - cx) + (y - cy) * (y - cy) > r * r:
				continue
			m.tiles[m.idx(x, y)] = Cfg.Tile.FLAT
			m.height[m.idx(x, y)] = 0.0


## Every structure must be reachable by legs (no rocks) and by tracks (no
## water); carve symmetric flat corridors where either cannot get through.
static func _connect(m: GameMap) -> bool:
	var home: GData.Struct = null
	for s in m.structures:
		if s.home == 0:
			home = s
	var n := m.w * m.h
	for pass_i in 24:
		var missing: GData.Struct = null
		for ch in ["walker", "tracks"]:
			var seen := m.reachable(home.tx + 1, home.ty, ch)
			for s in m.structures:
				if not _pad_reachable(m, s, seen):
					missing = s
					break
			if missing:
				break
		if missing == null:
			return true
		var a := AStarGrid2D.new()
		a.region = Rect2i(1, 1, m.w - 2, m.h - 2)
		a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		a.update()
		for y in range(1, m.h - 1):
			for x in range(1, m.w - 1):
				var i := m.idx(x, y)
				if m.blocked[i]:
					a.set_point_solid(Vector2i(x, y), true)
				else:
					var t := m.tiles[i]
					a.set_point_weight_scale(Vector2i(x, y), 6.0 if t == Cfg.Tile.WALL else (4.0 if t == Cfg.Tile.CHASM else (3.0 if t == Cfg.Tile.ROUGH else 1.0)))
		var path := a.get_id_path(Vector2i(home.tx + 1, home.ty), Vector2i(missing.tx + 1, missing.ty))
		if path.is_empty():
			return false
		for p in path:
			for k in [0, 1, 2, 3].map(func(r): var q := m.rot(p, r); return m.idx(q.x, q.y)):
				if m.blocked[k]:
					continue
				if m.tiles[k] != Cfg.Tile.FLAT:
					m.tiles[k] = Cfg.Tile.FLAT
					m.height[k] = 0.0
	return false


static func _pad_reachable(m: GameMap, s: GData.Struct, seen: PackedByteArray) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if (dx != 0 or dy != 0) and seen[m.idx(s.tx + dx, s.ty + dy)]:
				return true
	return false
