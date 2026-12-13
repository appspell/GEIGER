class_name FxViews
extends Node3D
## Combat effects read from the simulation: shells and rockets in flight,
## lance beams, muzzle flashes, impacts, wreck explosions and the fusion blast.
## Imported raster smoke/fire billboards and stretched beams; bounded on phones.

const FIRE := Color("#ffb347")
const MAX_LIGHTS := 4

var world: World
var hf: Heightfield
var _puffs: Array = [] # {node, mat, t, dur, r0, r1, rise, a0}
var _beams: Array = [] # {node, mat, t, dur}
var _shells := {} # projectile -> {node, trail_t}
var _lights: Array = [] # {light, t, dur, e0}
var _quad: QuadMesh
var _puff_limit := 160
var _smoke_tex: Texture2D
var _flash_tex: Texture2D
var _fire_tex: Texture2D
var _shell_mesh: CapsuleMesh
var _rocket_mesh: CylinderMesh
var _beam_mesh: CylinderMesh
var _ring_mesh: TorusMesh
var _shell_mat: StandardMaterial3D
var _rocket_mat: StandardMaterial3D


func _ready() -> void:
	_quad = QuadMesh.new()
	_quad.size = Vector2.ONE
	_puff_limit = 80 if EnvBuilder.is_mobile() else 160
	_smoke_tex = load("res://assets/textures/fx/smoke.png")
	_flash_tex = load("res://assets/textures/fx/flash.png")
	_fire_tex = load("res://assets/textures/fx/explosion.png")
	_shell_mesh = CapsuleMesh.new()
	_shell_mesh.radius = 0.045
	_shell_mesh.height = 0.32
	_rocket_mesh = CylinderMesh.new()
	_rocket_mesh.top_radius = 0.04
	_rocket_mesh.bottom_radius = 0.05
	_rocket_mesh.height = 0.3
	_beam_mesh = CylinderMesh.new()
	_beam_mesh.top_radius = 0.035
	_beam_mesh.bottom_radius = 0.035
	_beam_mesh.height = 1.0
	_beam_mesh.radial_segments = 6
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.92
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.rings = 32
	_ring_mesh.ring_segments = 4
	_shell_mat = _glow_mat(Color("#ffd66b"), 4.0)
	_rocket_mat = _glow_mat(Color("#ff8a3a"), 3.0)


func _glow_mat(c: Color, energy: float, additive := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r * energy, c.g * energy, c.b * energy, c.a) if additive else c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.no_depth_test = false
	m.disable_receive_shadows = true
	return m


func _sprite_mat(tex: Texture2D, c: Color, energy := 1.0, additive := false) -> StandardMaterial3D:
	var m := _glow_mat(c, energy, additive)
	m.albedo_texture = tex
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m


func _y(x: float, z: float, lift: float) -> Vector3:
	return Vector3(x, hf.ground(x, z) + lift, z)


func handle(events: Array) -> void:
	for e in events:
		var d: Dictionary = e[1]
		match e[0]:
			"shot":
				var from := _y(d.x, d.z, 1.5 if d.from < 0 else 0.85)
				puff(from, Color("#ffe2a0"), 0.06, 0.28, 0.12, 0.0)
				if d.weapon == "laser":
					_beam(from, _y(d.tx, d.tz, 0.7 if d.hit else 0.15), Cfg.team_color(int(d.side)).lightened(0.35))
			"impact":
				var big: bool = d.weapon == "rocket"
				var p := _y(d.x, d.z, 0.45 if d.hit else 0.1)
				puff(p, FIRE, 0.1, 0.75 if big else 0.4, 0.3 if big else 0.18, 0.2)
				if big:
					smoke(p, 0.5, 1.2)
			"death":
				var p := _y(d.x, d.z, 0.5)
				puff(p, FIRE, 0.25, 1.6, 0.45, 0.6)
				puff(p + Vector3(0, 0.3, 0), Color("#fff0c0"), 0.1, 0.9, 0.2, 0.3)
				smoke(p, 0.9, 2.6)
				_flash(p, FIRE, 6.0, 0.5)
			"strike_warn":
				_warn_ring(_y(d.x, d.z, 0.05), float(d.r))
			"strike":
				var p := _y(d.x, d.z, 0.1)
				_beam(p + Vector3(randf_range(-1, 1), 16, randf_range(-1, 1)), p, Color("#d8ecff"), 0.09, 0.25)
				puff(p, Color("#e6f2ff"), 0.2, 1.4, 0.3, 0.2)
				smoke(p, 0.8, 2.0)
				_flash(p + Vector3(0, 3, 0), Color("#cfe4ff"), 18.0, 0.35)
			"hazard":
				if d.kind == "tremor" and d.phase == "start":
					for i in 14:
						var a := randf() * TAU
						var rr := sqrt(randf()) * float(d.r)
						smoke(_y(d.x + cos(a) * rr, d.z + sin(a) * rr, 0.2), 0.9, 3.0)
			"rank":
				var r := world.robot(int(d.id))
				if r:
					var c := Color("#ffd35a") if d.kind == "combat" else Color("#8dff6a")
					puff(_y(r.x, r.z, 1.4), c, 0.1, 0.8, 0.6, 1.2)
			"blast":
				var p := _y(d.x, d.z, 0.4)
				puff(p, Color("#c8ffb0"), 0.4, float(d.r) * 1.05, 0.9, 0.0)
				puff(p, Color("#ffffff"), 0.2, float(d.r) * 0.5, 0.35, 0.5)
				smoke(p, float(d.r) * 0.6, 3.5)
				_flash(p, Color("#b6ff9c"), 14.0, 1.0)


## A fading textured billboard: grows from r0 to r1 over dur seconds.
func puff(p: Vector3, c: Color, r0: float, r1: float, dur: float, rise: float) -> void:
	if _puffs.size() >= _puff_limit: return
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fire := c == FIRE and dur >= 0.25
	var m := _sprite_mat(_fire_tex if fire else _flash_tex, Color.WHITE if fire else c, 1.8, true)
	mi.material_override = m
	mi.position = p
	mi.scale = Vector3.ONE * r0 * 2.0
	add_child(mi)
	_puffs.append({"node": mi, "mat": m, "t": 0.0, "dur": dur, "r0": r0, "r1": r1, "rise": rise, "base": m.albedo_color})


func smoke(p: Vector3, size: float, dur: float, count := 3) -> void:
	for i in count:
		if _puffs.size() >= _puff_limit: return
		var mi := MeshInstance3D.new()
		mi.mesh = _quad
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := _sprite_mat(_smoke_tex, Color(0.27, 0.26, 0.24, 0.48))
		mi.material_override = m
		mi.position = p + Vector3(randf_range(-0.2, 0.2), i * 0.15, randf_range(-0.2, 0.2))
		mi.scale = Vector3.ONE * size * 0.6
		mi.visible = i == 0
		add_child(mi)
		_puffs.append({"node": mi, "mat": m, "t": -i * 0.12, "dur": dur, "r0": size * 0.3, "r1": size, "rise": 0.9, "base": m.albedo_color})


## Red ring on the ground where lightning will strike.
func _warn_ring(p: Vector3, r: float) -> void:
	# Telegraphs stay visible even when cosmetic particles reach their cap.
	var mi := MeshInstance3D.new()
	mi.mesh = _ring_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := _glow_mat(Color("#ff4a2a"), 2.0)
	mi.material_override = m
	mi.position = p
	add_child(mi)
	_puffs.append({"node": mi, "mat": m, "t": 0.0, "dur": 1.5, "r0": r * 0.5, "r1": r * 0.5, "rise": 0.0, "base": m.albedo_color, "flat": true})


func _beam(a: Vector3, b: Vector3, c: Color, width := 1.0, dur := 0.16) -> void:
	if _beams.size() >= 48: return
	var mi := MeshInstance3D.new()
	mi.mesh = _beam_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := _glow_mat(c, 4.0)
	mi.material_override = m
	add_child(mi)
	var len := a.distance_to(b)
	mi.position = (a + b) * 0.5
	if len > 0.01:
		var dir := (b - a) / len
		var axis := Vector3.UP.cross(dir)
		var basis := Basis.IDENTITY
		if axis.length() > 1e-4:
			basis = Basis(axis.normalized(), acos(clampf(Vector3.UP.dot(dir), -1.0, 1.0)))
		mi.basis = basis.scaled(Vector3(1, len, 1))
	if width != 1.0:
		mi.basis = mi.basis.scaled_local(Vector3(width / 0.035, 1, width / 0.035))
	_beams.append({"node": mi, "mat": m, "t": 0.0, "dur": dur, "base": m.albedo_color})
	puff(b, c, 0.08, 0.3, 0.14, 0.0)


func _flash(p: Vector3, c: Color, energy: float, dur: float) -> void:
	if _lights.size() >= MAX_LIGHTS:
		return
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = energy
	l.omni_range = 5.0
	l.shadow_enabled = false
	l.position = p + Vector3(0, 0.6, 0)
	add_child(l)
	_lights.append({"light": l, "t": 0.0, "dur": dur, "e0": energy})


func sync(dt: float, _alpha: float) -> void:
	_sync_shells(dt)
	for i in range(_puffs.size() - 1, -1, -1):
		var f: Dictionary = _puffs[i]
		f.t += dt
		var k: float = f.t / f.dur
		var n: MeshInstance3D = f.node
		n.visible = f.t >= 0.0
		if not n.visible: continue
		if k >= 1.0:
			n.queue_free()
			_puffs.remove_at(i)
			continue
		k = maxf(k, 0.0)
		var e := 1.0 - pow(1.0 - k, 3.0)
		n.scale = Vector3.ONE * lerpf(f.r0, f.r1, e) * 2.0
		if f.get("flat", false):
			n.scale = Vector3(1, 0.3, 1) * f.r0 * 2.0 * (1.0 + 0.1 * sin(f.t * 20.0))
		n.position.y += f.rise * dt
		var c: Color = f.base
		var fade := (0.4 + 0.6 * k) if f.get("flat", false) else (1.0 - k)
		(f.mat as StandardMaterial3D).albedo_color = Color(c, c.a * fade)
	for i in range(_beams.size() - 1, -1, -1):
		var b: Dictionary = _beams[i]
		b.t += dt
		if b.t >= b.dur:
			b.node.queue_free()
			_beams.remove_at(i)
			continue
		var c: Color = b.base
		(b.mat as StandardMaterial3D).albedo_color = Color(c, 1.0 - b.t / b.dur)
	for i in range(_lights.size() - 1, -1, -1):
		var l: Dictionary = _lights[i]
		l.t += dt
		if l.t >= l.dur:
			l.light.queue_free()
			_lights.remove_at(i)
			continue
		(l.light as OmniLight3D).light_energy = l.e0 * (1.0 - l.t / l.dur)


## Shells and rockets mirror world.projectiles; rockets leave a smoke trail.
func _sync_shells(dt: float) -> void:
	var seen := {}
	for p in world.projectiles:
		seen[p] = true
		var v: Dictionary = _shells.get(p, {})
		if v.is_empty():
			var mi := MeshInstance3D.new()
			mi.mesh = _rocket_mesh if p.weapon == "rocket" else _shell_mesh
			mi.material_override = _rocket_mat if p.weapon == "rocket" else _shell_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			v = {"node": mi, "trail": 0.0}
			_shells[p] = v
		var k := clampf(p.t / p.dur, 0.0, 1.0)
		var arc: float = sin(k * PI) * (1.2 if p.weapon == "rocket" else 0.25) * p.s.distance_to(p.t_pos) / 6.0
		var pos := _y(p.p.x, p.p.y, 0.8 + arc)
		var n: MeshInstance3D = v.node
		var dir := Vector3(p.t_pos.x - p.s.x, 0, p.t_pos.y - p.s.y).normalized()
		if dir.length() > 0.0 and pos.distance_to(pos + dir) > 0.0:
			n.look_at_from_position(pos, pos + dir, Vector3.UP)
			n.rotate_object_local(Vector3.RIGHT, PI / 2)
		n.position = pos
		if p.weapon == "rocket":
			v.trail -= dt
			if v.trail <= 0.0:
				v.trail = 0.1 if EnvBuilder.is_mobile() else 0.065
				smoke(pos, 0.22, 0.6, 1)
	for p in _shells.keys():
		if not seen.has(p):
			_shells[p].node.queue_free()
			_shells.erase(p)
