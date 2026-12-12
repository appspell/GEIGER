class_name EnvBuilder
extends RefCounted
## Sky, sun and atmosphere. Desktop gets volumetric fog and SSAO; phones use
## the mobile renderer's depth/height fog. Same code, the renderer decides.

static func is_mobile() -> bool:
	return OS.has_feature("mobile") or RenderingServer.get_current_rendering_method() != "forward_plus"


static func build(root: Node) -> Dictionary:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#6f7d86")
	sky_mat.sky_horizon_color = Color("#c3c6bd")
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color("#3f4236")
	sky_mat.ground_horizon_color = Color("#a9ab9f")
	sky_mat.sun_angle_max = 20.0
	sky_mat.sky_cover = _clouds()
	sky_mat.sky_cover_modulate = Color(0.86, 0.87, 0.86, 0.85)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.45
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.85
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.2
	env.fog_enabled = true
	env.fog_light_color = Color("#b9bdb4")
	env.fog_density = 0.0015
	env.fog_sky_affect = 0.3
	env.fog_height = 1.5
	env.fog_height_density = 0.02
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.9
	env.adjustment_contrast = 1.05
	if not is_mobile():
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.0035
		env.volumetric_fog_albedo = Color("#c9cdc6")
		env.volumetric_fog_length = 80.0
		env.volumetric_fog_detail_spread = 1.5
		env.ssao_enabled = true
		env.ssao_radius = 0.6
		env.ssao_intensity = 1.6
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff0dc")
	sun.light_energy = 1.3
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 60.0
	sun.light_volumetric_fog_energy = 1.4
	root.add_child(sun)
	return {"env": env, "sun": sun}


static func _clouds() -> Texture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.004
	n.fractal_octaves = 5
	var t := NoiseTexture2D.new()
	t.width = 1024
	t.height = 512
	t.seamless = true
	t.noise = n
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0, 0, 0, 0))
	ramp.set_color(1, Color(1, 1, 1, 1))
	ramp.add_point(0.45, Color(0, 0, 0, 0))
	t.color_ramp = ramp
	return t
