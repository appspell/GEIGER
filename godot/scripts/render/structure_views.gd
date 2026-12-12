class_name StructureViews
extends Node3D
## Bases (concrete bunkers with a mast) and factories (rusty works with a
## glowing part sign), with a capture ring in the owner's colour.

const P = preload("res://scripts/render/robot_parts.gd")
const TEAM := {0: Color("#35d6ff"), 1: Color("#ff5a3c"), -1: Color("#8a97a8")}

var world: World
var hf: Heightfield
var _items := {} # id -> {ring_mat, light_mat, owner, sign}


func build_all() -> void:
	var concrete := P.paint(Color("#8e8574"), 0.15)
	var rust := P.paint(Color("#7d6a58"), 0.9)
	var dark := P.metal(Color("#2a2520"), 0.65)
	var steel := P.metal(Color("#b9b2a6"), 0.3)
	for s in world.map.structures:
		var n := Node3D.new()
		var c = s.center()
		n.position = Vector3(c.x, hf.at(c.x, c.y), c.y)
		add_child(n)
		var light := StandardMaterial3D.new()
		light.albedo_color = Color.BLACK
		light.emission_enabled = true
		light.emission_energy_multiplier = 2.5
		var ring := StandardMaterial3D.new()
		ring.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var R := Economy.capture_radius(s)
		var rm := TorusMesh.new()
		rm.inner_radius = R - 0.06
		rm.outer_radius = R
		rm.rings = 48
		var rmi := MeshInstance3D.new()
		rmi.mesh = rm
		rmi.material_override = ring
		rmi.scale = Vector3(1, 0.05, 1)
		rmi.position.y = 0.05
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(rmi)
		var sign: Node3D = null
		if s.kind == "base":
			P.cyl(n, 1.7, 1.9, 0.25, concrete, Vector3(0, 0.12, 0), Vector3.ZERO, 8)
			P.torus(n, 1.75, 0.03, light, Vector3(0, 0.26, 0))
			P.cyl(n, 0.5, 0.75, 1.0, concrete, Vector3(0, 0.75, 0), Vector3.ZERO, 8)
			P.box(n, Vector3(0.6, 0.12, 0.08), dark, Vector3(0.45, 0.85, 0)) # firing slit
			P.cyl(n, 0.03, 0.05, 1.8, steel, Vector3(0.2, 2.1, 0.2)) # radio mast
			P.sphere(n, 0.06, light, Vector3(0.2, 3.0, 0.2))
			for i in 8:
				var a := i * TAU / 8
				P.box(n, Vector3(0.12, 0.55, 0.12), concrete, Vector3(cos(a) * 1.5, 0.5, sin(a) * 1.5))
		else:
			P.box(n, Vector3(1.2, 0.75, 1.2), rust, Vector3(0, 0.38, 0))
			P.box(n, Vector3(1.32, 0.08, 1.32), dark, Vector3(0, 0.78, 0))
			P.box(n, Vector3(1.22, 0.06, 1.22), light, Vector3(0, 0.56, 0))
			P.cyl(n, 0.11, 0.14, 0.9, rust, Vector3(0.4, 1.1, -0.4)) # chimney
			P.cyl(n, 0.25, 0.25, 0.5, steel, Vector3(-0.35, 1.0, 0.35)) # tank
			sign = Node3D.new()
			sign.position.y = 1.35
			n.add_child(sign)
			P.sphere(sign, 0.18, P.glow(Cfg.PART_COLORS[s.ftype], 2.4))
		_items[s.id] = {"ring": ring, "light": light, "owner": 99, "sign": sign, "s": s}


func sync(t: float) -> void:
	for id in _items:
		var it: Dictionary = _items[id]
		var s: GData.Struct = it.s
		if it.owner != s.owner:
			it.owner = s.owner
			it.light.emission = TEAM[s.owner]
			it.ring.albedo_color = Color(TEAM[s.owner], 0.55)
		if s.cap_side != -1:
			it.ring.albedo_color = Color(TEAM[s.owner].lerp(TEAM[s.cap_side], s.progress), 0.7)
		if it.sign:
			it.sign.position.y = 1.35 + sin(t * 2.0 + id) * 0.07
