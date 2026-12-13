class_name Minimap
extends Control
## Map overview: terrain, structures by owner, robots, and the camera's view.
## Tap or drag on it to move the camera.

signal jump(x: float, z: float)

var w: World
var view := Rect2()
var selected := {}
var _bg: ImageTexture
var _redraw_t := 0.0


func _init(p_world: World) -> void:
	w = p_world
	mouse_filter = Control.MOUSE_FILTER_STOP
	var m := w.map
	var img := Image.create(m.w, m.h, false, Image.FORMAT_RGBA8)
	for y in m.h:
		for x in m.w:
			var t := m.tile_at(x, y)
			var c := Color("#4f5a3a")
			if t == Cfg.Tile.WALL:
				c = Color("#6d6659")
			elif t == Cfg.Tile.CHASM:
				c = Color("#2f5a6a")
			elif t == Cfg.Tile.ROUGH:
				c = Color("#5d5a44")
			img.set_pixel(x, y, c)
	_bg = ImageTexture.create_from_image(img)


func _gui_input(e: InputEvent) -> void:
	var press: bool = (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) \
		or (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT)
	if press:
		var p: Vector2 = e.position / size
		jump.emit(clampf(p.x, 0, 1) * w.map.w, clampf(p.y, 0, 1) * w.map.h)
		accept_event()


func _process(dt: float) -> void:
	_redraw_t -= dt
	if _redraw_t <= 0.0:
		_redraw_t = 0.2
		queue_redraw()


func _draw() -> void:
	var m := w.map
	var s := size / Vector2(m.w, m.h)
	draw_texture_rect(_bg, Rect2(Vector2.ZERO, size), false)
	for st in m.structures:
		var c := UiTheme.CYAN if st.owner == 0 else (UiTheme.RED if st.owner == 1 else Color("#c9c3b4"))
		var r := 2.2 if st.kind == "base" else 1.4
		draw_rect(Rect2((Vector2(st.tx, st.ty) + Vector2(0.5 - r, 0.5 - r)) * s, Vector2(r * 2, r * 2) * s), c)
	for r in w.robots:
		if not r.alive:
			continue
		var c := Color.WHITE if selected.has(r.id) else (Color("#a8f2ff") if r.side == 0 else Color("#ffb19f"))
		draw_rect(Rect2(Vector2(r.x, r.z) * s - Vector2(2, 2) * UiTheme.u, Vector2(4, 4) * UiTheme.u), c)
	draw_rect(Rect2(view.position * s, view.size * s), Color(1, 1, 1, 0.75), false, maxf(1.0, UiTheme.u))
	draw_rect(Rect2(Vector2.ZERO, size), UiTheme.GLASS_EDGE, false, maxf(1.0, UiTheme.u * 1.5))
