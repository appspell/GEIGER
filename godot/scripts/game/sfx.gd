class_name Sfx
extends Node
## Plays the match's sound effects. Battle sounds fade with distance from the
## camera target; news about the player's side is always heard. M mutes.

const SOUNDS := ["cannon", "rocket", "laser", "impact", "boom", "blast", "thunder", "rumble", "ui", "built", "good", "bad"]
const DB := {"cannon": -11.0, "rocket": -12.0, "laser": -16.0, "impact": -18.0, "boom": -6.0, "blast": -3.0, "thunder": -5.0, "rumble": -5.0, "ui": -18.0, "built": -12.0, "good": -13.0, "bad": -13.0}
const VOICES := 14
const GAP_MS := 60 # the same sound never starts twice within this time

var m: Match
var played := {} # starts per sound, for tests
var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _last := {}


func _init(p_match: Match) -> void:
	m = p_match


func _ready() -> void:
	for n in SOUNDS:
		_streams[n] = load("res://assets/audio/%s.wav" % n)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	m.sim_events.connect(_on_events)
	get_tree().node_added.connect(_on_node)


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and (e as InputEventKey).keycode == KEY_M:
		AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))


func _on_node(n: Node) -> void:
	if n is BaseButton:
		(n as BaseButton).pressed.connect(play.bind("ui"))


## Loudness (0..1) of something at x, z for the current camera.
func near(x: float, z: float) -> float:
	var d := Vector2(x, z).distance_to(Vector2(m.rig.target.x, m.rig.target.z))
	var reach := 8.0 + m.rig.dist * 0.9
	return pow(clampf(1.0 - d / reach, 0.0, 1.0), 1.5)


func play(name: String, gain := 1.0) -> void:
	if gain < 0.03:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(name, -GAP_MS)) < GAP_MS:
		return
	for p in _pool:
		if not p.playing:
			_last[name] = now
			played[name] = int(played.get(name, 0)) + 1
			p.stream = _streams[name]
			p.volume_db = DB[name] + linear_to_db(gain)
			p.pitch_scale = 1.0 if name in ["ui", "built", "good", "bad"] else randf_range(0.92, 1.08)
			p.play()
			return


func _on_events(events: Array) -> void:
	for e in events:
		var d: Dictionary = e[1]
		match e[0]:
			"shot":
				play(d.weapon, near(d.x, d.z))
			"impact":
				play("impact", near(d.x, d.z))
			"death":
				play("boom", near(d.x, d.z))
			"blast":
				play("blast", near(d.x, d.z))
			"strike":
				play("thunder", near(d.x, d.z))
			"hazard":
				if d.kind == "tremor" and d.phase == "start":
					play("rumble", near(d.x, d.z))
			"built":
				if d.side == 0:
					play("built")
			"rank", "upgrade", "tower":
				if d.side == 0:
					play("good", 0.7)
			"capture":
				if d.owner == 0:
					play("good")
				elif d.prev == 0:
					play("bad")
