class_name EnvBuilder
extends RefCounted
## Sky, sun and atmosphere. Desktop gets volumetric fog and SSAO; phones use
## the mobile renderer's depth/height fog. Same code, the renderer decides.

static func is_mobile() -> bool:
	return OS.has_feature("mobile") or RenderingServer.get_current_rendering_method() != "forward_plus"


static func build(root: Node) -> Dictionary:
	# Generated panorama is LDR; HDR radiance comes from scene lights, not fake HDR data.
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = load("res://assets/textures/storm_sky.png")
	sky_mat.energy_multiplier = 1.35
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.2
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.4
	env.fog_enabled = true
	env.fog_light_color = Color("#74858c")
	env.fog_density = 0.009
	env.fog_sky_affect = 0.3
	env.fog_height = 1.5
	env.fog_height_density = 0.08
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.86
	env.adjustment_contrast = 1.05
	if not is_mobile():
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.008
		env.volumetric_fog_albedo = Color("#a2b4ba")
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
	sun.light_energy = 1.8
	sun.rotation_degrees = Vector3(-27, 35, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 60.0
	sun.light_volumetric_fog_energy = 1.4
	root.add_child(sun)
	return {"env": env, "sun": sun}

