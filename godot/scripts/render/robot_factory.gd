class_name RobotFactory
extends RefCounted
## Assembles a robot model from a design and a faction. Original retro-diesel
## designs: ribbed torso, pauldrons, hose arms carrying the weapons, a faction
## head, and faction-specific walking gear (biped, stilts, bird legs, crab).
## Static parts are merged per material; moving parts stay separate.

const P = preload("res://scripts/render/robot_parts.gd")


static func build(d: GDesign, side: int, faction_id: String) -> Dictionary:
	var f: Dictionary = Factions.get_data(faction_id)
	var team := Color("#35d6ff") if side == 0 else Color("#ff5a3c")
	var mats := {
		"paint": P.paint(f.paint, 0.7 if faction_id == "kettle" else 0.45),
		"trim": P.paint(f.trim, 0.75),
		"steel": P.metal(Color("#b9b2a6"), 0.3),
		"dark": P.metal(Color("#2a2520"), 0.65),
		"rubber": P.rubber(),
		"brass": P.metal(Color("#a8823e"), 0.35),
		"team": P.glow(team, 2.6),
		"lamp": P.glow(Color("#fff1c8"), 4.0),
		"eye": P.glow(Color("#bfffa0") if side == 0 else Color("#ff4020"), 4.0),
	}
	var root := Node3D.new()
	root.scale = Vector3.ONE * 1.5
	var body := Node3D.new()
	root.add_child(body)
	var legs: Array = []
	var flames: Array = []
	var deck := 0.0
	var chassis_static := Node3D.new()

	match d.chassis:
		"walker":
			deck = _walker(f.legs, chassis_static, body, legs, mats)
		"tracks":
			deck = _tracks(chassis_static, mats)
		_:
			deck = _hover(chassis_static, body, flames, mats)
	body.add_child(P.merge(chassis_static))

	var turret := Node3D.new()
	turret.position.y = deck
	body.add_child(turret)
	var upper := Node3D.new()
	_torso(upper, mats)
	for s in [-1, 1]:
		var pd := P.sphere(upper, 0.1, mats.paint, Vector3(0, 0.24, s * 0.21), true, Vector3(1.1, 0.9, 1))
		pd.rotation.x = s * 0.35
		P.torus(upper, 0.1, 0.012, mats.steel, Vector3(0, 0.24, s * 0.21), Vector3(s * 0.35, 0, 0))
	_arm(upper, 1, d.weapons[0] if d.weapons.size() > 0 else "", mats)
	_arm(upper, -1, d.weapons[1] if d.weapons.size() > 1 else "", mats)
	if d.weapons.size() > 2:
		var top := Node3D.new()
		top.position = Vector3(0, 0.38, 0.16)
		top.scale = Vector3.ONE * 0.8
		upper.add_child(top)
		_weapon(top, d.weapons[2], mats)
	var head := Node3D.new()
	head.position.y = 0.36
	upper.add_child(head)
	_head(head, f.head, mats)
	if d.circuit:
		P.sphere(upper, 0.06, mats.steel, Vector3(-0.08, 0.42, -0.18), true).rotation.z = 1.2
	for z in [-0.07, 0.07]: # twin headlamps
		P.sphere(upper, 0.025, mats.lamp, Vector3(0.16, 0.4, z))
	turret.add_child(P.merge(upper))
	var core_glow: MeshInstance3D = null
	if d.core:
		var can := Node3D.new()
		can.position = Vector3(-0.24, 0.2, 0)
		P.cyl(can, 0.07, 0.07, 0.2, mats.trim)
		P.cyl(can, 0.075, 0.075, 0.025, mats.steel, Vector3(0, 0.1, 0))
		P.cyl(can, 0.075, 0.075, 0.025, mats.steel, Vector3(0, -0.1, 0))
		turret.add_child(can)
		core_glow = P.cyl(can, 0.073, 0.073, 0.1, P.glow(Color("#7dff3a"), 3.0).duplicate())
	return {"root": root, "body": body, "turret": turret, "legs": legs, "flames": flames, "core": core_glow, "deck": deck}


static func _torso(n: Node3D, m: Dictionary) -> void:
	var bands := [0.17, 0.185, 0.195, 0.19, 0.175, 0.15]
	for i in bands.size():
		P.cyl(n, bands[i], bands[i], 0.038, m.paint if i % 2 == 0 else m.trim, Vector3(0, i * 0.042, 0), Vector3.ZERO, 22)
		P.torus(n, bands[i] + 0.002, 0.006, m.dark, Vector3(0, i * 0.042 + 0.02, 0))
	P.sphere(n, 0.15, m.paint, Vector3(0, 0.23, 0), true)
	P.torus(n, 0.197, 0.008, m.team, Vector3(0, 0.105, 0))
	P.box(n, Vector3(0.09, 0.12, 0.2), m.trim, Vector3(-0.17, 0.12, 0)) # power pack
	P.cyl(n, 0.022, 0.026, 0.22, m.dark, Vector3(-0.2, 0.3, 0.07)) # exhaust stack
	P.bolts(n, m.steel, [Vector3(0.17, 0.02, 0.05), Vector3(0.17, 0.02, -0.05), Vector3(0.19, 0.11, 0.07), Vector3(0.19, 0.11, -0.07)])


static func _arm(n: Node3D, side: int, weapon: String, m: Dictionary) -> void:
	var a := Node3D.new()
	a.position = Vector3(0, 0.2, side * 0.24)
	n.add_child(a)
	for i in 5: # corrugated hose
		P.torus(a, 0.034, 0.014, m.rubber, Vector3(0, -i * 0.027, 0))
	var fore := Node3D.new()
	fore.position = Vector3(0.04, -0.15, 0)
	a.add_child(fore)
	if weapon != "":
		_weapon(fore, weapon, m)
	else:
		P.box(fore, Vector3(0.1, 0.06, 0.06), m.trim)
		for z in [-0.02, 0.02]:
			P.box(fore, Vector3(0.07, 0.015, 0.015), m.steel, Vector3(0.07, 0, z))


static func _weapon(n: Node3D, kind: String, m: Dictionary) -> void:
	var along := Vector3(0, 0, -PI / 2) # cylinders along +x
	match kind:
		"cannon":
			P.box(n, Vector3(0.16, 0.1, 0.13), m.trim)
			for z in [-0.032, 0.032]:
				P.cyl(n, 0.018, 0.018, 0.26, m.steel, Vector3(0.2, 0, z), along)
				P.cyl(n, 0.026, 0.026, 0.05, m.dark, Vector3(0.33, 0, z), along)
		"rocket":
			P.box(n, Vector3(0.24, 0.15, 0.17), m.trim)
			for i in 4:
				var y := -0.035 if i < 2 else 0.035
				var z := -0.04 if i % 2 else 0.04
				P.cyl(n, 0.026, 0.026, 0.02, m.rubber, Vector3(0.121, y, z), along)
				P.sphere(n, 0.017, P.glow(Color("#ff7a2a"), 1.4), Vector3(0.12, y, z))
		_:
			P.box(n, Vector3(0.14, 0.09, 0.1), m.dark)
			P.cyl(n, 0.022, 0.022, 0.34, m.steel, Vector3(0.2, 0, 0), along)
			for i in 6:
				P.cyl(n, 0.04, 0.04, 0.008, m.dark, Vector3(0.08 + i * 0.03, 0, 0), along)
			P.sphere(n, 0.03, P.glow(Color("#ff4fd8"), 3.5), Vector3(0.38, 0, 0))


static func _head(n: Node3D, kind: String, m: Dictionary) -> void:
	match kind:
		"dome":
			P.cyl(n, 0.08, 0.1, 0.05, m.dark)
			P.sphere(n, 0.13, m.paint, Vector3(0, 0.03, 0), true)
			P.torus(n, 0.13, 0.018, m.steel, Vector3(0, 0.03, 0))
			P.cyl(n, 0.0, 0.09, 0.08, P.paint(Color("#d9a91f"), 0.3), Vector3(0, 0.17, 0)) # striped cap
			P.sphere(n, 0.045, m.eye, Vector3(0.13, 0.08, 0))
		"visor":
			P.box(n, Vector3(0.22, 0.13, 0.2), m.paint, Vector3(0, 0.07, 0))
			P.box(n, Vector3(0.02, 0.025, 0.16), m.eye, Vector3(0.11, 0.08, 0))
			P.box(n, Vector3(0.24, 0.025, 0.22), m.trim, Vector3(0, 0.13, 0))
			P.cyl(n, 0.006, 0.006, 0.2, m.steel, Vector3(-0.06, 0.24, -0.06))
		"periscope":
			P.cyl(n, 0.09, 0.1, 0.06, m.dark)
			P.sphere(n, 0.11, m.paint, Vector3(0, 0.03, 0), true)
			for z in [-0.04, 0.04]:
				P.sphere(n, 0.028, m.eye, Vector3(0.1, 0.07, z))
			P.cyl(n, 0.022, 0.022, 0.22, m.trim, Vector3(-0.03, 0.22, 0))
			P.box(n, Vector3(0.08, 0.04, 0.045), m.trim, Vector3(0, 0.34, 0))
		_: # "lamp": armoured cowl with one big searchlight eye
			P.box(n, Vector3(0.2, 0.16, 0.22), m.paint, Vector3(-0.02, 0.08, 0))
			P.cyl(n, 0.07, 0.075, 0.06, m.steel, Vector3(0.1, 0.08, 0), Vector3(0, 0, -PI / 2))
			P.cyl(n, 0.058, 0.058, 0.02, m.eye, Vector3(0.135, 0.08, 0), Vector3(0, 0, -PI / 2))
			P.box(n, Vector3(0.24, 0.03, 0.26), m.trim, Vector3(-0.02, 0.17, 0))


## ---- walking gear per faction; returns the deck height ----

static func _walker(kind: String, st: Node3D, body: Node3D, legs: Array, m: Dictionary) -> float:
	match kind:
		"biped":
			var hip := 0.46
			P.box(st, Vector3(0.2, 0.11, 0.3), m.trim, Vector3(0, hip + 0.02, 0))
			for s in [-1, 1]:
				legs.append(_biped_leg(body, Vector3(0, hip, s * 0.14), hip, m, false))
			return 0.5
		"digi":
			var hip := 0.46
			P.box(st, Vector3(0.18, 0.1, 0.26), m.trim, Vector3(0, hip + 0.02, 0))
			for s in [-1, 1]:
				legs.append(_biped_leg(body, Vector3(0, hip, s * 0.13), hip, m, true))
			return 0.5
		"stilt":
			var hip := 0.4
			P.cyl(st, 0.2, 0.15, 0.12, m.trim, Vector3(0, 0.36, 0))
			for i in 4:
				var yaw := PI / 4 + i * PI / 2
				legs.append(_splay_leg(body, yaw, 0.17, hip, Vector3(0.24, 0.26, 0), Vector3(0.38, -hip + 0.07, 0), m))
			return 0.4
		_: # "hexa" crab: six short jointed legs around a wide, low hull
			var hip := 0.3
			P.cyl(st, 0.26, 0.22, 0.12, m.trim, Vector3(0, 0.3, 0), Vector3.ZERO, 6)
			P.torus(st, 0.255, 0.018, m.steel, Vector3(0, 0.33, 0))
			for i in 6:
				var yaw := PI / 6 + i * PI / 3
				legs.append(_splay_leg(body, yaw, 0.22, hip, Vector3(0.16, 0.14, 0), Vector3(0.3, -hip + 0.04, 0), m))
			return 0.36


static func _biped_leg(body: Node3D, at: Vector3, hip: float, m: Dictionary, bird: bool) -> Dictionary:
	var g := Node3D.new()
	g.position = at
	body.add_child(g)
	var thigh := Node3D.new()
	P.box(thigh, Vector3(0.12, 0.1, 0.12), m.dark)
	var knee_pos := Vector3(0.12, -hip * 0.42, 0) if bird else Vector3(0.02, -hip * 0.5, 0)
	P.strut(thigh, Vector3.ZERO, knee_pos, 0.045 if not bird else 0.035, m.paint)
	P.strut(thigh, Vector3(-0.05, -0.03, 0.05), knee_pos + Vector3(-0.04, 0.03, 0.05), 0.012, m.steel) # piston
	g.add_child(P.merge(thigh))
	var knee := Node3D.new()
	knee.position = knee_pos
	g.add_child(knee)
	var shin := Node3D.new()
	P.cyl(shin, 0.065, 0.065, 0.15, m.trim, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	var ankle := Vector3(-0.16, -hip * 0.38, 0) if bird else Vector3(-0.015, -(hip - hip * 0.5) + 0.06, 0)
	P.strut(shin, Vector3.ZERO, ankle, 0.04 if not bird else 0.028, m.trim)
	var foot_y := -(hip - absf(knee_pos.y)) + 0.025
	if bird:
		P.strut(shin, ankle, Vector3(ankle.x + 0.06, foot_y, 0), 0.022, m.dark)
		for a in [-0.5, 0.0, 0.5]:
			P.box(shin, Vector3(0.11, 0.025, 0.03), m.steel, Vector3(ankle.x + 0.06 + cos(a) * 0.05, foot_y, sin(a) * 0.05), Vector3(0, -a, 0))
	else:
		P.box(shin, Vector3(0.06, absf(ankle.y) * 0.7, 0.115), P.paint(Color("#d9a91f"), 0.4), Vector3(0.045, ankle.y * 0.5, 0)) # shin guard
		P.box(shin, Vector3(0.16, 0.05, 0.16), m.dark, Vector3(0.0, foot_y, 0))
		for z in [-0.045, 0.045]:
			P.box(shin, Vector3(0.09, 0.035, 0.05), m.steel, Vector3(0.1, foot_y - 0.005, z))
	knee.add_child(P.merge(shin))
	return {"node": g, "knee": knee, "kind": "biped", "yaw": 0.0}


static func _splay_leg(body: Node3D, yaw: float, r: float, hip: float, knee: Vector3, foot: Vector3, m: Dictionary) -> Dictionary:
	var holder := Node3D.new()
	holder.position = Vector3(cos(yaw) * r, hip, -sin(yaw) * r)
	holder.rotation.y = yaw
	body.add_child(holder)
	var leg := Node3D.new()
	P.sphere(leg, 0.05, m.dark)
	P.strut(leg, Vector3.ZERO, knee, 0.03, m.trim)
	P.strut(leg, Vector3(0.02, -0.05, 0), knee + Vector3(0.02, -0.06, 0), 0.011, m.steel)
	P.sphere(leg, 0.042, m.steel, knee)
	P.strut(leg, knee, foot, 0.024, m.paint)
	P.cyl(leg, 0.065, 0.08, 0.04, m.dark, foot + Vector3(0.01, -0.02, 0))
	holder.add_child(P.merge(leg))
	return {"node": holder, "knee": null, "kind": "splay", "yaw": yaw}


static func _tracks(st: Node3D, m: Dictionary) -> float:
	for s in [-1, 1]:
		P.capsule(st, 0.09, 0.62, m.rubber, Vector3(0, 0.1, s * 0.19), Vector3(0, 0, PI / 2))
		for i in 4:
			P.cyl(st, 0.055, 0.055, 0.03, m.dark, Vector3(-0.21 + i * 0.14, 0.08, s * 0.26), Vector3(PI / 2, 0, 0))
		P.box(st, Vector3(0.66, 0.025, 0.16), m.trim, Vector3(0, 0.2, s * 0.19))
	P.box(st, Vector3(0.46, 0.1, 0.28), m.trim, Vector3(0, 0.24, 0))
	return 0.29


static func _hover(st: Node3D, body: Node3D, flames: Array, m: Dictionary) -> float:
	P.cyl(st, 0.26, 0.22, 0.1, m.trim, Vector3(0, 0.3, 0), Vector3.ZERO, 24)
	P.torus(st, 0.255, 0.018, m.steel, Vector3(0, 0.3, 0))
	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.albedo_color = Color(1.0, 0.6, 0.25, 0.7)
	flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	for i in 4:
		var a := i * PI / 2 + PI / 4
		var p := Vector3(cos(a) * 0.2, 0.2, sin(a) * 0.2)
		P.cyl(st, 0.05, 0.07, 0.1, m.dark, p)
		P.torus(st, 0.065, 0.012, m.brass, p - Vector3(0, 0.05, 0))
		flames.append(P.cyl(body, 0.055, 0.0, 0.22, flame_mat, p - Vector3(0, 0.15, 0)))
	return 0.35


## Walk/idle animation shared by the battlefield and the assembly preview.
static func animate(rm: Dictionary, t: float, speed: float, phase: float) -> void:
	var k := minf(1.0, speed)
	var body: Node3D = rm.body
	for i in rm.legs.size():
		var L: Dictionary = rm.legs[i]
		var n: Node3D = L.node
		if L.kind == "biped":
			var ph = phase * 0.6 + i * PI
			n.rotation.z = sin(ph) * 0.38 * k
			(L.knee as Node3D).rotation.z = -maxf(0.0, cos(ph)) * 0.6 * k
		else:
			var ph = phase * 0.8 + (i % 2) * PI
			n.rotation = Vector3(0, L.yaw + sin(ph) * 0.2 * k, maxf(0.0, cos(ph)) * 0.22 * k)
	if rm.legs.size() > 0:
		body.position.y = absf(sin(phase * 0.6)) * 0.025 * k
	for fl in rm.flames:
		body.position.y = 0.08 + sin(t * 3.0 + phase) * 0.03
		fl.scale = Vector3(1, 0.7 + randf() * 0.6, 1)
	if rm.core:
		(rm.core.material_override as StandardMaterial3D).emission_energy_multiplier = 2.2 + sin(t * 6.0) * 1.2
