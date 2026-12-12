class_name Heightfield
extends RefCounted
## Organic visual terrain built from the tile grid. The sim stays tile-based;
## the look does not: mountains rise with distance into each ridge (foothills,
## shoulders, peaks), contours are warped by noise so the grid never shows,
## plains roll gently, ponds are smooth basins, and a ring of high mountains
## encloses the valley beyond the map edge.

const MARGIN := 18 # tiles of scenery around the playable map

var res := 4 # height samples per tile
var _m: GameMap
var _gw := 0
var _gh := 0
var _grid := PackedFloat32Array()


func _init(m: GameMap, samples_per_tile := 4) -> void:
	_m = m
	res = samples_per_tile
	var d_wall := _distance_field(func(x, y): return _is(x, y, Cfg.Tile.WALL))
	var d_pond := _distance_field(func(x, y): return _is(x, y, Cfg.Tile.CHASM))
	var noise := GRng.VNoise.new(GRng.new(m.seed + 99))
	_gw = (m.w + MARGIN * 2) * res + 1
	_gh = (m.h + MARGIN * 2) * res + 1
	_grid.resize(_gw * _gh)
	for j in _gh:
		for i in _gw:
			var x := float(i) / res - MARGIN
			var z := float(j) / res - MARGIN
			# warp the lookup so contours curve instead of following tile edges
			var wx := x + (noise.fbm(x * 0.35, z * 0.35, 2) - 0.5) * 1.1
			var wz := z + (noise.fbm(x * 0.35 + 40.0, z * 0.35, 2) - 0.5) * 1.1
			var dw := _sample(d_wall, wx, wz)
			var dp := _sample(d_pond, wx, wz)
			var h := (noise.fbm(x * 0.12, z * 0.12, 3) - 0.5) * 0.35 # rolling plains
			if dw > 0.0:
				var ridge := 1.0 - absf(noise.fbm(x * 0.18, z * 0.18, 4) * 2.0 - 1.0) # ridged noise
				var mass := smoothstep(0.0, 1.2, dw)
				var inner := minf(dw, 3.0) * 0.45 + maxf(0.0, dw - 3.0) * 0.6 # gentle inside the map, towering outside
				h += mass * (0.9 + inner) * (0.6 + ridge * 0.8) + mass * noise.fbm(x * 0.9, z * 0.9, 3) * 0.45
			if dp > 0.0:
				h -= smoothstep(0.0, 1.5, dp) * (0.9 + minf(dp, 3.0) * 0.15)
			_grid[j * _gw + i] = h


func _is(x: int, y: int, t: int) -> bool:
	if x < 0 or y < 0 or x >= _m.w or y >= _m.h:
		return t == Cfg.Tile.WALL # outside the map is mountain
	return _m.tile_at(x, y) == t


## Chamfer distance (in tiles) from the tile centre to the nearest tile outside the region.
func _distance_field(inside: Callable) -> PackedFloat32Array:
	var W := _m.w + MARGIN * 2
	var H := _m.h + MARGIN * 2
	var d := PackedFloat32Array()
	d.resize(W * H)
	for y in H:
		for x in W:
			d[y * W + x] = 999.0 if inside.call(x - MARGIN, y - MARGIN) else 0.0
	var D := 1.0
	var D2 := 1.4142
	for y in H:
		for x in W:
			var i := y * W + x
			if d[i] == 0.0:
				continue
			var v := d[i]
			if x > 0: v = minf(v, d[i - 1] + D)
			if y > 0: v = minf(v, d[i - W] + D)
			if x > 0 and y > 0: v = minf(v, d[i - W - 1] + D2)
			if x < W - 1 and y > 0: v = minf(v, d[i - W + 1] + D2)
			d[i] = v
	for y in range(H - 1, -1, -1):
		for x in range(W - 1, -1, -1):
			var i := y * W + x
			if d[i] == 0.0:
				continue
			var v := d[i]
			if x < W - 1: v = minf(v, d[i + 1] + D)
			if y < H - 1: v = minf(v, d[i + W] + D)
			if x < W - 1 and y < H - 1: v = minf(v, d[i + W + 1] + D2)
			if x > 0 and y < H - 1: v = minf(v, d[i + W - 1] + D2)
			d[i] = v
	return d


## Bilinear sample of a tile-resolution field at world coords (tile centres at +0.5).
func _sample(f: PackedFloat32Array, x: float, z: float) -> float:
	var W := _m.w + MARGIN * 2
	var H := _m.h + MARGIN * 2
	var fx := clampf(x + MARGIN - 0.5, 0.0, W - 1.001)
	var fz := clampf(z + MARGIN - 0.5, 0.0, H - 1.001)
	var x0 := int(fx)
	var z0 := int(fz)
	var tx := fx - x0
	var tz := fz - z0
	var a := f[z0 * W + x0]
	var b := f[z0 * W + mini(x0 + 1, W - 1)]
	var c := f[mini(z0 + 1, H - 1) * W + x0]
	var d := f[mini(z0 + 1, H - 1) * W + mini(x0 + 1, W - 1)]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)


## Terrain height at a world position (bilinear over the sample grid).
func at(wx: float, wz: float) -> float:
	var fx := clampf((wx + MARGIN) * res, 0.0, _gw - 1.001)
	var fz := clampf((wz + MARGIN) * res, 0.0, _gh - 1.001)
	var x0 := int(fx)
	var z0 := int(fz)
	var tx := fx - x0
	var tz := fz - z0
	var i := z0 * _gw + x0
	return lerpf(lerpf(_grid[i], _grid[i + 1], tx), lerpf(_grid[i + _gw], _grid[i + _gw + 1], tx), tz)


## Height a unit stands at; hover units skim the pond surface.
func ground(wx: float, wz: float) -> float:
	return maxf(at(wx, wz), -0.3)


func grid_size() -> Vector2i:
	return Vector2i(_gw, _gh)


func grid_value(i: int, j: int) -> float:
	return _grid[j * _gw + i]
