class_name SurfaceLibrary
extends RefCounted
## Shared, imported AI-generated bitmap materials. No runtime texture synthesis.
## Height maps are supplied for authoring; mobile uses normal maps, no parallax.
static var _cache := {}

static func material(surface: String, tint := Color.WHITE, roughness := 0.85, metallic := 0.0, scale := 1.0, relief := 0.5) -> StandardMaterial3D:
	var key := "%s:%s:%.3f:%.3f:%.3f:%.3f" % [surface, tint.to_html(), roughness, metallic, scale, relief]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.resource_name = "%s_%s" % [surface, tint.to_html()]
	m.albedo_texture = load("res://assets/textures/%s_albedo.png" % surface)
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load("res://assets/textures/%s_normal.png" % surface)
	m.normal_scale = relief
	m.roughness_texture = load("res://assets/textures/%s_roughness.png" % surface)
	m.roughness = roughness
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.metallic = metallic
	m.uv1_triplanar = true
	# Object-local mapping: paint must follow a moving robot, never swim in world space.
	m.uv1_world_triplanar = false
	m.uv1_scale = Vector3.ONE * scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key] = m
	return m


static func ground_array(map: String) -> Texture2DArray:
	var key := "ground_array_" + map
	if _cache.has(key):
		return _cache[key]
	var images: Array[Image] = []
	for surface in ["grass", "leaves", "snow", "rock"]:
		var tex: Texture2D = load("res://assets/textures/%s_%s.png" % [surface, map])
		var img := tex.get_image()
		if img.is_compressed(): img.decompress()
		img.convert(Image.FORMAT_RGB8)
		if not img.has_mipmaps(): img.generate_mipmaps()
		images.append(img)
	var array := Texture2DArray.new()
	var err := array.create_from_images(images)
	assert(err == OK)
	_cache[key] = array
	return array
