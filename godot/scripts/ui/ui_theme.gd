class_name UiTheme
extends RefCounted
## Shared look of every panel: dark field-radio glass, amber trim, team cyan.
## Sizes are given in physical points and converted to canvas units, so a
## button is at least 44 pt on a phone and stays modest on a desktop.

const INK := Color("#e9dfc6")
const DIM := Color("#a79f8c")
const AMBER := Color("#f0a742")
const CYAN := Color("#35d6ff")
const RED := Color("#ff5a3c")
const GOOD := Color("#9be15d")
const GLASS := Color(0.06, 0.07, 0.07, 0.93)
const GLASS_EDGE := Color(0.94, 0.66, 0.26, 0.45)

static var u := 1.0 # canvas units per physical point


## Recomputes `u` from the window and returns the theme.
static func make(vp: Viewport) -> Theme:
	var scale := DisplayServer.screen_get_scale()
	if OS.get_name() == "Android":
		scale = maxf(1.0, DisplayServer.screen_get_dpi() / 160.0)
	var win := Vector2(DisplayServer.window_get_size())
	var canvas := vp.get_visible_rect().size
	var pts := win.y / maxf(scale, 0.01)
	u = clampf(canvas.y / maxf(pts, 1.0), 0.6, 3.0)
	if not OS.has_feature("mobile"):
		u = 1.2 # desktop: the window is resizable, keep the authored 1600x900 layout
	var t := Theme.new()
	t.default_font_size = font()
	t.set_color("font_color", "Label", INK)
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color("#14110c"))
	t.set_color("font_hover_pressed_color", "Button", Color("#14110c"))
	t.set_color("font_focus_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(INK, 0.4))
	t.set_stylebox("normal", "Button", box(Color(0.13, 0.13, 0.12, 0.92), Color(INK, 0.25)))
	t.set_stylebox("hover", "Button", box(Color(0.2, 0.19, 0.16, 0.95), Color(AMBER, 0.7)))
	t.set_stylebox("pressed", "Button", box(AMBER, AMBER))
	t.set_stylebox("hover_pressed", "Button", box(AMBER.lightened(0.1), Color.WHITE))
	t.set_stylebox("disabled", "Button", box(Color(0.1, 0.1, 0.1, 0.8), Color(INK, 0.12)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("panel", "PanelContainer", box(GLASS, GLASS_EDGE, 12.0))
	t.set_constant("separation", "HBoxContainer", px(6))
	t.set_constant("separation", "VBoxContainer", px(6))
	return t


static func px(points: float) -> int:
	return int(round(points * u))


static func font() -> int:
	return px(15)


static func small() -> int:
	return px(12)


static func tap() -> int:
	return px(44)


static func box(fill: Color, edge: Color, pad := 8.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(maxi(1, px(1.5)))
	s.set_corner_radius_all(px(6))
	s.content_margin_left = px(pad + 2)
	s.content_margin_right = px(pad + 2)
	s.content_margin_top = px(pad * 0.6)
	s.content_margin_bottom = px(pad * 0.6)
	return s


## Tighter padding for rows of several part buttons.
static func compact(b: Button) -> void:
	b.add_theme_font_size_override("font_size", small())
	b.add_theme_stylebox_override("normal", box(Color(0.13, 0.13, 0.12, 0.92), Color(INK, 0.25), 3.0))
	b.add_theme_stylebox_override("hover", box(Color(0.2, 0.19, 0.16, 0.95), Color(AMBER, 0.7), 3.0))
	b.add_theme_stylebox_override("pressed", box(AMBER, AMBER, 3.0))
	b.add_theme_stylebox_override("hover_pressed", box(AMBER.lightened(0.1), Color.WHITE, 3.0))


static func button(text: String, on_press: Callable, toggle := false) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = toggle
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(tap(), tap())
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.pressed.connect(on_press)
	return b


static func label(text: String, size := 0, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size if size > 0 else font())
	l.add_theme_color_override("font_color", color)
	return l


static func panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	return p


## Header row: title on the left, a close button on the right.
static func header(title: String, on_close: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := label(title, px(17), AMBER)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	if on_close.is_valid():
		h.add_child(button("✕", on_close))
	return h
