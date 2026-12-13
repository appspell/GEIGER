class_name GameUi
extends CanvasLayer
## Every 2D layer of a match: HUD, minimap, one context panel at a time
## (assembly bay, orders or info) and the menus. Keeps clear of the notch
## and home indicator through the display safe area.

signal restart(new_map: bool)

var m: Match
var cmd: Command
var hud: Hud
var minimap: Minimap
var root: Control
var _frame: MarginContainer
var _slot_side: Control
var _slot_bottom: Control
var _panel: Control
var _menu: Control
var _refresh_t := 0.0
var _alert_t := 0.0
var _hint_t := 20.0
var _ended := false


func _init(p_match: Match, p_cmd: Command) -> void:
	m = p_match
	cmd = p_cmd


func _ready() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.make(get_viewport())
	add_child(root)
	_frame = MarginContainer.new()
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_frame)
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE # Control defaults to STOP and would eat every map tap
	_frame.add_child(layer)
	hud = Hud.new(m.world, m.director())
	hud.set_anchors_preset(Control.PRESET_TOP_WIDE)
	layer.add_child(hud)
	hud.select_all.connect(cmd.select_all)
	hud.pause.connect(show_pause)
	minimap = Minimap.new(m.world)
	var mm := UiTheme.px(118)
	minimap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	minimap.offset_top = -mm
	minimap.offset_right = mm
	layer.add_child(minimap)
	minimap.jump.connect(func(x, z): m.rig.target = Vector3(x, 0, z))
	_slot_side = Control.new()
	_slot_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot_side.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_slot_side)
	_slot_bottom = Control.new()
	_slot_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot_bottom.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_slot_bottom)
	cmd.pick_radius = UiTheme.px(26)
	cmd.open_bay.connect(open_bay)
	cmd.open_orders.connect(_open_orders)
	cmd.open_factory.connect(_open_factory)
	cmd.open_info.connect(func(t, b): _set_panel(OrderPanel.info(t, b, close_panel), false))
	cmd.close_panel.connect(close_panel)
	cmd.toast.connect(hud.toast)
	m.sim_events.connect(_on_events)
	get_viewport().size_changed.connect(_fit_safe_area)
	_fit_safe_area()


func set_playing(on: bool) -> void:
	_frame.visible = on


## Insets the layout so nothing sits under the notch or home indicator.
func _fit_safe_area() -> void:
	var win := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var canvas := get_viewport().get_visible_rect().size
	var k := canvas / win if win.x > 0 else Vector2.ONE
	var pad := UiTheme.px(8)
	var left := pad
	var top := pad
	var right := pad
	var bottom := pad
	if safe.size.x > 0 and OS.has_feature("mobile"):
		left += int(safe.position.x * k.x)
		top += int(safe.position.y * k.y)
		right += int((win.x - safe.end.x) * k.x)
		bottom += int((win.y - safe.end.y) * k.y)
	_frame.add_theme_constant_override("margin_left", left)
	_frame.add_theme_constant_override("margin_top", top)
	_frame.add_theme_constant_override("margin_right", right)
	_frame.add_theme_constant_override("margin_bottom", bottom)


## True when a screen point lies on a panel, so the camera leaves it alone.
func blocks(p: Vector2) -> bool:
	if _menu:
		return true
	for c in [hud.get_child(0), minimap, _panel]:
		if c and is_instance_valid(c) and (c as Control).is_visible_in_tree() and (c as Control).get_global_rect().has_point(p):
			return true
	return false


func open_bay(base: GData.Struct) -> void:
	m.marks.selected.clear()
	var bay := BuildBay.new(m.world, base)
	bay.built.connect(func(r): hud.toast("%s deployed" % Cfg.design_name(r.design), "good"))
	bay.failed.connect(func(msg): hud.toast(msg, "bad"))
	bay.closed.connect(close_panel)
	_set_panel(bay, true)


## Own factory card: what it makes, and the defence tower action.
func _open_factory(f: GData.Struct) -> void:
	var part: String = Cfg.PART_LABELS[f.ftype]
	var body := "Makes 2 %s parts and 1 credit a day; parts from stock save credits." % part.to_lower()
	if Cfg.LICENSED.has(f.ftype):
		body += " Owning it lets you fit %s parts." % part
	body += " A tower (max %d, range %.1f) shoots raiders here and is lost if the factory falls." % [Cfg.TOWER_CAP, Cfg.TOWER.range]
	var p := OrderPanel.info("Your %s factory" % part.to_lower(), body, close_panel)
	var box: VBoxContainer = p.get_child(0)
	var b := UiTheme.button("", func():
		var why := m.world.build_tower(0, f)
		hud.toast("Tower raised" if why == "" else why, "good" if why == "" else "bad")
		close_panel())
	var why := m.world.tower_block(0, f)
	b.text = "Build tower · %d credits + %d cannon parts" % [Cfg.TOWER.credits, Cfg.TOWER.cannon] if why == "" else why
	b.disabled = why != ""
	box.add_child(b)
	_set_panel(p, false)


func _open_orders() -> void:
	if _panel is OrderPanel:
		(_panel as OrderPanel).refresh()
		return
	var p := OrderPanel.new(cmd)
	p.closed.connect(close_panel)
	_set_panel(p, false)


func _set_panel(p: Control, side: bool) -> void:
	if _panel and is_instance_valid(_panel):
		_panel.queue_free()
	_panel = p
	hud.get_child(0).visible = not (p is BuildBay)
	if p == null:
		return
	if side:
		# the bay takes the right part of the screen, the battlefield stays visible
		p.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
		p.anchor_left = 0.36
		p.offset_left = 0
		p.offset_top = 0
		_slot_side.add_child(p)
	else:
		p.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		p.grow_horizontal = Control.GROW_DIRECTION_BOTH
		p.grow_vertical = Control.GROW_DIRECTION_BEGIN
		p.custom_minimum_size.x = UiTheme.px(460)
		_slot_bottom.add_child(p)


func close_panel() -> void:
	_set_panel(null, false)
	m.marks.selected.clear()


func show_menu(c: Control) -> void:
	hide_menu()
	_menu = c
	root.add_child(c)


func hide_menu() -> void:
	if _menu:
		_menu.queue_free()
	_menu = null


func show_pause() -> void:
	m.paused = true
	show_menu(Menus.paused(func():
		hide_menu()
		m.paused = false, func(): restart.emit(false), func(): restart.emit(true)))


func _process(dt: float) -> void:
	minimap.selected = m.marks.selected
	var r := m.rig.dist * 0.55
	minimap.view = Rect2(m.rig.target.x - r, m.rig.target.z - r * 0.7, r * 2, r * 1.4)
	_refresh_t -= dt
	if _refresh_t <= 0.0 and _panel and is_instance_valid(_panel):
		_refresh_t = 0.2
		if _panel.has_method("refresh") and _panel.call("refresh") == false:
			close_panel()
	if m.paused or _ended:
		return
	_alerts(dt)
	if m.world.winner != -1:
		_ended = true
		get_tree().create_timer(1.2).timeout.connect(_finish)


func _finish() -> void:
	var w := m.world
	close_panel()
	var stats := "Day %d · %d:%02d · built %d · lost %d · destroyed %d" % [w.day, int(w.time / 60), int(w.time) % 60, w.stats.built[0], w.stats.lost[0], w.stats.lost[1]]
	show_menu(Menus.ended(w.winner == 0, stats, func(): restart.emit(false), func(): restart.emit(true)))


const HAZARD_NAME := {"storm": "Lightning storm", "tremor": "Earth tremor", "blizzard": "Blizzard"}
const HAZARD_TIP := {
	"storm": "red rings mark where bolts will land",
	"tremor": "robots there crawl, captures in progress reset",
	"blizzard": "everyone slower, weapons reach less far",
}


func _on_events(events: Array) -> void:
	for e in events:
		var d: Dictionary = e[1]
		if e[0] == "hazard":
			var name: String = HAZARD_NAME[d.kind]
			if d.phase == "warn":
				hud.toast("%s coming: %s" % [name, HAZARD_TIP[d.kind]], "bad")
			elif d.phase == "end":
				hud.toast("%s is over" % name, "")
			continue
		if e[0] == "rank" and d.side == 0:
			var r := m.world.robot(int(d.id))
			if r:
				hud.toast("%s promoted: %s %d" % [Cfg.design_name(r.design), "Combat" if d.kind == "combat" else "Capture", d.rank], "good")
			continue
		if e[0] == "dominance":
			var share := int(Cfg.DOMINANCE_SHARE * 100)
			if d.phase == "start":
				if d.side == 0:
					hud.toast("You hold %d%% of the map: keep it %d s to win" % [share, int(Cfg.DOMINANCE_TIME)], "good")
				else:
					hud.toast("%s holds %d%% of the map: break their grip!" % [Factions.get_data(m.world.factions[d.side]).name, share], "bad")
			continue
		if e[0] == "upgrade" and d.side != 0:
			continue
		if e[0] != "capture":
			continue
		if d.prev > 0 and m.world.bases_of(d.prev).is_empty() and s_was_base(d.id):
			hud.toast("%s eliminated" % Factions.get_data(m.world.factions[d.prev]).name, "good")
		var s := m.world.structure(d.id)
		var name := "Base" if s.kind == "base" else "%s factory" % Cfg.PART_LABELS[s.ftype]
		if d.owner == 0:
			hud.toast("%s captured" % name, "good")
		elif d.prev == 0:
			hud.toast("%s lost" % name, "bad")


func s_was_base(id: int) -> bool:
	var s := m.world.structure(id)
	return s != null and s.kind == "base"


func _alerts(dt: float) -> void:
	var w := m.world
	_hint_t -= dt
	if m.director().stuck and _hint_t <= 0.0 and not w.bases_of(0).is_empty():
		_hint_t = 25.0
		m.focus_home()
		hud.toast("Tip: tap your glowing base to build a robot", "good")
	_alert_t -= dt
	if _alert_t > 0.0:
		return
	for b in w.bases_of(0):
		for r in w.robots:
			if r.alive and r.side != 0 and r.pos().distance_to(b.center()) < 6.0:
				hud.toast("Base under attack!", "bad")
				_alert_t = 12.0
				return
