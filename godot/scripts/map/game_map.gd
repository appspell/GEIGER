class_name GameMap
extends RefCounted
## Tile grid, structures and chassis-aware pathfinding (one native AStarGrid2D per chassis).

var seed := 0
var w := 0
var h := 0
var tiles := PackedByteArray()
var blocked := PackedByteArray()
var height := PackedFloat32Array()
var structures: Array = [] # Array[GData.Struct]
var _astar := {}


## Tile turned k quarter-turns clockwise about the map centre (4-fold symmetry).
func rot(p: Vector2i, k: int) -> Vector2i:
	var q := p
	for i in (k % 4 + 4) % 4:
		q = Vector2i(w - 1 - q.y, q.x)
	return q


func idx(x: int, y: int) -> int:
	return y * w + x


func tile_at(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= w or y >= h:
		return Cfg.Tile.WALL
	return tiles[y * w + x]


func passable(x: int, y: int, ch: String) -> bool:
	if x < 0 or y < 0 or x >= w or y >= h:
		return false
	var i := y * w + x
	if blocked[i]:
		return false
	var t := tiles[i]
	if t == Cfg.Tile.WALL:
		return false
	return terrain_speed(t, ch) > 0.0


func passable_world(p: Vector2, ch: String) -> bool:
	return passable(int(floor(p.x)), int(floor(p.y)), ch)


## Speed multiplier of a chassis on a tile kind; 0 = cannot enter.
static func terrain_speed(t: int, ch: String) -> float:
	match t:
		Cfg.Tile.WALL:
			return 0.0
		Cfg.Tile.ROUGH:
			return Cfg.CHASSIS[ch].rough
		Cfg.Tile.CHASM:
			return Cfg.CHASSIS[ch].water
	return 1.0


func tile_cost(x: int, y: int, ch: String) -> float:
	return 1.0 / maxf(terrain_speed(tile_at(x, y), ch), 0.05)


func speed_mul(p: Vector2, ch: String) -> float:
	return maxf(terrain_speed(tile_at(int(floor(p.x)), int(floor(p.y))), ch), 0.3)


func nearest_passable(x: int, y: int, ch: String, max_r := 6) -> Vector2i:
	if passable(x, y, ch):
		return Vector2i(x, y)
	for r in range(1, max_r + 1):
		var best := Vector2i(-1, -1)
		var bd := INF
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r or not passable(x + dx, y + dy, ch):
					continue
				var d := float(dx * dx + dy * dy)
				if d < bd:
					bd = d
					best = Vector2i(x + dx, y + dy)
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


## Flood fill reachability (4-neighbour) for a chassis.
func reachable(sx: int, sy: int, ch: String) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(w * h)
	if not passable(sx, sy, ch):
		return seen
	var q := [idx(sx, sy)]
	seen[q[0]] = 1
	while q.size() > 0:
		var i: int = q.pop_back()
		var x := i % w
		var y := i / w
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = x + d.x
			var ny: int = y + d.y
			if not passable(nx, ny, ch):
				continue
			var j := idx(nx, ny)
			if seen[j]:
				continue
			seen[j] = 1
			q.append(j)
	return seen


## (Re)build the per-chassis navigation grids. Call after the map is final.
func build_nav() -> void:
	for ch in Cfg.CHASSIS.keys():
		var a := AStarGrid2D.new()
		a.region = Rect2i(0, 0, w, h)
		a.cell_size = Vector2.ONE
		a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		a.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		a.update()
		for y in h:
			for x in w:
				if not passable(x, y, ch):
					a.set_point_solid(Vector2i(x, y), true)
				else:
					a.set_point_weight_scale(Vector2i(x, y), tile_cost(x, y, ch))
		_astar[ch] = a


## Smoothed waypoint path in world units, or empty if unreachable.
func find_path(from: Vector2, to: Vector2, ch: String) -> PackedVector2Array:
	var a: AStarGrid2D = _astar[ch]
	var s := Vector2i(int(floor(from.x)), int(floor(from.y)))
	var g := Vector2i(int(floor(to.x)), int(floor(to.y)))
	if not passable(g.x, g.y, ch):
		return PackedVector2Array()
	var was_solid := a.is_point_solid(s)
	if was_solid:
		a.set_point_solid(s, false) # a robot nudged into a corner can still leave
	var ids := a.get_id_path(s, g)
	if was_solid:
		a.set_point_solid(s, true)
	if ids.is_empty():
		return PackedVector2Array()
	var pts := PackedVector2Array()
	for p in ids:
		pts.append(Vector2(p.x + 0.5, p.y + 0.5))
	pts[pts.size() - 1] = to
	# string-pull smoothing
	var out := PackedVector2Array()
	var anchor := from
	var i := 0
	while i < pts.size():
		var j := pts.size() - 1
		while j > i:
			var max_c := maxf(tile_cost(int(anchor.x), int(anchor.y), ch), tile_cost(int(pts[j].x), int(pts[j].y), ch))
			if _line_clear(anchor, pts[j], ch, max_c):
				break
			j -= 1
		out.append(pts[j])
		anchor = pts[j]
		i = j + 1
	return out


func _line_clear(a: Vector2, b: Vector2, ch: String, max_cost: float) -> bool:
	var d := b - a
	var len := d.length()
	if len < 0.001:
		return true
	var n := Vector2(-d.y, d.x) / len
	var steps := int(ceil(len / 0.2))
	for i in range(1, steps + 1):
		var t := float(i) / steps
		for o in [-0.3, 0.0, 0.3]:
			var p: Vector2 = a + d * t + n * o
			var tx := int(floor(p.x))
			var ty := int(floor(p.y))
			if not passable(tx, ty, ch) or tile_cost(tx, ty, ch) > max_cost:
				return false
	return true
