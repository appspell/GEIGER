class_name TrackMarks
extends Node3D
## Footprints and tread marks left by moving robots. Walkers stamp one print
## per step at the planted foot; crawlers lay two tread strips; skimmers leave
## nothing. Snow keeps deep bluish dents longer than earth keeps dark ones.
## Marks are flat meshes in two ring-buffered MultiMeshes, fading with age.

const SNOW := Color(0.3, 0.36, 0.46, 0.8)
const EARTH := Color(0.07, 0.05, 0.03, 0.65)
const LIFE_SNOW := 45.0
const LIFE_EARTH := 22.0

var world: World
var hf: Heightfield
var seasons: Seasons
var _feet: MultiMesh
var _treads: MultiMesh
var _born := {} # MultiMesh -> PackedFloat32Array of birth times
var _life := {} # MultiMesh -> PackedFloat32Array of lifetimes
var _base := {} # MultiMesh -> Array of base colours
var _next := {}
var _state := {} # robot id -> {last, dist, foot}
var _t := 0.0
var _fade_t := 0.0


func setup(mobile: bool) -> void:
	var oval := CylinderMesh.new()
	oval.top_radius = 0.5
	oval.bottom_radius = 0.5
	oval.height = 0.01
	oval.radial_segments = 10
	oval.rings = 1
	var strip := BoxMesh.new()
	strip.size = Vector3(1, 0.01, 1)
	_feet = _layer(oval, 500 if mobile else 1400)
	_treads = _layer(strip, 600 if mobile else 1600)


func _layer(mesh: Mesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 1.0
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	var born := PackedFloat32Array()
	born.resize(count)
	var life := PackedFloat32Array()
	life.resize(count)
	var base: Array = []
	base.resize(count)
	_born[mm] = born
	_life[mm] = life
	_base[mm] = base
	_next[mm] = 0
	return mm


## Lays one flat mark on the terrain, tilted to the slope.
func _stamp(mm: MultiMesh, p: Vector2, heading: float, size: Vector2) -> void:
	var tile := world.map.tile_at(int(floor(p.x)), int(floor(p.y)))
	if tile == Cfg.Tile.CHASM:
		return
	var snow := seasons.dominant(p) == 0 or hf.at(p.x, p.y) > 2.2
	var e := 0.15
	var n := Vector3(hf.at(p.x - e, p.y) - hf.at(p.x + e, p.y), 2.0 * e, hf.at(p.x, p.y - e) - hf.at(p.x, p.y + e)).normalized()
	var fwd := Vector3(cos(heading), 0, sin(heading))
	var x := (fwd - n * fwd.dot(n)).normalized()
	var z := x.cross(n).normalized()
	var basis := Basis(x * size.x, n, z * size.y)
	var pos := Vector3(p.x, hf.at(p.x, p.y) + 0.025, p.y)
	var i: int = _next[mm]
	_next[mm] = (i + 1) % mm.instance_count
	mm.visible_instance_count = maxi(mm.visible_instance_count, i + 1)
	mm.set_instance_transform(i, Transform3D(basis, pos))
	var c := SNOW if snow else EARTH
	mm.set_instance_color(i, c)
	_born[mm][i] = _t
	_life[mm][i] = LIFE_SNOW if snow else LIFE_EARTH
	_base[mm][i] = c


func sync(dt: float, alpha: float) -> void:
	_t += dt
	for r in world.robots:
		if not r.alive or r.design.chassis == "hover":
			continue
		var p := Vector2(lerpf(r.px, r.x, alpha), lerpf(r.pz, r.z, alpha))
		var st: Dictionary = _state.get(r.id, {})
		if st.is_empty():
			st = {"last": p, "dist": 0.0, "foot": 1.0}
			_state[r.id] = st
		var step: float = p.distance_to(st.last)
		st.last = p
		if step > 1.0: # teleport / respawn guard
			continue
		st.dist += step
		var side := Vector2(-sin(r.heading), cos(r.heading))
		if r.design.chassis == "tracks":
			if st.dist >= 0.3:
				st.dist = 0.0
				for s in [-1.0, 1.0]:
					_stamp(_treads, p + side * 0.27 * s, r.heading, Vector2(0.3, 0.16))
		else:
			if st.dist >= 0.5:
				st.dist = 0.0
				st.foot = -st.foot
				_stamp(_feet, p + side * 0.2 * st.foot, r.heading, Vector2(0.26, 0.17))
	_fade_t -= dt
	if _fade_t <= 0.0:
		_fade_t = 0.5
		_fade(_feet)
		_fade(_treads)
		for id in _state.keys():
			if world.robot(id) == null:
				_state.erase(id)


func _fade(mm: MultiMesh) -> void:
	var born: PackedFloat32Array = _born[mm]
	var life: PackedFloat32Array = _life[mm]
	var base: Array = _base[mm]
	for i in mm.visible_instance_count:
		if base[i] == null:
			continue
		var k := clampf((_t - born[i]) / life[i], 0.0, 1.0)
		var c: Color = base[i]
		mm.set_instance_color(i, Color(c, c.a * (1.0 - k * k)))
