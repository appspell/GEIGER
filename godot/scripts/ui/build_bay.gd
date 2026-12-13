class_name BuildBay
extends PanelContainer
## Robot assembly bay, opened by tapping one of your bases: one chassis, any
## subset of the three weapons, optional charge and computer, valid with a
## weapon or a charge. Parts come from factory stock first; missing ones cost
## credits at a markup. Lance, charge and computer need a factory of their
## type. Stays open after BUILD.

signal built(r: GData.Robot)
signal closed()
signal failed(msg: String)

const HELP := {
	"walker": "STRIDER legs: cheapest and slowest. Wade through water, but cannot climb rocky ground.",
	"tracks": "CRAWLER tracks: heaviest armour, faster. Crawl over rocks slowly, cannot enter water.",
	"hover": "SKIMMER jets: fastest, cross rocks and water alike. Thin armour.",
	"cannon": "AUTOCANNON: cheap, short range (4), steady fire.",
	"rocket": "ROCKETS: long range (6.5), hits a small area, slow reload.",
	"laser": "LANCE: instant beam, high damage, range 5. Needs a Lance factory.",
	"core": "FUSION CHARGE: a walking bomb. Blows up next to enemies, wiping every robot within 3.6 tiles (yours too) and neutralising nearby buildings. Needs a Fusion factory.",
	"circuit": "TARGETING COMPUTER: +25% hit chance, +0.5 range, focuses the weakest enemy. Needs a Circuits factory.",
	"capture": "CAPTURE: takes the nearest factory or base you do not own.",
	"hunt": "HUNT: chases the nearest enemy robot.",
	"assault": "ASSAULT: marches on enemy bases.",
	"guard": "GUARD: stays near your base and defends it.",
}

const SHORT := {"cannon": "Cannon", "rocket": "Rockets", "laser": "Lance"}

static var last_design := GDesign.make("walker", ["cannon"])
static var debug_design: GDesign = null
static var last_order := "capture"

var w: World
var base: GData.Struct
var design: GDesign
var after := "capture"
var _preview: RobotPreview
var _stats: Label
var _info: Label
var _go: Button
var _stock: Label
var _gun: Button
var _toggles: Array = [] # [button, Callable on]


func _init(p_world: World, p_base: GData.Struct) -> void:
	w = p_world
	base = p_base
	design = (debug_design if debug_design else last_design).copy()
	after = last_order


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var root := VBoxContainer.new()
	add_child(root)
	var f: Dictionary = Factions.get_data(w.factions[0])
	root.add_child(UiTheme.header("%s assembly bay" % f.name, func(): closed.emit()))
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", UiTheme.px(12))
	root.add_child(cols)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.8
	cols.add_child(left)
	_preview = RobotPreview.new()
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview.custom_minimum_size = Vector2(UiTheme.px(200), UiTheme.px(130))
	left.add_child(_preview)
	_stats = UiTheme.label("", UiTheme.small())
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(_stats)
	_row(left, "4 · First order", ["capture", "hunt", "assault", "guard"].map(func(k): return [k, Command.ORDER_LABEL[k], func(): return after == k, func(): after = k]))
	_info = UiTheme.label("Tap a part to see what it does.", UiTheme.small(), UiTheme.DIM)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size.y = UiTheme.px(48)
	left.add_child(_info)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	var d := design
	_row(right, "1 · Chassis, pick one", Cfg.CHASSIS.keys().map(func(k): return [k, "%s  %d" % [Cfg.CHASSIS[k].label, Cfg.CHASSIS[k].cost], func(): return d.chassis == k, func(): d.chassis = k]))
	_row(right, "2 · Weapons, any mix", Cfg.WEAPONS.keys().map(func(k): return [k, "%s  %d" % [SHORT[k], Cfg.WEAPONS[k].cost], func(): return d.weapons.has(k), func(): _toggle_weapon(k)]))
	_row(right, "3 · Modules, optional", [
		["core", "Charge  %d" % Cfg.CORE.cost, func(): return d.core, func(): d.core = not d.core],
		["circuit", "Computer  %d" % Cfg.CIRCUIT.cost, func(): return d.circuit, func(): d.circuit = not d.circuit],
	])
	_stock = UiTheme.label("", UiTheme.small(), UiTheme.AMBER)
	_stock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_stock)
	_go = UiTheme.button("BUILD", _build)
	_go.custom_minimum_size.y = UiTheme.px(50)
	right.add_child(_go)
	right.add_child(UiTheme.label("Citadel turret", UiTheme.small(), UiTheme.DIM))
	_gun = UiTheme.button("", func():
		var why := w.upgrade_gun(0, base.id)
		if why != "":
			failed.emit(why)
		refresh())
	UiTheme.compact(_gun)
	right.add_child(_gun)
	refresh()


func _row(parent: VBoxContainer, title: String, items: Array) -> void:
	parent.add_child(UiTheme.label(title, UiTheme.small(), UiTheme.DIM))
	var row := HBoxContainer.new()
	parent.add_child(row)
	for it in items:
		var key: String = it[0]
		var on: Callable = it[2]
		var act: Callable = it[3]
		var b := UiTheme.button(it[1], func():
			act.call()
			_info.text = HELP[key]
			refresh())
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.compact(b)
		row.add_child(b)
		_toggles.append([b, on])


func _toggle_weapon(k: String) -> void:
	if design.weapons.has(k):
		design.weapons.erase(k)
	else:
		design.weapons.append(k)
		design.weapons.sort()


func _build() -> void:
	var res = w.build(0, design, base.id)
	if res is String:
		failed.emit(res)
		return
	w.set_order(res, GData.Order.make(after))
	built.emit(res)
	refresh()


## Re-reads resources; returns false once the base is no longer yours.
func refresh() -> bool:
	for t in _toggles:
		(t[0] as Button).set_pressed_no_signal(t[1].call())
	last_design = design.copy()
	last_order = after
	_preview.show_design(design, w.factions[0])
	var st := Cfg.stats(design)
	var q := Cfg.quote(w.res[0], design)
	var from_stock := 0.0
	for k in q.parts:
		from_stock += q.parts[k]
	var credits := ceili(q.credits - 1e-4)
	_stats.text = "HP %d   SPEED %.1f   DMG %.1f/s   RANGE %s" % [st.max_hp, st.speed, st.dps, ("%.1f" % st.range) if st.range > 0 else "–"]
	var have: PackedStringArray = []
	for k in Cfg.RES_KINDS:
		var v := int(w.res[0][k])
		if k == "general" or v > 0:
			have.append("%s %d" % ["Credits" if k == "general" else Cfg.PART_LABELS[k], v])
	_stock.text = "In stock: " + ", ".join(have)
	var valid := Cfg.is_valid(design)
	var afford := Cfg.can_afford(w.res[0], design)
	var cap := w.alive_count(0) >= Cfg.ROBOT_CAP
	var need := Cfg.missing_licences(design, w.licences(0))
	_go.disabled = not valid or not afford or cap or not need.is_empty()
	var price := "%d parts + %d credits" % [int(from_stock), credits] if from_stock > 0 else "%d credits" % credits
	if not valid:
		_go.text = "Add a weapon or a charge"
	elif not need.is_empty():
		_go.text = "Capture a %s factory first" % Cfg.PART_LABELS[need[0]]
	elif cap:
		_go.text = "Unit cap %d reached" % Cfg.ROBOT_CAP
	elif not afford:
		_go.text = "Need %s" % price
	else:
		_go.text = "BUILD  ·  %s" % price
	var lvl := base.gun_level
	var g: Dictionary = Cfg.GUN_LEVELS[lvl - 1]
	if lvl >= Cfg.GUN_LEVELS.size():
		_gun.text = "Mk %d · range %.1f · damage %.1f · fully upgraded" % [lvl, g.range, g.dmg]
		_gun.disabled = true
	else:
		var nx: Dictionary = Cfg.GUN_LEVELS[lvl]
		_gun.text = "Upgrade to Mk %d · range %.1f, damage %.1f · %d credits" % [lvl + 1, nx.range, nx.dmg, nx.cost]
		_gun.disabled = w.res[0].general < nx.cost
	return base.owner == 0
