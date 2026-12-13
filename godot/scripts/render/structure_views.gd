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
		var win: MeshInstance3D = null
		var flag_mat: ShaderMaterial = null
		if s.kind == "base":
			flag_mat = ShaderMaterial.new()
			flag_mat.shader = load("res://shaders/flag.gdshader")
			Buildings.hq(n, light, flag_mat, _faction_for(s))
		else:
			win = Buildings.factory(n, light, s.ftype, _faction_for(s))
			Buildings.smoke(n, Vector3(-0.55, 2.4, -0.42), EnvBuilder.is_mobile())
			sign = PartIcons.build(s.ftype)
			sign.position.y = 3.3
			sign.scale = Vector3.ONE * 1.7
			n.add_child(sign)
		var bar := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.6, 0.14)
		bar.mesh = q
		var bm := ShaderMaterial.new()
		bm.shader = load("res://shaders/hp_bar.gdshader")
		bar.material_override = bm
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bar.position.y = 4.6 if s.kind == "factory" else 3.4
		bar.visible = false
		n.add_child(bar)
		_items[s.id] = {"ring": ring, "light": light, "owner": 99, "sign": sign, "s": s, "win": win, "flag": flag_mat, "bar": bar}


func sync(t: float) -> void:
	for id in _items:
		var it: Dictionary = _items[id]
		var s: GData.Struct = it.s
		if it.owner != s.owner:
			it.owner = s.owner
			it.light.emission = TEAM[s.owner]
			it.ring.albedo_color = Color(TEAM[s.owner], 0.55)
			if it.win:
				it.win.material_override = Buildings.M.windows(s.owner == 0)
			if it.flag:
				it.flag.set_shader_parameter("team_color", TEAM[s.owner])
		var bar: MeshInstance3D = it.bar
		bar.visible = s.cap_side != -1 and s.progress > 0.0
		if bar.visible:
			it.ring.albedo_color = Color(TEAM[s.owner].lerp(TEAM[s.cap_side], s.progress), 0.7)
			bar.set_instance_shader_parameter("hp", s.progress)
			bar.set_instance_shader_parameter("fill", TEAM[s.cap_side])
		if it.sign:
			var spin: Node3D = (it.sign as Node3D).get_node("Spin")
			spin.rotation.y = t * 0.8
			(it.sign as Node3D).position.y = 3.5 + sin(t * 1.4 + s.id) * 0.08
		if it.flag:
			it.flag.set_shader_parameter("time_s", t)


## Architecture belongs to the birthplace, ownership is shown by lights/flags.
## A captured factory must not change its physical geometry mid-animation.
func _faction_for(s: GData.Struct) -> String:
	if s.home >= 0:
		return world.factions[s.home]
	var seasons := Seasons.new()
	var list := Factions.quadrant_seasons(world.factions[0], world.factions[1])
	seasons.corner = Vector4(Factions.SEASONS.find(list[0]), Factions.SEASONS.find(list[1]), Factions.SEASONS.find(list[2]), Factions.SEASONS.find(list[3]))
	seasons.size = Vector2(world.map.w, world.map.h)
	var season: String = Factions.SEASONS[seasons.dominant(s.center())]
	for id in Factions.IDS:
		if Factions.get_data(id).season == season:
			return id
	return "ironmark"
