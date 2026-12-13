class_name OrderPanel
extends PanelContainer
## Orders for the selected robot(s), with their health and a separate,
## deliberate Detonate action when any of them carries a fusion charge.

signal closed()

var cmd: Command
var _title: Label
var _hp: ProgressBar
var _btns := {}
var _blow: Button
var _armed := false


func _init(p_cmd: Command) -> void:
	cmd = p_cmd


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var root := VBoxContainer.new()
	add_child(root)
	var head := UiTheme.header("Robot", func(): closed.emit())
	_title = head.get_child(0)
	root.add_child(head)
	_hp = ProgressBar.new()
	_hp.show_percentage = false
	_hp.custom_minimum_size.y = UiTheme.px(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiTheme.CYAN
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.6)
	_hp.add_theme_stylebox_override("fill", fill)
	_hp.add_theme_stylebox_override("background", bg)
	root.add_child(_hp)
	var row := HBoxContainer.new()
	root.add_child(row)
	for k in ["capture", "hunt", "assault", "guard", "hold"]:
		var b := UiTheme.button(Command.ORDER_LABEL[k], func():
			cmd.order_all(k)
			refresh(), true)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
		_btns[k] = b
	_blow = UiTheme.button("Detonate", _detonate)
	_blow.add_theme_color_override("font_color", UiTheme.RED)
	row.add_child(_blow)
	var hint := UiTheme.label("Tap ground to move · enemy to attack · building to capture", UiTheme.small(), UiTheme.DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(hint)
	refresh()


## Two taps: the first arms, the second detonates.
func _detonate() -> void:
	if not _armed:
		_armed = true
		_blow.text = "Confirm blast"
		get_tree().create_timer(2.5).timeout.connect(func():
			if is_instance_valid(_blow):
				_armed = false
				_blow.text = "Detonate")
		return
	cmd.detonate()


## Returns false when every selected robot is gone.
func refresh() -> bool:
	var rs := cmd.selected()
	if rs.is_empty():
		return false
	var hp := 0.0
	var mx := 0.0
	var core := false
	for r in rs:
		hp += r.hp
		mx += r.max_hp
		core = core or r.design.core
	_hp.value = 100.0 * hp / maxf(mx, 1.0)
	if rs.size() == 1:
		var r: GData.Robot = rs[0]
		var vet := ""
		if r.combat_rank() > 0:
			vet += " · Combat %d" % r.combat_rank()
		if r.capture_rank() > 0:
			vet += " · Capture %d" % r.capture_rank()
		_title.text = "%s · %s%s" % [Cfg.design_name(r.design), Command.ORDER_LABEL[r.order.kind], vet]
	else:
		_title.text = "%d robots" % rs.size()
	for k in _btns:
		var all := true
		for r in rs:
			all = all and r.order.kind == k
		(_btns[k] as Button).set_pressed_no_signal(all)
	_blow.visible = core
	return true


static func info(title: String, body: String, on_close: Callable) -> PanelContainer:
	var p := UiTheme.panel()
	var root := VBoxContainer.new()
	p.add_child(root)
	root.add_child(UiTheme.header(title, on_close))
	var l := UiTheme.label(body, UiTheme.small(), UiTheme.DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(l)
	return p
