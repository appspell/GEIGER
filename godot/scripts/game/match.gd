class_name Match
extends Node3D
## One battlefield: map, simulation, enemy commander and every 3D view of it.
## Drives the fixed-step loop and hands the tick's sim events to listeners.

signal sim_events(events: Array)

const SEASON_ID := {"winter": 0, "spring": 1, "summer": 2, "autumn": 3}

var seed := 1
var level := "adaptive"
var world: World
var ais: Array = [] # Commander for each computer side (1..3)
var player_ai: Commander # only in AI-vs-AI demo
var hf: Heightfield
var rig: CameraRig
var units: UnitViews
var structs: StructureViews
var fx: FxViews
var marks: SelectionViews
var tracks: TrackMarks
var season_map: Seasons
var paused := true
var time_scale := 1.0
var _env: Environment
var _fog0 := 0.0
var _fog_goal := 0.0
var _terrain_mat: ShaderMaterial
var _water_mat: ShaderMaterial
var _vegetation: Vegetation
var _acc := 0.0
var _t := 0.0
var _pending: Array = []


func setup(p_seed: int, p_level: String) -> void:
	SymbolFont.install()
	seed = p_seed
	level = p_level
	var map := MapGen.generate(seed)
	world = World.new(map, seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	world.factions = Factions.draw(rng)
	_make_ais()
	hf = Heightfield.new(map, 3 if EnvBuilder.is_mobile() else 4)
	_env = EnvBuilder.build(self).env
	_fog0 = _env.fog_density
	_fog_goal = _fog0
	_build_ground(map)
	structs = StructureViews.new()
	structs.world = world
	structs.hf = hf
	add_child(structs)
	structs.build_all()
	units = UnitViews.new()
	units.world = world
	units.hf = hf
	add_child(units)
	tracks = TrackMarks.new()
	tracks.world = world
	tracks.hf = hf
	tracks.seasons = season_map
	tracks.setup(EnvBuilder.is_mobile())
	add_child(tracks)
	fx = FxViews.new()
	fx.world = world
	fx.hf = hf
	add_child(fx)
	marks = SelectionViews.new()
	marks.world = world
	marks.hf = hf
	add_child(marks)
	rig = CameraRig.new()
	rig.bounds = Vector2(map.w, map.h)
	add_child(rig)
	add_child(Sfx.new(self))
	focus_home()


## Re-creates the enemy commander; only valid before the first tick.
func set_level(p_level: String) -> void:
	level = p_level
	_make_ais()


func _make_ais() -> void:
	ais.clear()
	for sd in range(1, Cfg.SIDES):
		ais.append(Commander.new(world, sd, level))


## Director of the first rival: drives the threat meter and newcomer hints.
func director() -> Director:
	return ais[0].director


func focus_home() -> void:
	var home: GData.Struct = world.bases_of(0)[0]
	rig.target = Vector3(home.tx + 4, 0, home.ty - 4)
	rig.dist = 22.0


func _build_ground(map: GameMap) -> void:
	var seasons := Factions.quadrant_seasons(world.factions)
	var corner := Vector4(SEASON_ID[seasons[0]], SEASON_ID[seasons[1]], SEASON_ID[seasons[2]], SEASON_ID[seasons[3]])
	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = load("res://shaders/terrain.gdshader")
	_terrain_mat.set_shader_parameter("corner_season", corner)
	_terrain_mat.set_shader_parameter("map_size", Vector2(map.w, map.h))
	_terrain_mat.set_shader_parameter("territory", ImageTexture.create_from_image(TerrainBuilder.territory_image(map)))
	_terrain_mat.set_shader_parameter("ground_color", SurfaceLibrary.ground_array("albedo"))
	_terrain_mat.set_shader_parameter("ground_normal", SurfaceLibrary.ground_array("normal"))
	add_child(TerrainBuilder.build_terrain(map, hf, _terrain_mat))
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = load("res://shaders/water.gdshader")
	_water_mat.set_shader_parameter("frost_color", load("res://assets/textures/snow_albedo.png"))
	_water_mat.set_shader_parameter("ripple_normal", load("res://assets/textures/snow_normal.png"))
	_water_mat.set_shader_parameter("corner_season", corner)
	_water_mat.set_shader_parameter("map_size", Vector2(map.w, map.h))
	add_child(TerrainBuilder.build_water(map, _water_mat))
	season_map = Seasons.new()
	season_map.corner = corner
	season_map.size = Vector2(map.w, map.h)
	_vegetation = Vegetation.new()
	_vegetation.set_season_params(corner, Vector2(map.w, map.h))
	_vegetation.build(map, hf, season_map, EnvBuilder.is_mobile())
	add_child(_vegetation)


## Blizzards thicken the fog; tremors shake the camera when it is near.
func _weather(events: Array) -> void:
	for e in events:
		if e[0] != "hazard":
			continue
		var d: Dictionary = e[1]
		if d.kind == "blizzard":
			if d.phase == "start":
				_fog_goal = _fog0 * 4.0
			elif d.phase == "end":
				_fog_goal = _fog0
		elif d.kind == "tremor" and d.phase == "start":
			var near := Vector2(rig.target.x, rig.target.z).distance_to(Vector2(d.x, d.z)) < float(d.r) + rig.dist * 0.6
			rig.shake = 8.0 if near else 0.0


## Runs the simulation forward without rendering (demo / tests).
func fast_forward(seconds: float) -> void:
	for i in int(seconds / Cfg.TICK):
		_tick()
	_pending.clear()


func _tick() -> void:
	if player_ai:
		player_ai.update(Cfg.TICK)
	for a in ais:
		a.update(Cfg.TICK)
	world.step()
	_pending.append_array(world.events)
	world.events.clear()


func _process(dt: float) -> void:
	_t += dt
	var live := not paused and world.winner == -1
	if live:
		_acc += minf(dt, 0.1) * time_scale
		while _acc >= Cfg.TICK:
			_tick()
			_acc -= Cfg.TICK
	if not _pending.is_empty():
		_weather(_pending)
		fx.handle(_pending)
		sim_events.emit(_pending)
		_pending = []
	_env.fog_density = lerpf(_env.fog_density, _fog_goal, 1.0 - exp(-dt * 0.8))
	_terrain_mat.set_shader_parameter("time_s", _t)
	_water_mat.set_shader_parameter("time_s", _t)
	_vegetation.set_time(_t)
	var alpha := _acc / Cfg.TICK if live else 1.0
	units.sync(alpha, dt if live else 0.0, _t)
	structs.sync(_t)
	fx.sync(dt, alpha)
	tracks.sync(dt if live else 0.0, alpha)
	marks.sync(dt, alpha, _t)
