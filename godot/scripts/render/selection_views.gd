class_name SelectionViews
extends Node3D
## Selection rings under chosen robots, health bars over damaged or selected
## robots, and a shrinking marker where an order was given.

const TEAM := {0: Color("#35d6ff"), 1: Color("#ff5a3c")}

var world: World
var hf: Heightfield
var selected := {} # robot id -> true
var _rings := {} # id -> MeshInstance3D
var _bars := {} # id -> MeshInstance3D
var _ranks := {} # id -> [Label3D, key]
var _markers: Array = [] # {node, mat, t}
var _ring_mesh: TorusMesh
var _ring_mat: StandardMaterial3D
var _bar_mesh: QuadMesh
var _bar_mat: ShaderMaterial


func _ready() -> void:
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.52
	_ring_mesh.outer_radius = 0.6
	_ring_mesh.rings = 32
	_ring_mesh.ring_segments = 4
	_ring_mat = _flat(Color("#9ff0ff"))
	_bar_mesh = QuadMesh.new()
	_bar_mesh.size = Vector2(0.8, 0.09)
	_bar_mat = ShaderMaterial.new()
	_bar_mat.shader = load("res://shaders/hp_bar.gdshader")


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.disable_receive_shadows = true
	return m


func marker(x: float, z: float, hostile := false) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _ring_mesh
	var m := _flat(Color("#ff6a4a") if hostile else Color("#ffffff"))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(x, hf.ground(x, z) + 0.06, z)
	add_child(mi)
	_markers.append({"node": mi, "mat": m, "t": 0.0})


func _node(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func sync(dt: float, alpha: float, t: float) -> void:
	var seen_ring := {}
	var seen_bar := {}
	for r in world.robots:
		if not r.alive:
			continue
		var x := lerpf(r.px, r.x, alpha)
		var z := lerpf(r.pz, r.z, alpha)
		var g := hf.ground(x, z)
		var sel := selected.has(r.id)
		if sel:
			seen_ring[r.id] = true
			var ring: MeshInstance3D = _rings.get(r.id)
			if ring == null:
				ring = _node(_ring_mesh, _ring_mat)
				_rings[r.id] = ring
			ring.position = Vector3(x, g + 0.05, z)
			ring.scale = Vector3(1, 0.4, 1) * (1.0 + 0.05 * sin(t * 5.0))
		if sel or r.hp < r.max_hp:
			seen_bar[r.id] = true
			var bar: MeshInstance3D = _bars.get(r.id)
			if bar == null:
				bar = _node(_bar_mesh, _bar_mat)
				_bars[r.id] = bar
				bar.set_instance_shader_parameter("fill", TEAM[r.side])
			bar.position = Vector3(x, g + 2.0, z)
			bar.set_instance_shader_parameter("hp", r.hp / r.max_hp)
	_sync_ranks(alpha)
	_drop(_rings, seen_ring)
	_drop(_bars, seen_bar)
	for id in selected.keys():
		if world.robot(id) == null:
			selected.erase(id)
	for i in range(_markers.size() - 1, -1, -1):
		var m: Dictionary = _markers[i]
		m.t += dt
		var k: float = m.t / 0.7
		if k >= 1.0:
			m.node.queue_free()
			_markers.remove_at(i)
			continue
		(m.node as Node3D).scale = Vector3(1, 0.4, 1) * lerpf(1.6, 0.4, k)
		var c: Color = (m.mat as StandardMaterial3D).albedo_color
		(m.mat as StandardMaterial3D).albedo_color = Color(c, 1.0 - k)


## Veteran marks over robots: gold chevrons for combat ranks, green crosses
## for capture ranks.
func _sync_ranks(alpha: float) -> void:
	var seen := {}
	for r in world.robots:
		if not r.alive:
			continue
		var cr: int = r.combat_rank()
		var kr: int = r.capture_rank()
		if cr == 0 and kr == 0:
			continue
		seen[r.id] = true
		var e: Array = _ranks.get(r.id, [])
		var key := "%d%d" % [cr, kr]
		if e.is_empty():
			var l := Label3D.new()
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.no_depth_test = true
			l.font_size = 56
			l.pixel_size = 0.005
			l.outline_size = 10
			l.outline_modulate = Color(0, 0, 0, 0.8)
			add_child(l)
			e = [l, ""]
			_ranks[r.id] = e
		var label: Label3D = e[0]
		if e[1] != key:
			e[1] = key
			label.text = "▲".repeat(cr) + (" " if cr > 0 and kr > 0 else "") + "+".repeat(kr)
			label.modulate = Color("#ffd35a") if cr >= kr else Color("#8dff6a")
		var x := lerpf(r.px, r.x, alpha)
		var z := lerpf(r.pz, r.z, alpha)
		label.position = Vector3(x, hf.ground(x, z) + 2.25, z)
	for id in _ranks.keys():
		if not seen.has(id):
			_ranks[id][0].queue_free()
			_ranks.erase(id)


func _drop(nodes: Dictionary, keep: Dictionary) -> void:
	for id in nodes.keys():
		if not keep.has(id):
			nodes[id].queue_free()
			nodes.erase(id)
