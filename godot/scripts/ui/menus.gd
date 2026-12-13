class_name Menus
extends RefCounted
## Full-screen cards over the battlefield: start, pause and end of match.


static func _screen(dim: float) -> Array:
	var s := ColorRect.new()
	s.color = Color(0.02, 0.02, 0.02, dim)
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.add_child(center)
	var card := UiTheme.panel()
	card.custom_minimum_size.x = UiTheme.px(380)
	center.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTheme.px(10))
	card.add_child(box)
	return [s, box]


static func _row(box: VBoxContainer, buttons: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	for b in buttons:
		(b as Button).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	box.add_child(row)
	return row


static func _title(text: String, color: Color) -> Label:
	var l := UiTheme.label(text, UiTheme.px(34), color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## on_start(level), on_reroll() rebuilds the battlefield behind the card.
static func start(seed: int, level: String, faction: String, on_start: Callable, on_reroll: Callable) -> Control:
	var parts := _screen(0.35)
	var box: VBoxContainer = parts[1]
	box.add_child(_title("G E I G E R", UiTheme.AMBER))
	var f: Dictionary = Factions.get_data(faction)
	var sub := UiTheme.label("Build robots part by part. Seize factories. Take every enemy base.", UiTheme.small(), UiTheme.DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(sub)
	var who := UiTheme.label("You command the %s (%s) against three rivals · battlefield #%d" % [f.name, f.season, seed], UiTheme.small(), UiTheme.CYAN)
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(who)
	_row(box, [UiTheme.button("New battlefield", on_reroll)])
	box.add_child(UiTheme.label("Enemy commander · Normal adapts to how you play", UiTheme.small(), UiTheme.DIM))
	var chosen := [level]
	var calm := UiTheme.button("Calm", func(): pass, true)
	var normal := UiTheme.button("Normal", func(): pass, true)
	var sync := func():
		calm.set_pressed_no_signal(chosen[0] == "easy")
		normal.set_pressed_no_signal(chosen[0] == "adaptive")
	calm.pressed.connect(func():
		chosen[0] = "easy"
		sync.call())
	normal.pressed.connect(func():
		chosen[0] = "adaptive"
		sync.call())
	sync.call()
	_row(box, [calm, normal])
	var go := UiTheme.button("DEPLOY", func(): on_start.call(chosen[0]))
	go.custom_minimum_size.y = UiTheme.px(52)
	go.add_theme_color_override("font_color", UiTheme.AMBER)
	box.add_child(go)
	var help := UiTheme.label("Tap your glowing base to assemble a robot. Robots standing on a factory pad capture it; factories make parts. Tap a robot, then the map to move, an enemy to attack, a building to capture. Win by taking every base, or by holding %d%% of the map for %d s. Drag to pan, pinch to zoom, twist to rotate." % [int(Cfg.DOMINANCE_SHARE * 100), int(Cfg.DOMINANCE_TIME)], UiTheme.small(), UiTheme.DIM)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size.x = UiTheme.px(380)
	box.add_child(help)
	return parts[0]


static func paused(on_resume: Callable, on_restart: Callable, on_new: Callable) -> Control:
	var parts := _screen(0.55)
	var box: VBoxContainer = parts[1]
	box.add_child(_title("PAUSED", UiTheme.INK))
	box.add_child(UiTheme.button("Resume", on_resume))
	_row(box, [UiTheme.button("Restart map", on_restart), UiTheme.button("New battle", on_new)])
	return parts[0]


static func ended(win: bool, stats: String, on_restart: Callable, on_new: Callable) -> Control:
	var parts := _screen(0.55)
	var box: VBoxContainer = parts[1]
	box.add_child(_title("VICTORY" if win else "DEFEAT", UiTheme.GOOD if win else UiTheme.RED))
	var l := UiTheme.label(stats, UiTheme.small(), UiTheme.DIM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	_row(box, [UiTheme.button("Rematch", on_restart), UiTheme.button("New battle", on_new)])
	return parts[0]
