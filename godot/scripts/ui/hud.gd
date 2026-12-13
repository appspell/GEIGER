class_name Hud
extends VBoxContainer
## Top bar: day clock, stockpile by part type, enemy threat, robot count and
## quick buttons. Toasts stack under it.

signal select_all()
signal pause()

var w: World
var director: Director
var _day: Label
var _day_bar: ProgressBar
var _chips := {} # kind -> [box, label]
var _threat: Label
var _units: Label
var _dom: Label
var _toasts: VBoxContainer


func _init(p_world: World, p_director: Director) -> void:
	w = p_world
	director = p_director


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar := UiTheme.panel()
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.px(12))
	bar.add_child(row)
	var day := VBoxContainer.new()
	day.add_theme_constant_override("separation", 0)
	_day = UiTheme.label("DAY 1", UiTheme.small(), UiTheme.AMBER)
	day.add_child(_day)
	_day_bar = ProgressBar.new()
	_day_bar.show_percentage = false
	_day_bar.custom_minimum_size = Vector2(UiTheme.px(52), UiTheme.px(4))
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiTheme.AMBER
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.12)
	_day_bar.add_theme_stylebox_override("fill", fill)
	_day_bar.add_theme_stylebox_override("background", bg)
	day.add_child(_day_bar)
	day.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(day)
	for k in Cfg.RES_KINDS:
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override("separation", UiTheme.px(3))
		var dot := ColorRect.new()
		dot.color = Color.WHITE if k == "general" else Cfg.PART_COLORS[k]
		dot.custom_minimum_size = Vector2(UiTheme.px(8), UiTheme.px(8))
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.add_child(dot)
		var name: String = "Credits" if k == "general" else Cfg.PART_LABELS[k]
		var l := UiTheme.label("", UiTheme.small())
		l.tooltip_text = name
		chip.add_child(l)
		row.add_child(chip)
		_chips[k] = [chip, l]
	_threat = UiTheme.label("", UiTheme.small(), UiTheme.RED)
	row.add_child(_threat)
	_units = UiTheme.label("", UiTheme.small())
	row.add_child(_units)
	_dom = UiTheme.label("", UiTheme.small(), UiTheme.AMBER)
	row.add_child(_dom)
	row.add_child(UiTheme.button("All", func(): select_all.emit()))
	row.add_child(UiTheme.button("II", func(): pause.emit()))
	_toasts = VBoxContainer.new()
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(_toasts)


func toast(msg: String, kind := "") -> void:
	var p := UiTheme.panel()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var color := UiTheme.GOOD if kind == "good" else (UiTheme.RED if kind == "bad" else UiTheme.INK)
	var l := UiTheme.label(msg, UiTheme.small(), color)
	p.add_child(l)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_toasts.add_child(p)
	while _toasts.get_child_count() > 3:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	var tw := p.create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)


func _process(_dt: float) -> void:
	var res: Dictionary = w.res[0]
	for k in _chips:
		var v := int(floor(res[k]))
		var chip: Control = _chips[k][0]
		chip.visible = k == "general" or v > 0
		(_chips[k][1] as Label).text = str(v)
	_day.text = "DAY %d" % w.day
	_day_bar.value = w.day_progress() * 100.0
	_units.text = "Robots %d/%d" % [w.alive_count(0), Cfg.ROBOT_CAP]
	_dom.visible = w.dominant != -1
	if _dom.visible:
		var left := maxi(0, int(Cfg.DOMINANCE_TIME - w.dominance_t))
		var who := "You win" if w.dominant == 0 else "%s wins" % Factions.get_data(w.factions[w.dominant]).name.split(" ")[0]
		_dom.text = "%s in %d:%02d" % [who, left / 60, left % 60]
		_dom.add_theme_color_override("font_color", UiTheme.GOOD if w.dominant == 0 else UiTheme.RED)
	var bars := maxi(1, roundi(director.skill * 5.0))
	var arrow := " ▲" if director.trend > 0 else (" ▼" if director.trend < 0 else "")
	_threat.text = "Threat %d/5%s" % [bars, arrow]
