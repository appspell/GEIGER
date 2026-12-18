extends SceneTree
## Renders the game's sound effects to assets/audio/*.wav. Everything is
## synthesized here from noise and simple waves, after the web prototype's
## src/audio/radio.ts, so no third-party recordings are involved.
## Run: godot --headless --path godot --script res://tools/make_sfx.gd

const RATE := 22050
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 7
	save("cannon", mix([noise(2200, 0.16, 0.8), sweep(190, 60, 0.12, 0.5)]))
	save("rocket", mix([noise(1100, 0.45, 0.8, 0.02), noise(3500, 0.3, 0.15, 0.05)]))
	save("laser", mix([sweep(1800, 300, 0.2, 0.35), sweep(2700, 450, 0.14, 0.15)]))
	save("impact", mix([noise(1500, 0.14, 0.6), sweep(260, 90, 0.08, 0.25)]))
	save("boom", mix([noise(900, 0.7, 0.8), sweep(140, 30, 0.5, 0.6)]))
	save("blast", mix([noise(520, 1.8, 0.9), sweep(90, 26, 1.4, 0.7)]))
	save("thunder", mix([noise(5000, 0.12, 0.7), noise(420, 1.6, 0.8, 0.03)]))
	save("rumble", mix([noise(160, 2.4, 1.0, 0.5), sweep(42, 30, 2.2, 0.4)]))
	save("ui", sweep(900, 1200, 0.05, 0.4))
	save("built", mix([sweep(330, 330, 0.12, 0.4), delay(sweep(495, 495, 0.2, 0.4), 0.09)]))
	save("good", notes([72, 76, 79]))
	save("bad", notes([67, 63, 60]))
	quit()


func env(i: int, n: int, attack: float) -> float:
	var t := float(i) / RATE
	var a := minf(1.0, t / maxf(attack, 0.002))
	return a * pow(0.001, float(i) / n)


## White noise through a low-pass whose cutoff falls to a fifth.
func noise(cut: float, dur: float, vol: float, attack := 0.002) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var a := 0.0
	var b := 0.0
	for i in n:
		var f := maxf(40.0, cut * pow(0.2, float(i) / n))
		var k := 1.0 - exp(-TAU * f / RATE)
		a += (_rng.randf_range(-1, 1) - a) * k
		b += (a - b) * k
		out[i] = b * env(i, n, attack)
	return level(out, vol)


func sweep(f0: float, f1: float, dur: float, vol: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		ph += TAU * f0 * pow(f1 / f0, float(i) / n) / RATE
		out[i] = (sin(ph) + sin(ph * 3.0) * 0.15) * env(i, n, 0.004)
	return level(out, vol)


func notes(midi: Array) -> PackedFloat32Array:
	var parts := []
	for i in midi.size():
		var f := 440.0 * pow(2.0, (midi[i] - 69) / 12.0)
		parts.append(delay(sweep(f, f, 0.35, 0.4), i * 0.09))
	return mix(parts)


func delay(s: PackedFloat32Array, sec: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(sec * RATE))
	out.append_array(s)
	return out


func level(s: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	var m := 0.0001
	for v in s:
		m = maxf(m, absf(v))
	for i in s.size():
		s[i] *= peak / m
	return s


func mix(parts: Array) -> PackedFloat32Array:
	var n := 0
	for p in parts:
		n = maxi(n, p.size())
	var out := PackedFloat32Array()
	out.resize(n)
	for p in parts:
		for i in p.size():
			out[i] += p[i]
	return out


func save(name: String, s: PackedFloat32Array) -> void:
	level(s, 0.8)
	var fade := mini(200, s.size())
	for i in fade:
		s[s.size() - 1 - i] *= float(i) / fade
	var bytes := PackedByteArray()
	bytes.resize(s.size() * 2)
	for i in s.size():
		bytes.encode_s16(i * 2, int(s[i] * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	w.save_to_wav("res://assets/audio/%s.wav" % name)
	print("%s %.2f s" % [name, float(s.size()) / RATE])
