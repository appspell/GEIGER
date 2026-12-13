class_name PartIcons
extends RefCounted
## Floating 3D pictogram over each factory: a glowing model of the part it
## makes, on a disc in the part colour, with the name underneath. Geometry
## only, so it reads at any zoom without textures.

const P = preload("res://scripts/render/robot_parts.gd")


static func build(kind: String) -> Node3D:
	var root := Node3D.new()
	var col: Color = Cfg.PART_COLORS[kind]
	var glow := P.glow(col, 2.2)
	var bright := P.glow(col.lightened(0.45), 3.0)
	var dark := P.metal(Color("#1f1d1a"), 0.5)
	var spin := Node3D.new()
	spin.name = "Spin"
	root.add_child(spin)
	match kind:
		"chassis": # a road wheel with a leg strut: running gear
			P.torus(spin, 0.26, 0.07, glow, Vector3.ZERO, Vector3(PI / 2, 0, 0))
			P.cyl(spin, 0.1, 0.1, 0.1, bright, Vector3.ZERO, Vector3(PI / 2, 0, 0), 10)
			for i in 6:
				var a := i * TAU / 6.0
				P.box(spin, Vector3(0.05, 0.05, 0.2), glow, Vector3(cos(a) * 0.17, sin(a) * 0.17, 0), Vector3(0, 0, a))
		"cannon": # twin barrels on a breech
			P.box(spin, Vector3(0.22, 0.2, 0.24), glow, Vector3(-0.12, 0, 0))
			for z in [-0.06, 0.06]:
				P.cyl(spin, 0.045, 0.045, 0.5, bright, Vector3(0.2, 0.02, z), Vector3(0, 0, PI / 2), 10)
		"rocket": # a rocket with fins
			P.cyl(spin, 0.08, 0.08, 0.42, glow, Vector3.ZERO, Vector3.ZERO, 12)
			P.cyl(spin, 0.0, 0.08, 0.18, bright, Vector3(0, 0.3, 0), Vector3.ZERO, 12)
			for i in 3:
				var a := i * TAU / 3.0
				P.box(spin, Vector3(0.02, 0.14, 0.12), bright, Vector3(cos(a) * 0.09, -0.16, sin(a) * 0.09), Vector3(0, -a, 0))
		"laser": # a focusing rod with lens rings
			P.cyl(spin, 0.03, 0.03, 0.62, bright, Vector3.ZERO, Vector3(0, 0, PI / 2), 8)
			for x in [-0.18, 0.0, 0.18]:
				P.torus(spin, 0.09, 0.025, glow, Vector3(x, 0, 0), Vector3(0, 0, PI / 2))
			P.sphere(spin, 0.06, bright, Vector3(0.33, 0, 0))
		"core": # a fuel canister inside an orbit ring
			P.cyl(spin, 0.11, 0.11, 0.3, glow, Vector3.ZERO, Vector3.ZERO, 12)
			P.cyl(spin, 0.12, 0.12, 0.04, dark, Vector3(0, 0.15, 0), Vector3.ZERO, 12)
			P.cyl(spin, 0.12, 0.12, 0.04, dark, Vector3(0, -0.15, 0), Vector3.ZERO, 12)
			P.torus(spin, 0.28, 0.02, bright, Vector3.ZERO, Vector3(0.5, 0, 0.3))
			P.torus(spin, 0.28, 0.02, bright, Vector3.ZERO, Vector3(-0.5, 0, -0.3))
		"circuit": # a dish on a mast: the targeting computer
			P.cyl(spin, 0.26, 0.05, 0.08, glow, Vector3(0, 0.12, 0), Vector3(0.5, 0, 0), 14)
			P.cyl(spin, 0.025, 0.025, 0.3, bright, Vector3(0, -0.05, 0))
			P.sphere(spin, 0.05, bright, Vector3(0, 0.2, -0.1))
			P.box(spin, Vector3(0.24, 0.08, 0.16), glow, Vector3(0, -0.2, 0))
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.42
	dm.bottom_radius = 0.42
	dm.height = 0.02
	disc.mesh = dm
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_color = Color(col, 0.28)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc.material_override = dmat
	disc.position.y = -0.42
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	var label := Label3D.new()
	label.text = Cfg.PART_LABELS[kind].to_upper()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 64
	label.pixel_size = 0.0055
	label.outline_size = 12
	label.modulate = col.lightened(0.3)
	label.outline_modulate = Color(0, 0, 0, 0.85)
	label.position.y = -0.62
	label.no_depth_test = true
	root.add_child(label)
	for c in spin.get_children():
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root
