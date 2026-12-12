class_name Heightfield
extends RefCounted
## Smooth visual elevation sampled from the tile grid; units use the same function.

var _m: GameMap
var _h := PackedFloat32Array()


func _init(m: GameMap) -> void:
	_m = m
	_h.resize(m.w * m.h)
	for i in m.w * m.h:
		var t := m.tiles[i]
		_h[i] = (1.1 + minf(1.4, m.height[i]) * 0.9) if t == Cfg.Tile.WALL else (-1.3 if t == Cfg.Tile.CHASM else (0.06 if t == Cfg.Tile.ROUGH else 0.0))


func tile_h(x: int, y: int) -> float:
	if x < 0 or y < 0 or x >= _m.w or y >= _m.h:
		return 1.6
	return _h[y * _m.w + x]


static func _sharpen(t: float) -> float:
	var k := clampf((t - 0.28) / 0.44, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


## Bilinear blend between tile centres with a steep falloff so plateaus stay flat.
func at(wx: float, wz: float) -> float:
	var fx := wx - 0.5
	var fz := wz - 0.5
	var x0 := int(floor(fx))
	var z0 := int(floor(fz))
	var tx := _sharpen(fx - x0)
	var tz := _sharpen(fz - z0)
	var a := tile_h(x0, z0)
	var b := tile_h(x0 + 1, z0)
	var c := tile_h(x0, z0 + 1)
	var d := tile_h(x0 + 1, z0 + 1)
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)


## Height a unit stands at (hover units skim ponds at ground level).
func ground(wx: float, wz: float) -> float:
	return clampf(at(wx, wz), 0.0, 0.25)
