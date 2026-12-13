extends Node3D
## Engine-rendered art review. 1/2/3 change chassis, F cycles faction, Space rotates.
const P = preload("res://scripts/render/robot_parts.gd")
var _robots: Array = []
var _stage: Node3D
var _camera: Camera3D
var _shot := ""
var _elapsed := 0.0
var _faction := ""
var _chassis := "walker"
var _buildings := false
var _rotate := false
var _label: Label

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="): _shot = arg.substr(7)
		if arg.begins_with("--faction="): _faction = arg.substr(10)
		if arg.begins_with("--chassis="): _chassis = arg.substr(10)
		if arg == "--buildings": _buildings = true
	# Review PNGs are SDR; keep HDR output for interactive play.
	if _shot != "": get_window().hdr_output_requested = false
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#161d22")
	var sky := Sky.new()
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = load("res://assets/textures/storm_sky.png")
	panorama.energy_multiplier = 1.5
	sky.sky_material = panorama
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color("#b6c5ce")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.3
	env.glow_enabled = true
	env.glow_bloom = 0.0
	env.glow_intensity = 0.25
	env.glow_hdr_threshold = 1.6
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-48, -35, 0)
	key.light_color = Color("#ffe8cf")
	key.light_energy = 1.8
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 40
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25, 140, 0)
	fill.light_color = Color("#9abdd6")
	fill.light_energy = 0.65
	add_child(fill)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(_camera)
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var panel := ColorRect.new()
	panel.color = Color("#10171d")
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	panel.offset_bottom = 115
	canvas.add_child(panel)
	var title := Label.new()
	title.text = "G E I G E R   /   FIELD WORKSHOP"
	title.position = Vector2(45, 23)
	title.add_theme_font_size_override("font_size", 30)
	canvas.add_child(title)
	_label = Label.new()
	_label.position = Vector2(47, 69)
	_label.add_theme_color_override("font_color", Color("#a5b5be"))
	_label.add_theme_font_size_override("font_size", 18)
	canvas.add_child(_label)
	var hint := Label.new()
	hint.text = "1 WALKER    2 TRACKS    3 HOVER    F FACTION    B BUILDINGS    SPACE ROTATE"
	hint.position = Vector2(47, 850)
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color("#8c9ba6"))
	canvas.add_child(hint)
	_rebuild()

func _rebuild() -> void:
	if _stage: _stage.free()
	_robots.clear()
	_stage = Node3D.new()
	add_child(_stage)
	var ids: Array = ["hoarfrost", "stiltborn", "ironmark", "kettle"] if _faction == "" else [_faction]
	var total := ids.size()
	var spacing := 3.9 if not _buildings else 5.5
	for i in total:
		var id: String = ids[i]
		var f := Factions.get_data(id)
		var center := Vector3((i - (total - 1) * 0.5) * spacing, 0, 0)
		var pad := Node3D.new()
		pad.position = center
		_stage.add_child(pad)
		var surface: String = {"winter": "snow", "spring": "grass", "summer": "grass", "autumn": "leaves"}[f.season]
		P.box(pad, Vector3(spacing - 0.2, 0.12, 3.2 if not _buildings else 6.2), SurfaceLibrary.material(surface, Color.WHITE, 1, 0, 0.7, 0.35), Vector3(0, -0.08, 0))
		if _buildings:
			var flag := ShaderMaterial.new()
			flag.shader = load("res://shaders/flag.gdshader")
			flag.set_shader_parameter("team_color", f.paint)
			var hq := Node3D.new()
			hq.position.z = -1.3
			pad.add_child(hq)
			Buildings.hq(hq, P.glow(f.paint, 0.5), flag, id)
			var factory := Node3D.new()
			factory.position = Vector3(0.3, 0, 1.8)
			pad.add_child(factory)
			Buildings.factory(factory, P.glow(f.paint, 0.5), "chassis", id)
		else:
			var model := RobotFactory.build(GDesign.make(_chassis, ["cannon", "rocket", "laser"], true, true), 0, id)
			pad.add_child(model.root)
			model.root.rotation.y = -0.8
			model.root.scale *= 1.25
			_robots.append(model)
		var label := Label3D.new()
		label.text = "%s\n%s" % [f.name.to_upper(), f.season.to_upper()]
		label.font_size = 42
		label.pixel_size = 0.004
		label.position = center + Vector3(0, 0.05, 1.75 if not _buildings else 3.5)
		label.rotation_degrees.x = -45
		label.modulate = Color("#d8d9d4")
		label.outline_size = 4
		_stage.add_child(label)
	_camera.size = (spacing * total + 0.6) / (1600.0 / 900.0) if total > 1 else (4.2 if not _buildings else 8.0)
	_camera.position = Vector3(0, 7 if not _buildings else 12, 11 if not _buildings else 15)
	if _buildings and total == 1: _camera.position = Vector3(6, 10, 15)
	_camera.look_at(Vector3(0, 0.95, 0.15))
	_label.text = "%s  /  %s  /  %s" % ["FOUR SEASONAL FACTIONS" if _faction == "" else Factions.get_data(_faction).name.to_upper(), "HQ + FACTORY" if _buildings else _chassis.to_upper(), "GAME MODELS · GENERATED SURFACE MAPS"]

func _process(dt: float) -> void:
	_elapsed += dt
	if _rotate:
		for model in _robots:
			model.root.rotation.y += dt * 0.35
			RobotFactory.animate(model, _elapsed, 0.6, _elapsed * 3)
	if _shot != "" and _elapsed > 3:
		var shot := _shot
		_shot = ""
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if get_viewport().use_hdr_2d: img.linear_to_srgb()
		img.save_png(shot)
		print("ART_SCREENSHOT ", shot)
		get_tree().quit()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo(): return
	if event is not InputEventKey: return
	match event.keycode:
		KEY_1: _chassis = "walker"; _buildings = false
		KEY_2: _chassis = "tracks"; _buildings = false
		KEY_3: _chassis = "hover"; _buildings = false
		KEY_B: _buildings = not _buildings
		KEY_SPACE: _rotate = not _rotate; return
		KEY_F:
			var all := ["", "hoarfrost", "stiltborn", "ironmark", "kettle"]
			_faction = all[(all.find(_faction) + 1) % all.size()]
		_: return
	_rebuild()
