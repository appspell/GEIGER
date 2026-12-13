class_name CameraRig
extends Node3D
## RTS camera: drag to pan, pinch to zoom, twist to rotate; mouse wheel,
## right-drag and WASD/QE on desktop. A short press without movement is a tap.

signal tapped(screen_pos: Vector2, ground: Vector3)

var target := Vector3.ZERO
var dist := 20.0
var yaw := -PI / 4
var pitch := deg_to_rad(52.0)
var bounds := Vector2(64, 64)
var cam: Camera3D

var _touches := {}
var _press_pos := Vector2.ZERO
var _press_time := 0
var _moved := false
var _pinch_d := 0.0
var _pinch_a := 0.0
var _pinch_dist := 0.0
var _pinch_yaw := 0.0
var _rmb := false
var blocker: Callable # (screen_pos) -> bool: true when a UI panel is under the point
var _blocked := false
var shake := 0.0 # seconds of ground tremor left
var orbit := 0.0 # idle spin speed behind menus, radians per second


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 42.0
	cam.near = 0.3
	cam.far = 400.0
	add_child(cam)


func ground_at(sp: Vector2) -> Variant:
	var o := cam.project_ray_origin(sp)
	var d := cam.project_ray_normal(sp)
	if absf(d.y) < 1e-4:
		return null
	var t := -o.y / d.y
	return o + d * t if t > 0 else null


func _over_ui(p: Vector2) -> bool:
	return blocker.is_valid() and blocker.call(p)


func _unhandled_input(e: InputEvent) -> void:
	# touches also arrive as emulated mouse events; handle each gesture once
	if (e is InputEventMouseButton or e is InputEventMouseMotion) and e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			if _touches.is_empty() and _over_ui(e.position):
				_blocked = true
				return
			_touches[e.index] = e.position
			if _touches.size() == 1:
				_press_pos = e.position
				_press_time = Time.get_ticks_msec()
				_moved = false
			else:
				_moved = true
				_start_pinch()
		else:
			if _blocked and _touches.is_empty():
				_blocked = false
				return
			_touches.erase(e.index)
			if _touches.is_empty() and not _moved and Time.get_ticks_msec() - _press_time < 450:
				_emit_tap(e.position)
	elif e is InputEventScreenDrag:
		if _blocked or not _touches.has(e.index):
			return
		var prev: Vector2 = _touches.get(e.index, e.position)
		_touches[e.index] = e.position
		if _touches.size() == 1:
			if e.position.distance_to(_press_pos) > 10:
				_moved = true
			if _moved:
				_pan(prev, e.position)
		elif _touches.size() == 2:
			var p: Array = _touches.values()
			var d: float = p[0].distance_to(p[1])
			var a: float = (p[1] - p[0]).angle()
			dist = clampf(_pinch_dist * _pinch_d / maxf(10.0, d), 8.0, 60.0)
			yaw = _pinch_yaw - (a - _pinch_a)
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist = clampf(dist * 0.9, 8.0, 60.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = clampf(dist * 1.1, 8.0, 60.0)
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			_rmb = e.pressed
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_blocked = _over_ui(e.position)
				_press_pos = e.position
				_press_time = Time.get_ticks_msec()
				_moved = false
			elif not _moved and not _blocked and Time.get_ticks_msec() - _press_time < 450:
				_emit_tap(e.position)
	elif e is InputEventMouseMotion:
		if _rmb:
			yaw -= e.relative.x * 0.006
		elif e.button_mask & MOUSE_BUTTON_MASK_LEFT and not _blocked:
			if e.position.distance_to(_press_pos) > 6:
				_moved = true
			if _moved:
				_pan(e.position - e.relative, e.position)


func _start_pinch() -> void:
	var p: Array = _touches.values()
	_pinch_d = p[0].distance_to(p[1])
	_pinch_a = (p[1] - p[0]).angle()
	_pinch_dist = dist
	_pinch_yaw = yaw


func _pan(a: Vector2, b: Vector2) -> void:
	var g0 = ground_at(a)
	var g1 = ground_at(b)
	if g0 != null and g1 != null:
		target += g0 - g1
		_clamp()


func _emit_tap(sp: Vector2) -> void:
	var g = ground_at(sp)
	tapped.emit(sp, g if g != null else Vector3(NAN, NAN, NAN))


func _clamp() -> void:
	target.x = clampf(target.x, 0.0, bounds.x)
	target.z = clampf(target.z, 0.0, bounds.y)


func _process(dt: float) -> void:
	var f := 0.0
	var s := 0.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): f -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): f += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): s -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): s += 1
	if Input.is_key_pressed(KEY_Q): yaw += dt * 1.6
	if Input.is_key_pressed(KEY_E): yaw -= dt * 1.6
	yaw += orbit * dt
	if f != 0 or s != 0:
		var sp := dist * 1.1 * dt
		target.x += (s * cos(yaw) + f * sin(yaw)) * sp
		target.z += (-s * sin(yaw) + f * cos(yaw)) * sp
		_clamp()
	var h := sin(pitch) * dist
	var r := cos(pitch) * dist
	cam.global_position = target + Vector3(sin(yaw) * r, h, cos(yaw) * r)
	cam.look_at(target, Vector3.UP)
	if shake > 0.0:
		shake -= dt
		var k := minf(1.0, shake) * 0.12
		cam.global_position += Vector3(randf_range(-k, k), randf_range(-k, k), randf_range(-k, k))
