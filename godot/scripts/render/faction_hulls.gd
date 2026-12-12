class_name FactionHulls
extends RefCounted
## Four independent silhouettes. Forward is +X; weapon hardpoints use ±Z.
const P = preload("res://scripts/render/robot_parts.gd")


static func build(n: Node3D, id: String, m: Dictionary) -> Dictionary:
	match id:
		"ironmark":
			_ironmark(n, m)
			return {"shoulder": Vector3(0.03, 0.35, 0.29), "top": Vector3(-0.1, 0.58, 0)}
		"stiltborn":
			_stiltborn(n, m)
			return {"shoulder": Vector3(0.07, 0.21, 0.25), "top": Vector3(-0.16, 0.38, 0)}
		"kettle":
			_kettle(n, m)
			return {"shoulder": Vector3(0.02, 0.27, 0.26), "top": Vector3(-0.04, 0.54, 0)}
		_:
			_hoarfrost(n, m)
			return {"shoulder": Vector3(0.08, 0.18, 0.33), "top": Vector3(-0.08, 0.4, 0)}


static func _ironmark(n: Node3D, m: Dictionary) -> void:
	# Upright locomotive cab, a high rounded engine bonnet and two exhausts.
	P.armor(n, Vector3(0.39, 0.47, 0.43), m.paint, Vector3(-0.03, 0.27, 0), Vector3.ZERO, 0.045)
	P.armor(n, Vector3(0.16, 0.28, 0.37), m.trim, Vector3(0.2, 0.2, 0), Vector3(0, 0, -0.12))
	P.armor(n, Vector3(0.44, 0.065, 0.48), m.trim, Vector3(-0.03, 0.53, 0))
	P.cyl(n, 0.11, 0.11, 0.025, m.steel, Vector3(-0.05, 0.575, 0), Vector3.ZERO, 12)
	P.cyl(n, 0.08, 0.08, 0.035, m.paint, Vector3(-0.05, 0.59, 0), Vector3.ZERO, 12)
	for side in [-1, 1]:
		P.armor(n, Vector3(0.3, 0.1, 0.17), m.paint, Vector3(0, 0.39, side * 0.28))
		P.box(n, Vector3(0.03, 0.35, 0.035), m.steel, Vector3(0.176, 0.3, side * 0.175))
		P.cyl(n, 0.025, 0.033, 0.31, m.dark, Vector3(-0.23, 0.5, side * 0.13), Vector3.ZERO, 8)
		P.cyl(n, 0.037, 0.037, 0.035, m.steel, Vector3(-0.23, 0.66, side * 0.13), Vector3.ZERO, 8)
		P.hose(n, [Vector3(-0.19, 0.38, side * 0.23), Vector3(-0.28, 0.24, side * 0.27), Vector3(-0.25, 0.09, side * 0.23)], 0.012, m.rubber)
		P.cyl(n, 0.035, 0.04, 0.025, m.dark, Vector3(0.297, 0.32, side * 0.115), Vector3(0, 0, -PI / 2), 10)
		P.cyl(n, 0.025, 0.025, 0.028, m.lamp, Vector3(0.31, 0.32, side * 0.115), Vector3(0, 0, -PI / 2), 10)
	# Recessed radiator and narrow vision slit.
	P.box(n, Vector3(0.015, 0.16, 0.25), m.dark, Vector3(0.28, 0.16, 0))
	for z in [-0.1, -0.06, -0.02, 0.02, 0.06, 0.1]:
		P.box(n, Vector3(0.018, 0.15, 0.009), m.steel, Vector3(0.29, 0.16, z))
	P.box(n, Vector3(0.018, 0.035, 0.19), m.eye, Vector3(0.173, 0.43, 0))
	P.bolts(n, m.steel, [Vector3(0.18, 0.12, -0.17), Vector3(0.18, 0.12, 0.17), Vector3(0.18, 0.47, -0.17), Vector3(0.18, 0.47, 0.17)])


static func _stiltborn(n: Node3D, m: Dictionary) -> void:
	# Narrow horizontal survey cabin, open undercarriage, asymmetrical antenna.
	P.armor(n, Vector3(0.57, 0.22, 0.34), m.paint, Vector3(0.02, 0.24, 0), Vector3(0, 0, -0.05), 0.04)
	P.armor(n, Vector3(0.32, 0.05, 0.4), m.trim, Vector3(-0.04, 0.385, 0))
	P.armor(n, Vector3(0.13, 0.14, 0.27), m.trim, Vector3(0.31, 0.23, 0), Vector3(0, 0, 0.15))
	P.box(n, Vector3(0.012, 0.06, 0.2), m.dark, Vector3(0.38, 0.26, 0))
	for z in [-0.065, 0.065]:
		P.box(n, Vector3(0.016, 0.027, 0.06), m.eye, Vector3(0.39, 0.26, z))
	for side in [-1, 1]:
		P.strut(n, Vector3(-0.25, 0.02, side * 0.17), Vector3(0.25, 0.12, side * 0.2), 0.022, m.steel)
		P.cyl(n, 0.07, 0.08, 0.28, m.trim, Vector3(-0.19, 0.22, side * 0.22), Vector3(0, 0, PI / 2), 10)
		P.hose(n, [Vector3(-0.24, 0.2, side * 0.22), Vector3(-0.31, 0.03, side * 0.25), Vector3(-0.1, -0.03, side * 0.24), Vector3(0.08, 0.11, side * 0.2)], 0.014, m.rubber)
		P.box(n, Vector3(0.18, 0.02, 0.02), m.steel, Vector3(-0.03, 0.31, side * 0.19))
	P.strut(n, Vector3(-0.2, 0.39, -0.12), Vector3(-0.24, 0.72, -0.12), 0.006, m.steel)
	P.box(n, Vector3(0.16, 0.018, 0.018), m.steel, Vector3(-0.24, 0.65, -0.12))
	P.cyl(n, 0.034, 0.034, 0.02, m.lamp, Vector3(0.1, 0.41, 0.1), Vector3(0, 0, -PI / 2), 10)
	P.bolts(n, m.steel, [Vector3(0.38, 0.18, -0.11), Vector3(0.38, 0.18, 0.11)])


static func _kettle(n: Node3D, m: Dictionary) -> void:
	# Forward-leaning pressure vessel, copper bands and a rear condenser bank.
	P.cyl(n, 0.17, 0.23, 0.43, m.paint, Vector3(0, 0.26, 0), Vector3(0, 0, -0.12), 14)
	P.sphere(n, 0.175, m.trim, Vector3(0.025, 0.48, 0), true, Vector3(1, 0.55, 1))
	for y in [0.09, 0.28, 0.45]:
		P.cyl(n, 0.225 - y * 0.12, 0.225 - y * 0.12, 0.025, m.brass, Vector3(y * 0.1 - 0.02, y, 0), Vector3.ZERO, 14)
	P.armor(n, Vector3(0.14, 0.32, 0.28), m.dark, Vector3(-0.22, 0.26, 0))
	for z in [-0.1, -0.05, 0.0, 0.05, 0.1]:
		P.cyl(n, 0.012, 0.012, 0.34, m.brass, Vector3(-0.3, 0.29, z), Vector3.ZERO, 6)
	for side in [-1, 1]:
		P.cyl(n, 0.065, 0.075, 0.24, m.trim, Vector3(-0.16, 0.35, side * 0.21), Vector3.ZERO, 10)
		P.hose(n, [Vector3(-0.19, 0.5, side * 0.21), Vector3(-0.16, 0.59, side * 0.26), Vector3(0.1, 0.59, side * 0.21), Vector3(0.15, 0.38, side * 0.18)], 0.013, m.brass)
		P.cyl(n, 0.026, 0.03, 0.27, m.dark, Vector3(-0.19, 0.6, side * 0.13), Vector3(0, 0, 0.12), 8)
	P.cyl(n, 0.08, 0.09, 0.045, m.brass, Vector3(0.21, 0.29, 0), Vector3(0, 0, -PI / 2), 12)
	P.cyl(n, 0.06, 0.06, 0.05, m.dark, Vector3(0.23, 0.29, 0), Vector3(0, 0, -PI / 2), 12)
	P.cyl(n, 0.03, 0.03, 0.055, m.eye, Vector3(0.24, 0.29, 0), Vector3(0, 0, -PI / 2), 10)
	# A proper shuttered furnace, not an emissive whole torso.
	P.box(n, Vector3(0.02, 0.09, 0.16), m.dark, Vector3(0.23, 0.13, 0))
	for z in [-0.055, -0.02, 0.02, 0.055]:
		P.box(n, Vector3(0.023, 0.06, 0.012), m.brass, Vector3(0.245, 0.13, z))


static func _hoarfrost(n: Node3D, m: Dictionary) -> void:
	# Wide low hexagonal icebreaker with layered sloped armour and sealed joints.
	P.cyl(n, 0.25, 0.34, 0.24, m.paint, Vector3(0, 0.15, 0), Vector3(0, PI / 6, 0), 6)
	P.armor(n, Vector3(0.46, 0.12, 0.48), m.trim, Vector3(-0.04, 0.3, 0), Vector3.ZERO, 0.04)
	P.armor(n, Vector3(0.33, 0.13, 0.37), m.paint, Vector3(0.015, 0.39, 0), Vector3.ZERO, 0.035)
	P.armor(n, Vector3(0.12, 0.19, 0.38), m.paint, Vector3(0.26, 0.17, 0), Vector3(0, 0, -0.28))
	for side in [-1, 1]:
		P.armor(n, Vector3(0.4, 0.08, 0.15), m.paint, Vector3(-0.03, 0.26, side * 0.31), Vector3(side * 0.12, 0, 0))
		P.armor(n, Vector3(0.16, 0.22, 0.12), m.trim, Vector3(-0.23, 0.17, side * 0.2))
		P.cyl(n, 0.045, 0.045, 0.03, m.dark, Vector3(0.32, 0.2, side * 0.11), Vector3(0, 0, -PI / 2), 10)
		P.cyl(n, 0.03, 0.03, 0.035, m.lamp, Vector3(0.34, 0.2, side * 0.11), Vector3(0, 0, -PI / 2), 10)
	P.box(n, Vector3(0.015, 0.028, 0.21), m.eye, Vector3(0.18, 0.42, 0))
	P.cyl(n, 0.08, 0.08, 0.028, m.steel, Vector3(-0.08, 0.48, 0), Vector3.ZERO, 10)
	P.box(n, Vector3(0.04, 0.14, 0.03), m.dark, Vector3(-0.15, 0.5, -0.13))
	for z in [-0.13, -0.065, 0.0, 0.065, 0.13]:
		P.box(n, Vector3(0.06, 0.012, 0.025), m.dark, Vector3(-0.2, 0.37, z))
