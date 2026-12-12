class_name GRng
extends RefCounted
## Deterministic PRNG (mulberry32) so a seed always produces the same map.

var _s: int

func _init(seed: int) -> void:
	_s = seed & 0xFFFFFFFF
	if _s == 0:
		_s = 1

func next() -> float:
	_s = (_s + 0x6D2B79F5) & 0xFFFFFFFF
	var t: int = _s
	t = _imul(t ^ (t >> 15), t | 1)
	t ^= (t + _imul(t ^ (t >> 7), t | 61)) & 0xFFFFFFFF
	return float((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0

static func _imul(a: int, b: int) -> int:
	return (a * b) & 0xFFFFFFFF

func range_f(a: float, b: float) -> float:
	return a + (b - a) * next()

func range_i(a: int, b: int) -> int:
	return int(floor(range_f(a, b + 1)))

func chance(p: float) -> bool:
	return next() < p

func pick(arr: Array):
	return arr[int(next() * arr.size()) % arr.size()]


## Seeded fbm value noise (port of the web version's noise).
class VNoise:
	extends RefCounted
	var perm := PackedInt32Array()
	var vals := PackedFloat32Array()

	func _init(rng: GRng) -> void:
		perm.resize(512)
		vals.resize(256)
		for i in 256:
			perm[i] = i
			vals[i] = rng.next()
		for i in range(255, 0, -1):
			var j := int(floor(rng.next() * (i + 1)))
			var tmp := perm[i]
			perm[i] = perm[j]
			perm[j] = tmp
		for i in 256:
			perm[256 + i] = perm[i]

	func _h(x: int, y: int) -> float:
		return vals[perm[(perm[x & 255] + y) & 511] & 255]

	func _n(x: float, y: float) -> float:
		var xi := int(floor(x))
		var yi := int(floor(y))
		var fx := x - xi
		var fy := y - yi
		fx = fx * fx * (3.0 - 2.0 * fx)
		fy = fy * fy * (3.0 - 2.0 * fy)
		var a := _h(xi, yi)
		var b := _h(xi + 1, yi)
		var c := _h(xi, yi + 1)
		var d := _h(xi + 1, yi + 1)
		return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy

	func fbm(x: float, y: float, oct: int = 4) -> float:
		var amp := 1.0
		var f := 1.0
		var s := 0.0
		var norm := 0.0
		for o in oct:
			s += _n(x * f, y * f) * amp
			norm += amp
			amp *= 0.5
			f *= 2.0
		return s / norm
