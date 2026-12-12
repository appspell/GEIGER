class_name Seasons
extends RefCounted
## GDScript twin of shaders/seasons.gdshaderinc so placement matches what the shaders draw.

var corner := Vector4(2, 0, 1, 3) # player, enemy, top-left, bottom-right
var size := Vector2(64, 64)


static func _hash(p: Vector2) -> float:
	var v := sin(p.dot(Vector2(127.1, 311.7))) * 43758.5453
	return v - floorf(v)


static func noise(p: Vector2) -> float:
	var i := p.floor()
	var f := p - i
	f = f * f * (Vector2(3, 3) - 2.0 * f)
	var a := _hash(i)
	var b := _hash(i + Vector2(1, 0))
	var c := _hash(i + Vector2(0, 1))
	var d := _hash(i + Vector2(1, 1))
	return lerpf(lerpf(a, b, f.x), lerpf(c, d, f.x), f.y)


static func fbm(p: Vector2) -> float:
	return noise(p) * 0.55 + noise(p * 2.1) * 0.3 + noise(p * 4.3) * 0.15


## Weights of (winter, spring, summer, autumn) at a world position.
func weights(xz: Vector2) -> Vector4:
	var uv := xz / size
	uv += (Vector2(fbm(xz * 0.07), fbm(xz * 0.07 + Vector2(17, 17))) - Vector2(0.5, 0.5)) * 0.22
	uv = uv.clamp(Vector2.ZERO, Vector2.ONE)
	var cw := Vector4((1 - uv.x) * uv.y, uv.x * (1 - uv.y), (1 - uv.x) * (1 - uv.y), uv.x * uv.y)
	cw = Vector4(pow(cw.x, 3), pow(cw.y, 3), pow(cw.z, 3), pow(cw.w, 3))
	cw /= maxf(1e-4, cw.x + cw.y + cw.z + cw.w)
	var sw := Vector4.ZERO
	for i in 4:
		sw[int(corner[i] + 0.5)] += cw[i]
	return sw


## Dominant season id at a position (0 winter .. 3 autumn).
func dominant(xz: Vector2) -> int:
	var w := weights(xz)
	var best := 0
	for i in 4:
		if w[i] > w[best]:
			best = i
	return best
