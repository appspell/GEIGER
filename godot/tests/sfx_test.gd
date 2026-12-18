extends SceneTree
## Sound checks: every event maps to a loaded stream, limits hold, symbols exist.
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)


func _init() -> void:
	call_deferred("run")


func run() -> void:
	SymbolFont.install()
	for c in "✕▲▼→☢":
		check(ThemeDB.fallback_font.has_char(c.unicode_at(0)), "font lacks " + c)
	var m := Match.new()
	m.rig = CameraRig.new()
	var s := Sfx.new(m)
	root.add_child(s)
	for n in Sfx.SOUNDS:
		check(s._streams[n] is AudioStreamWAV and (s._streams[n] as AudioStreamWAV).get_length() > 0.03, n + " missing")
	check(s.near(0, 0) == 1.0 and s.near(500, 0) == 0.0, "distance fade")
	s._on_events([
		["shot", {"weapon": "cannon", "x": 0, "z": 0}], ["shot", {"weapon": "rocket", "x": 0, "z": 0}],
		["shot", {"weapon": "laser", "x": 0, "z": 0}], ["impact", {"x": 0, "z": 0}], ["death", {"x": 0, "z": 0}],
		["blast", {"x": 0, "z": 0}], ["strike", {"x": 0, "z": 0}], ["hazard", {"kind": "tremor", "phase": "start", "x": 0, "z": 0}],
		["built", {"side": 0}], ["capture", {"owner": 0, "prev": 1}], ["capture", {"owner": 1, "prev": 0}],
		["shot", {"weapon": "cannon", "x": 0, "z": 0}], ["built", {"side": 2}],
	])
	check(s.played.size() == 11, "events heard: %s" % s.played)
	check(s.played.get("cannon", 0) == 1, "repeat within the gap must be dropped")
	check(s.played.get("built", 0) == 1, "rivals' robots must stay silent")
	print("SFX_RESULT failures=", failures)
	s.free()
	m.rig.free()
	m.free()
	quit(failures)
