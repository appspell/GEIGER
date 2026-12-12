class_name BuildingMats
extends RefCounted
## Procedural PBR materials for buildings: brick, corrugated iron, concrete,
## roof tiles, wood and windows. Textures are drawn once into Images, normal
## maps are derived from their height, and everything maps in world space
## (triplanar) so a brick is the same size on every wall.

static var _cache := {}


static func _img_tex(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _normal_from(height: Image, strength: float) -> ImageTexture:
	var n := height.duplicate()
	n.convert(Image.FORMAT_RGBA8)
	n.bump_map_to_normal_map(strength)
	return _img_tex(n)


static func _material(key: String, albedo: Image, height: Image, rough: float, metal: float, scale: float, normal_k := 3.0) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = _img_tex(albedo)
	m.normal_enabled = true
	m.normal_texture = _normal_from(height, normal_k)
	m.roughness = rough
	m.metallic = metal
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key] = m
	return m


static func _noise(seed: int, freq: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = freq
	n.fractal_octaves = 4
	return n


## Weathered red brick with mortar lines and soot towards the top.
static func brick(tint := Color("#8a4a32")) -> StandardMaterial3D:
	var S := 256
	var a := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var h := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var n := _noise(11, 0.06)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var bw := 32
	var bh := 16
	var shades := {}
	for y in S:
		var row := y / bh
		var off := (bw / 2) if row % 2 else 0
		for x in S:
			var col := ((x + off) % S) / bw
			var key := row * 100 + col
			if not shades.has(key):
				shades[key] = rng.randf_range(-0.12, 0.12)
			var mortar := (y % bh) < 2 or ((x + off) % bw) < 2
			var g := n.get_noise_2d(x, y) * 0.5 + 0.5
			if mortar:
				a.set_pixel(x, y, Color(0.55, 0.52, 0.47) * (0.85 + g * 0.2))
				h.set_pixel(x, y, Color(0.2, 0.2, 0.2))
			else:
				var c := tint.lightened(shades[key]) if shades[key] > 0 else tint.darkened(-shades[key])
				a.set_pixel(x, y, c * (0.85 + g * 0.3))
				h.set_pixel(x, y, Color(0.7 + g * 0.3, 0, 0))
	return _material("brick" + tint.to_html(), a, h, 0.9, 0.0, 1.0 / 1.6, 4.0)


## Rusty corrugated iron sheet (ridges run vertically).
static func corrugated(tint := Color("#7d6d5a")) -> StandardMaterial3D:
	var S := 256
	var a := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var h := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var n := _noise(21, 0.03)
	var streak := _noise(22, 0.008)
	for y in S:
		for x in S:
			var ridge := 0.5 + 0.5 * sin(x / float(S) * TAU * 16.0)
			var g := n.get_noise_2d(x, y) * 0.5 + 0.5
			var rust := clampf(streak.get_noise_2d(x * 3.0, y * 0.4) * 1.6 + 0.2, 0.0, 1.0)
			var c := tint.lerp(Color("#6b3414"), rust * 0.8) * (0.8 + ridge * 0.25 + g * 0.1)
			a.set_pixel(x, y, c)
			h.set_pixel(x, y, Color(ridge, 0, 0))
	return _material("corr" + tint.to_html(), a, h, 0.7, 0.5, 1.0 / 1.2, 5.0)


## Cast concrete with board marks, stains and chips.
static func concrete(tint := Color("#8e8a80")) -> StandardMaterial3D:
	var S := 256
	var a := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var h := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var n := _noise(31, 0.02)
	var fine := _noise(32, 0.25)
	for y in S:
		for x in S:
			var g := n.get_noise_2d(x, y) * 0.5 + 0.5
			var f := fine.get_noise_2d(x, y) * 0.5 + 0.5
			var board := 1.0 if (y % 64) < 2 else 0.0
			var c := tint * (0.78 + g * 0.3 + f * 0.08) * (1.0 - board * 0.25)
			a.set_pixel(x, y, c)
			h.set_pixel(x, y, Color(0.5 + f * 0.4 - board * 0.4, 0, 0))
	return _material("conc" + tint.to_html(), a, h, 0.92, 0.0, 1.0 / 2.5, 2.0)


## Clay roof tiles in overlapping rows.
static func roof_tiles(tint := Color("#6e3a28")) -> StandardMaterial3D:
	var S := 256
	var a := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var h := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var n := _noise(41, 0.05)
	for y in S:
		var row := y / 20
		for x in S:
			var off := 10 if row % 2 else 0
			var u := float((x + off) % 20) / 20.0
			var v := float(y % 20) / 20.0
			var g := n.get_noise_2d(x, y) * 0.5 + 0.5
			var shape := sin(u * PI) * (1.0 - v * 0.6)
			a.set_pixel(x, y, tint * (0.7 + shape * 0.35 + g * 0.15))
			h.set_pixel(x, y, Color(shape, 0, 0))
	return _material("roof" + tint.to_html(), a, h, 0.85, 0.0, 1.0 / 1.0, 4.0)


## Weathered timber planks.
static func wood() -> StandardMaterial3D:
	var S := 256
	var a := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var h := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var grain := _noise(51, 0.01)
	for y in S:
		for x in S:
			var plank := (x % 32) < 2
			var g := grain.get_noise_2d(x * 6.0, y * 0.3) * 0.5 + 0.5
			var c := Color("#5b4632") * (0.75 + g * 0.4) * (0.6 if plank else 1.0)
			a.set_pixel(x, y, c)
			h.set_pixel(x, y, Color(0.2 if plank else 0.5 + g * 0.3, 0, 0))
	return _material("wood", a, h, 0.9, 0.0, 1.0 / 1.0, 3.0)


## Multi-pane factory windows; the glass glows warm when lit.
static func windows(lit: bool) -> StandardMaterial3D:
	var key := "win%s" % lit
	if _cache.has(key):
		return _cache[key]
	var S := 128
	var a := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var e := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var frame := (x % 32) < 4 or (y % 32) < 4
			a.set_pixel(x, y, Color("#2a2622") if frame else Color("#1a1f22"))
			e.set_pixel(x, y, Color.BLACK if frame else (Color(1.0, 0.72, 0.38) if lit else Color.BLACK))
	var m := StandardMaterial3D.new()
	m.albedo_texture = _img_tex(a)
	m.metallic = 0.2
	m.roughness = 0.15
	m.emission_enabled = lit
	m.emission_texture = _img_tex(e)
	m.emission_energy_multiplier = 1.6
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 1.6
	_cache[key] = m
	return m
