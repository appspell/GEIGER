extends Node3D
## Entry point: builds one match (map, sim, AI, world view) and drives the fixed-step loop.
## Debug: `-- --shot=/path/out.png --shot-after=4` saves a frame and quits.

const SEASON_ID := {"winter": 0, "spring": 1, "summer": 2, "autumn": 3}

var world: World
var ai: Commander
var hf: Heightfield
var rig: CameraRig
var terrain_mat: ShaderMaterial
var water_mat: ShaderMaterial
var env_info: Dictionary
var vegetation: Vegetation
var units: UnitViews
var structs: StructureViews
var player_ai: Commander
var _demo := false
var _acc := 0.0
var _t := 0.0
var _shot_path := ""
var _shot_after := 4.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot_path = a.substr(7)
		elif a == "--demo":
			_demo = true
		elif a.begins_with("--shot-after="):
			_shot_after = float(a.substr(13))
	var seed := randi() % 999999 + 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed = int(a.substr(7))
	start_match(seed, "adaptive")


func start_match(seed: int, level: String) -> void:
	var map := MapGen.generate(seed)
	world = World.new(map, seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	world.factions = Factions.draw(rng)
	ai = Commander.new(world, 1, level)
	hf = Heightfield.new(map, 3 if EnvBuilder.is_mobile() else 4)
	env_info = EnvBuilder.build(self)

	var seasons := Factions.quadrant_seasons(world.factions[0], world.factions[1])
	var corner := Vector4(SEASON_ID[seasons[0]], SEASON_ID[seasons[1]], SEASON_ID[seasons[2]], SEASON_ID[seasons[3]])
	var detail := NoiseTexture2D.new()
	detail.as_normal_map = true
	detail.bump_strength = 4.0
	detail.seamless = true
	var dn := FastNoiseLite.new()
	dn.frequency = 0.05
	detail.noise = dn
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = load("res://shaders/terrain.gdshader")
	terrain_mat.set_shader_parameter("corner_season", corner)
	terrain_mat.set_shader_parameter("map_size", Vector2(map.w, map.h))
	terrain_mat.set_shader_parameter("territory", ImageTexture.create_from_image(TerrainBuilder.territory_image(map)))
	terrain_mat.set_shader_parameter("detail_normal", detail)
	add_child(TerrainBuilder.build_terrain(map, hf, terrain_mat))
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://shaders/water.gdshader")
	water_mat.set_shader_parameter("corner_season", corner)
	water_mat.set_shader_parameter("map_size", Vector2(map.w, map.h))
	add_child(TerrainBuilder.build_water(map, water_mat))
	var season_map := Seasons.new()
	season_map.corner = corner
	season_map.size = Vector2(map.w, map.h)
	vegetation = Vegetation.new()
	vegetation.set_season_params(corner, Vector2(map.w, map.h))
	vegetation.build(map, hf, season_map, EnvBuilder.is_mobile())
	add_child(vegetation)

	structs = StructureViews.new()
	structs.world = world
	structs.hf = hf
	add_child(structs)
	structs.build_all()
	units = UnitViews.new()
	units.world = world
	units.hf = hf
	add_child(units)
	if _demo:
		# both sides played by the AI and fast-forwarded into the mid game
		player_ai = Commander.new(world, 0, "normal")
		for i in int(75.0 / Cfg.TICK):
			player_ai.update(Cfg.TICK)
			ai.update(Cfg.TICK)
			world.step()
			world.events.clear()

	rig = CameraRig.new()
	rig.bounds = Vector2(map.w, map.h)
	add_child(rig)
	var home: GData.Struct = world.bases_of(0)[0]
	rig.target = Vector3(home.tx + 6, 0, home.ty - 6)
	rig.dist = 26.0
	rig.target = Vector3(home.tx + 8, 0, home.ty - 8)
	if _demo:
		rig.target = units.hotspot()
		rig.dist = 12.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look="): # debug: frame a structure kind
			for s in map.structures:
				if s.kind == a.substr(7):
					rig.target = Vector3(s.tx + 0.5, 0, s.ty + 0.5)
					rig.dist = 7.5
					rig.yaw = -PI / 4 + 0.4
					break
	var f: Dictionary = Factions.get_data(world.factions[0])
	print("You command the %s (%s). Enemy: %s" % [f.name, f.season, Factions.get_data(world.factions[1]).name])


func _process(dt: float) -> void:
	_t += dt
	_acc += minf(dt, 0.1)
	while _acc >= Cfg.TICK:
		if player_ai:
			player_ai.update(Cfg.TICK)
		ai.update(Cfg.TICK)
		world.step()
		world.events.clear()
		_acc -= Cfg.TICK
	terrain_mat.set_shader_parameter("time_s", _t)
	water_mat.set_shader_parameter("time_s", _t)
	vegetation.set_time(_t)
	units.sync(_acc / Cfg.TICK, dt, _t)
	structs.sync(_t)
	if _shot_path != "" and _t >= _shot_after:
		var img := get_viewport().get_texture().get_image()
		img.save_png(_shot_path)
		print("saved ", _shot_path)
		get_tree().quit()
