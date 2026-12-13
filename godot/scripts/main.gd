extends Node3D
## App flow: a fresh battlefield idles behind the start card; DEPLOY starts
## the match, pause/end cards restart it or roll a new map.
## Debug flags (after `--`): --seed=N, --demo (AI vs AI, fast-forwarded),
## --shot=PATH --shot-after=S (save a frame and quit), --look=base|factory,
## --ui=bay|orders|menu|pause (open a panel for the screenshot), --play (skip the start card).

var match_node: Match
var ui: GameUi
var cmd: Command
var _seed := 0
var _level := "adaptive"
var _args := {}
var _t := 0.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	# PNG/video reviews target SDR. The live game still requests native HDR.
	if _args.has("shot") or OS.get_cmdline_args().has("--write-movie"):
		get_window().hdr_output_requested = false
	_seed = int(_args.get("seed", str(randi() % 999999 + 1)))
	_new_match(_seed)
	if _args.has("demo"):
		match_node.player_ai = Commander.new(match_node.world, 0, "normal")
		match_node.fast_forward(float(_args.get("demo-time", "75")))
		match_node.rig.target = match_node.units.hotspot()
		match_node.rig.dist = 12.0
		_deploy(_level)
	elif _args.has("play") or (_args.has("ui") and _args.ui != "menu"):
		_deploy(_level)
	if _args.has("look"):
		for s in match_node.world.map.structures:
			if s.kind == _args.look:
				match_node.rig.target = Vector3(s.tx + 0.5, 0, s.ty + 0.5)
				match_node.rig.dist = 7.5
				match_node.rig.yaw = -PI / 4 + 0.4
				break
	if _args.has("dist"):
		match_node.rig.dist = float(_args.dist)
		match_node.rig.target = Vector3(match_node.world.map.w * 0.5, 0, match_node.world.map.h * 0.5)
	_debug_ui(_args.get("ui", ""))


func _new_match(seed: int) -> void:
	if match_node:
		match_node.queue_free()
		ui.queue_free()
	_seed = seed
	match_node = Match.new()
	add_child(match_node)
	match_node.setup(seed, _level)
	cmd = Command.new(match_node)
	ui = GameUi.new(match_node, cmd)
	add_child(ui)
	ui.restart.connect(func(new_map: bool): _restart(new_map))
	match_node.rig.blocker = ui.blocks
	match_node.rig.tapped.connect(func(sp: Vector2, _g: Vector3): cmd.tap(sp))
	match_node.rig.orbit = 0.05
	ui.set_playing(false)
	ui.show_menu(Menus.start(seed, _level, match_node.world.factions[0], _deploy, func(): _new_match(randi() % 999999 + 1)))
	var f: Dictionary = Factions.get_data(match_node.world.factions[0])
	print("Battlefield #%d. You command the %s (%s)." % [seed, f.name, f.season])


func _deploy(level: String) -> void:
	_level = level
	var fresh := match_node.world.time == 0.0
	if fresh:
		match_node.set_level(level)
		ui.hud.director = match_node.director()
	ui.hide_menu()
	ui.set_playing(true)
	match_node.rig.orbit = 0.0
	match_node.paused = false
	if fresh:
		ui.hud.toast("You command the %s" % Factions.get_data(match_node.world.factions[0]).name, "good")
		ui.hud.toast("Tap your glowing base to build your first robot", "")


func _restart(new_map: bool) -> void:
	_new_match(randi() % 999999 + 1 if new_map else _seed)
	_deploy(_level)


func _debug_ui(kind: String) -> void:
	match kind:
		"bay2":
			BuildBay.debug_design = GDesign.make("tracks", ["cannon", "laser"], false, false)
			match_node.world.res[0].chassis = 5.0
			match_node.world.res[0].cannon = 4.0
			ui.open_bay(match_node.world.bases_of(0)[0])
		"bay":
			ui.open_bay(match_node.world.bases_of(0)[0])
		"orders":
			var w := match_node.world
			var base: GData.Struct = w.bases_of(0)[0]
			w.res[0].general = 200.0
			var r = w.build(0, GDesign.make("tracks", ["cannon", "rocket"], true, true), base.id)
			if r is GData.Robot:
				cmd.select([r.id])
				match_node.rig.target = Vector3(r.x, 0, r.z)
				match_node.rig.dist = 10.0
		"pause":
			ui.show_pause()
		"playtest":
			_playtest()
		"tracks":
			_walk_test()
		"storm", "tremor", "blizzard":
			var w := match_node.world
			var hb: GData.Struct = w.bases_of(0)[0]
			var fs: Array = w.map.structures.filter(func(s): return s.kind == "factory")
			fs.sort_custom(func(a, b): return a.center().distance_to(hb.center()) < b.center().distance_to(hb.center()))
			var f: GData.Struct = fs[0]
			w.res[0].general = 300.0
			for i in 3:
				w.build(0, GDesign.make("tracks", ["cannon"]), w.bases_of(0)[0].id)
			w.hazards.force(kind, f.center())
			match_node.time_scale = 2.0
			match_node.rig.target = Vector3(f.tx, 0, f.ty)
			match_node.rig.dist = 16.0


## Robots of every chassis walk off together: checks gait, footprints and treads.
func _walk_test() -> void:
	var m := match_node
	var w := m.world
	var base: GData.Struct = w.bases_of(0)[0]
	w.res[0].general = 500.0
	var ids: Array = []
	for ch in ["walker", "tracks", "walker", "tracks"]:
		var r = w.build(0, GDesign.make(ch, ["cannon"]), base.id)
		if r is GData.Robot:
			ids.append(r.id)
	var goal := Vector2(base.tx + 14, base.ty - 14)
	for id in ids:
		var r := w.robot(id)
		var p := w.map.nearest_passable(int(goal.x), int(goal.y), r.design.chassis, 4)
		w.set_order(r, GData.Order.make("move", p.x + 0.5, p.y + 0.5))
	m.time_scale = 1.5
	m.rig.dist = 11.0
	while true:
		var c := Vector3.ZERO
		var n := 0
		for id in ids:
			var r := w.robot(id)
			if r:
				c += Vector3(r.x, 0, r.z)
				n += 1
		if n > 0:
			m.rig.target = m.rig.target.lerp(c / n - Vector3(-1.5, 0, 1.5), 0.1)
		await get_tree().process_frame


## Plays the opening through the same taps a player would make.
func _playtest() -> void:
	var m := match_node
	var cam := m.rig.cam
	var base: GData.Struct = m.world.bases_of(0)[0]
	await get_tree().create_timer(0.5).timeout
	cmd.tap(cam.unproject_position(Vector3(base.tx + 0.5, m.hf.at(base.tx + 0.5, base.ty + 0.5) + 0.9, base.ty + 0.5)))
	await get_tree().process_frame
	var bay := ui._panel as BuildBay
	print("PLAYTEST bay opened: ", bay != null)
	if bay == null:
		return
	bay.design = GDesign.make("walker", ["cannon"])
	bay.after = "hold"
	bay._build()
	var r: GData.Robot = null
	for x in m.world.robots:
		if x.side == 0:
			r = x
	print("PLAYTEST built: ", r != null, " credits left ", m.world.res[0].general)
	ui.close_panel()
	await get_tree().create_timer(0.5).timeout
	m.rig.target = Vector3(r.x, 0, r.z)
	await get_tree().process_frame
	cmd.tap(cam.unproject_position(Vector3(r.x, m.hf.ground(r.x, r.z) + 0.7, r.z)))
	print("PLAYTEST selected: ", m.marks.selected.has(r.id), " panel ", ui._panel)
	var best: GData.Struct = null
	for s in m.world.map.structures:
		if s.owner != 0 and (best == null or s.center().distance_to(r.pos()) < best.center().distance_to(r.pos())):
			best = s
	m.rig.target = Vector3(best.tx, 0, best.ty)
	await get_tree().process_frame
	cmd.tap(cam.unproject_position(Vector3(best.tx + 0.5, m.hf.at(best.tx + 0.5, best.ty + 0.5) + 0.9, best.ty + 0.5)))
	print("PLAYTEST order: ", r.order.kind, " target ", r.order.target_id, " = ", best.id)
	m.time_scale = 8.0
	m.rig.target = Vector3(best.tx, 0, best.ty)
	m.rig.dist = 12.0
	await get_tree().create_timer(6.0).timeout
	print("PLAYTEST after 48s: owner ", best.owner, " robot alive ", r.alive, " at ", r.pos().distance_to(best.center()))


func _process(_dt: float) -> void:
	_t += _dt
	var path: String = _args.get("shot", "")
	if path != "" and _t >= float(_args.get("shot-after", "4")):
		var image := get_viewport().get_texture().get_image()
		if get_viewport().use_hdr_2d: image.linear_to_srgb()
		image.save_png(path)
		print("saved ", path)
		get_tree().quit()
