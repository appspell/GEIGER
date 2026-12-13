class_name RobotFactory
extends RefCounted
## Assembles a robot model from a design and a faction. Original retro-diesel
## designs: ribbed torso, pauldrons, hose arms carrying the weapons, a faction
## head, and faction-specific walking gear (biped, stilts, bird legs, crab).
## Static parts are merged per material; moving parts stay separate.

const P = preload("res://scripts/render/robot_parts.gd")
const Hulls = preload("res://scripts/render/faction_hulls.gd")


static func build(d: GDesign, side: int, faction_id: String) -> Dictionary:
	var f: Dictionary = Factions.get_data(faction_id)
	var team := Color("#35d6ff") if side == 0 else Color("#ff5a3c")
	var mats := {
		"paint": SurfaceLibrary.material(faction_id, Color.WHITE, 0.95, 0.45 if faction_id == "kettle" else 0.25, 1.8, 0.75),
		"trim": SurfaceLibrary.material(faction_id, Color("#9b9d96"), 0.95, 0.4, 1.5, 0.6),
		"steel": P.metal(Color("#b9b2a6"), 0.3),
		"dark": P.metal(Color("#2a2520"), 0.65),
		"rubber": P.rubber(),
		"brass": P.metal(Color("#a8823e"), 0.35),
		"team": P.glow(team, 2.6),
		"lamp": P.glow(Color("#fff1c8"), 1.2),
		"eye": P.glow(Color("#bfffa0") if side == 0 else Color("#ff4020"), 1.5),
	}
	var root := Node3D.new()
	root.name = "%s_%s" % [faction_id, d.chassis]
	root.scale = Vector3.ONE * 1.5
	var body := Node3D.new()
	body.name = "Chassis"
	root.add_child(body)
	var legs: Array = []
	var flames: Array = []
	var deck := 0.0
	var chassis_static := Node3D.new()

	match d.chassis:
		"walker":
			deck = _walker(f.legs, chassis_static, body, legs, mats)
		"tracks":
			deck = _tracks(chassis_static, mats, faction_id)
		_:
			deck = _hover(chassis_static, body, flames, mats, faction_id)
	body.add_child(P.merge(chassis_static))

	var turret := Node3D.new()
	turret.name = "HullAndWeapons"
	turret.position.y = deck
	body.add_child(turret)
	var upper := Node3D.new()
	var mounts := Hulls.build(upper, faction_id, mats)
	_arm(upper, 1, d.weapons[0] if d.weapons.size() > 0 else "", mats, mounts.shoulder, faction_id)
	_arm(upper, -1, d.weapons[1] if d.weapons.size() > 1 else "", mats, mounts.shoulder, faction_id)
	if d.weapons.size() > 2:
		var top := Node3D.new()
		top.position = mounts.top + Vector3(0, 0.06, 0)
		P.cyl(upper, 0.075, 0.09, 0.08, mats.dark, mounts.top + Vector3(0, 0.02, 0), Vector3.ZERO, 10)
		top.scale = Vector3.ONE * 0.75
		upper.add_child(top)
		_weapon(top, d.weapons[2], mats, faction_id)
	if d.circuit:
		P.sphere(upper, 0.06, mats.steel, mounts.top + Vector3(0, 0.08, -0.12), true).rotation.z = 1.2
	turret.add_child(P.merge(upper))
	var core_glow: MeshInstance3D = null
	if d.core:
		var can := Node3D.new()
		can.position = Vector3(-0.36, 0.22, 0)
		P.cyl(can, 0.07, 0.07, 0.2, mats.trim)
		P.cyl(can, 0.075, 0.075, 0.025, mats.steel, Vector3(0, 0.1, 0))
		P.cyl(can, 0.075, 0.075, 0.025, mats.steel, Vector3(0, -0.1, 0))
		turret.add_child(can)
		core_glow = P.cyl(can, 0.073, 0.073, 0.1, P.glow(Color("#7dff3a"), 3.0).duplicate())
	return {"root": root, "body": body, "turret": turret, "legs": legs, "flames": flames, "core": core_glow, "deck": deck, "stride": _stride(d.chassis, f.legs) * root.scale.x}


## Ground covered by one full gait cycle, in model units, from the leg geometry
## and swing used in animate(): feet stay planted instead of sliding.
static func _stride(chassis: String, legs: String) -> float:
	if chassis != "walker":
		return 1.0
	match legs:
		"biped", "digi":
			return 4.0 * 0.46 * sin(BIPED_SWING) # two steps, hip height 0.46
		"stilt":
			return 2.0 * 2.0 * 0.57 * sin(SPLAY_SWING) # foot radius 0.57
		_:
			return 2.0 * 2.0 * 0.56 * sin(SPLAY_SWING)


static func _arm(n: Node3D, side: int, weapon: String, m: Dictionary, mount: Vector3, faction: String) -> void:
	var a := Node3D.new()
	a.position = Vector3(mount.x, mount.y, side * mount.z)
	n.add_child(a)
	P.cyl(a, 0.06, 0.06, 0.09, m.steel, Vector3.ZERO, Vector3(PI / 2, 0, 0), 10)
	P.armor(a, Vector3(0.09, 0.13, 0.09), m.paint, Vector3(0.015, -0.07, 0), Vector3(0, 0, 0.22))
	P.piston(a, Vector3(-0.05, 0.02, side * 0.04), Vector3(0.01, -0.16, side * 0.04), 0.017, m.dark, m.steel)
	P.hose(a, [Vector3(-0.04, 0.04, 0), Vector3(-0.11, -0.04, 0), Vector3(-0.1, -0.14, 0), Vector3(0.04, -0.17, 0)], 0.013, m.rubber)
	var fore := Node3D.new()
	fore.position = Vector3(0.04, -0.15, 0)
	a.add_child(fore)
	if weapon != "":
		_weapon(fore, weapon, m, faction)
	else:
		P.armor(fore, Vector3(0.1, 0.06, 0.06), m.trim)
		for z in [-0.02, 0.02]:
			P.armor(fore, Vector3(0.07, 0.015, 0.015), m.steel, Vector3(0.07, 0, z))


static func _weapon(n: Node3D, kind: String, m: Dictionary, faction: String) -> void:
	# Same gameplay module, different external housing and cooling per faction.
	match faction:
		"ironmark":
			P.armor(n, Vector3(0.22, 0.13, 0.19), m.paint, Vector3(-0.02, 0.015, 0))
			P.armor(n, Vector3(0.12, 0.1, 0.055), m.dark, Vector3(-0.04, -0.02, 0.12))
		"stiltborn":
			P.strut(n, Vector3(-0.12, 0.09, -0.07), Vector3(0.22, 0.06, -0.07), 0.012, m.steel)
			P.strut(n, Vector3(-0.12, 0.09, 0.07), Vector3(0.22, 0.06, 0.07), 0.012, m.steel)
		"kettle":
			P.cyl(n, 0.085, 0.085, 0.18, m.brass, Vector3(-0.06, 0, 0), Vector3(0, 0, -PI / 2), 10)
			P.hose(n, [Vector3(-0.1, 0.07, 0.07), Vector3(0.06, 0.12, 0.09), Vector3(0.2, 0.02, 0.06)], 0.012, m.brass)
		_:
			P.armor(n, Vector3(0.3, 0.065, 0.2), m.paint, Vector3(0.06, 0.075, 0), Vector3.ZERO, 0.02)
	var along := Vector3(0, 0, -PI / 2) # cylinders along +x
	match kind:
		"cannon":
			P.armor(n, Vector3(0.16, 0.1, 0.13), m.trim)
			for z in [-0.032, 0.032]:
				P.cyl(n, 0.018, 0.018, 0.26, m.steel, Vector3(0.2, 0, z), along)
				P.cyl(n, 0.026, 0.026, 0.05, m.dark, Vector3(0.33, 0, z), along)
		"rocket":
			P.armor(n, Vector3(0.24, 0.15, 0.17), m.trim)
			for i in 4:
				var y := -0.035 if i < 2 else 0.035
				var z := -0.04 if i % 2 else 0.04
				P.cyl(n, 0.026, 0.026, 0.02, m.rubber, Vector3(0.121, y, z), along)
				P.sphere(n, 0.017, P.glow(Color("#ff7a2a"), 1.4), Vector3(0.12, y, z))
		_:
			P.armor(n, Vector3(0.14, 0.09, 0.1), m.dark)
			P.cyl(n, 0.022, 0.022, 0.34, m.steel, Vector3(0.2, 0, 0), along)
			for i in 6:
				P.cyl(n, 0.04, 0.04, 0.008, m.dark, Vector3(0.08 + i * 0.03, 0, 0), along)
			P.sphere(n, 0.03, P.glow(Color("#ff4fd8"), 3.5), Vector3(0.38, 0, 0))


## ---- walking gear per faction; returns the deck height ----

static func _walker(kind: String, st: Node3D, body: Node3D, legs: Array, m: Dictionary) -> float:
	match kind:
		"biped":
			var hip := 0.46
			P.armor(st, Vector3(0.2, 0.11, 0.3), m.trim, Vector3(0, hip + 0.02, 0))
			for s in [-1, 1]:
				legs.append(_biped_leg(body, Vector3(0, hip, s * 0.14), hip, m, false))
			return 0.5
		"digi":
			var hip := 0.46
			P.armor(st, Vector3(0.18, 0.1, 0.26), m.trim, Vector3(0, hip + 0.02, 0))
			for s in [-1, 1]:
				legs.append(_biped_leg(body, Vector3(0, hip, s * 0.13), hip, m, true))
			return 0.5
		"stilt":
			var hip := 0.69
			P.cyl(st, 0.2, 0.15, 0.12, m.trim, Vector3(0, hip - 0.04, 0))
			for i in 4:
				var yaw := PI / 4 + i * PI / 2
				legs.append(_splay_leg(body, yaw, 0.17, hip, Vector3(0.24, -0.12, 0), Vector3(0.4, -hip + 0.07, 0), m, false))
			return hip
		_: # "hexa" crab: six short jointed legs around a wide, low hull
			var hip := 0.3
			P.cyl(st, 0.26, 0.22, 0.12, m.trim, Vector3(0, 0.3, 0), Vector3.ZERO, 6)
			P.torus(st, 0.255, 0.018, m.steel, Vector3(0, 0.33, 0))
			for i in 6:
				var yaw := PI / 6 + i * PI / 3
				legs.append(_splay_leg(body, yaw, 0.22, hip, Vector3(0.18, 0.03, 0), Vector3(0.34, -hip + 0.06, 0), m, true))
			return 0.36


static func _biped_leg(body: Node3D, at: Vector3, hip: float, m: Dictionary, bird: bool) -> Dictionary:
	var g := Node3D.new()
	g.position = at
	body.add_child(g)
	var thigh := Node3D.new()
	P.armor(thigh, Vector3(0.12, 0.1, 0.12), m.dark)
	var knee_pos := Vector3(0.12, -hip * 0.42, 0) if bird else Vector3(0.02, -hip * 0.5, 0)
	P.strut(thigh, Vector3.ZERO, knee_pos, 0.045 if not bird else 0.035, m.paint)
	P.piston(thigh, Vector3(-0.05, -0.03, 0.07), knee_pos + Vector3(-0.04, 0.03, 0.07), 0.021, m.dark, m.steel) # piston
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
			P.armor(shin, Vector3(0.11, 0.025, 0.03), m.steel, Vector3(ankle.x + 0.06 + cos(a) * 0.05, foot_y, sin(a) * 0.05), Vector3(0, -a, 0))
	else:
		P.armor(shin, Vector3(0.06, absf(ankle.y) * 0.7, 0.115), P.paint(Color("#d9a91f"), 0.4), Vector3(0.045, ankle.y * 0.5, 0)) # shin guard
		P.armor(shin, Vector3(0.16, 0.05, 0.16), m.dark, Vector3(0.0, foot_y, 0))
		for z in [-0.045, 0.045]:
			P.armor(shin, Vector3(0.09, 0.035, 0.05), m.steel, Vector3(0.1, foot_y - 0.005, z))
	knee.add_child(P.merge(shin))
	return {"node": g, "knee": knee, "kind": "biped", "yaw": 0.0}


static func _splay_leg(body: Node3D, yaw: float, r: float, hip: float, knee: Vector3, foot: Vector3, m: Dictionary, snowshoe: bool) -> Dictionary:
	var holder := Node3D.new()
	holder.position = Vector3(cos(yaw) * r, hip, -sin(yaw) * r)
	holder.rotation.y = yaw
	body.add_child(holder)
	var leg := Node3D.new()
	P.sphere(leg, 0.05, m.dark)
	P.strut(leg, Vector3.ZERO, knee, 0.03, m.trim)
	P.piston(leg, Vector3(0.02, -0.05, 0.04), knee + Vector3(0.02, -0.06, 0.04), 0.019, m.dark, m.steel)
	P.sphere(leg, 0.042, m.steel, knee)
	P.strut(leg, knee, foot, 0.024, m.paint)
	P.armor(leg, Vector3(0.2 if snowshoe else 0.13, 0.055, 0.16 if snowshoe else 0.09), m.trim, foot + Vector3(0.03, -0.025, 0))
	P.cyl(leg, 0.055, 0.055, 0.085, m.steel, knee, Vector3(PI / 2, 0, 0), 10)
	P.piston(leg, knee + Vector3(0.04, -0.03, 0.045), foot + Vector3(0.02, 0.03, 0.045), 0.017, m.dark, m.steel)
	if snowshoe:
		P.armor(leg, Vector3(0.14, 0.13, 0.13), m.paint, knee + Vector3(0.04, 0, 0))
	else:
		P.hose(leg, [Vector3(0, 0, -0.04), knee + Vector3(-0.07, -0.08, -0.04), foot + Vector3(-0.02, 0.07, -0.04)], 0.009, m.rubber)
	holder.add_child(P.merge(leg))
	return {"node": holder, "knee": null, "kind": "splay", "yaw": yaw}


static func _tracks(st: Node3D, m: Dictionary, faction: String) -> float:
	var wide := faction == "hoarfrost"
	var raised := faction == "stiltborn"
	var length := 0.8 if wide else (0.74 if raised else 0.66)
	var spacing := 0.29 if wide else 0.23
	var width := 0.2 if wide else 0.14
	for side in [-1, 1]:
		P.capsule(st, 0.105, length, m.rubber, Vector3(0, 0.12, side * spacing), Vector3(0, 0, PI / 2))
		for i in 5:
			var x := -length * 0.35 + i * length * 0.175
			P.cyl(st, 0.067, 0.067, 0.035, m.trim, Vector3(x, 0.12, side * (spacing + 0.09)), Vector3(PI / 2, 0, 0), 10)
			P.cyl(st, 0.026, 0.026, 0.04, m.steel, Vector3(x, 0.12, side * (spacing + 0.11)), Vector3(PI / 2, 0, 0), 8)
		for i in 9:
			P.armor(st, Vector3(0.04, 0.025, width), m.dark, Vector3(-length * 0.4 + i * length * 0.1, 0.22, side * spacing), Vector3.ZERO, 0.004)
		if wide:
			P.armor(st, Vector3(length, 0.12, width + 0.04), m.paint, Vector3(0, 0.25, side * spacing), Vector3.ZERO, 0.025)
		elif raised:
			P.piston(st, Vector3(-0.21, 0.21, side * spacing), Vector3(0.05, 0.4, side * 0.14), 0.022, m.dark, m.steel)
			P.strut(st, Vector3(0.23, 0.2, side * spacing), Vector3(-0.12, 0.4, side * 0.14), 0.025, m.trim)
		elif faction == "kettle":
			P.cyl(st, 0.07, 0.07, 0.4, m.brass, Vector3(-0.03, 0.3, side * spacing), Vector3(0, 0, PI / 2), 10)
		else:
			P.armor(st, Vector3(length, 0.045, width + 0.04), m.paint, Vector3(0, 0.27, side * spacing))
	var deck := 0.42 if raised else 0.32
	P.armor(st, Vector3(0.46, 0.1, 0.32), m.trim, Vector3(0, deck - 0.04, 0))
	return deck


static func _hover(st: Node3D, body: Node3D, flames: Array, m: Dictionary, faction: String) -> float:
	var count := 6 if faction == "hoarfrost" else (3 if faction == "kettle" else 4)
	var spread := 0.32 if faction == "stiltborn" else 0.26
	P.cyl(st, spread, spread * 0.82, 0.1, m.trim, Vector3(0, 0.3, 0), Vector3.ZERO, 6 if count != 4 else 8)
	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.albedo_color = Color(0.4, 0.7, 0.85, 0.45) if faction == "hoarfrost" else Color(1.0, 0.6, 0.25, 0.45)
	flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	for i in count:
		var a := i * TAU / count + PI / 4
		var p := Vector3(cos(a) * spread, 0.22, sin(a) * spread)
		P.strut(st, Vector3(0, 0.3, 0), p, 0.025, m.steel)
		P.cyl(st, 0.07, 0.09, 0.16, m.paint, p, Vector3.ZERO, 10)
		P.cyl(st, 0.08, 0.08, 0.03, m.brass if faction == "kettle" else m.dark, p - Vector3(0, 0.09, 0), Vector3.ZERO, 10)
		if faction == "ironmark":
			P.armor(st, Vector3(0.18, 0.055, 0.18), m.trim, p + Vector3(0, 0.11, 0))
		flames.append(P.cyl(body, 0.06, 0.0, 0.16, flame_mat, p - Vector3(0, 0.17, 0), Vector3.ZERO, 8))
	return 0.35


const BIPED_SWING := 0.38
const SPLAY_SWING := 0.2


## Walk/idle animation shared by the battlefield and the assembly preview.
## `phase` is the gait cycle in radians (one TAU per `stride` of ground);
## `speed` only blends the swing in and out when starting and stopping.
static func animate(rm: Dictionary, t: float, speed: float, phase: float) -> void:
	var k := clampf(speed / 0.25, 0.0, 1.0)
	var body: Node3D = rm.body
	for i in rm.legs.size():
		var L: Dictionary = rm.legs[i]
		var n: Node3D = L.node
		if L.kind == "biped":
			var ph: float = phase + i * PI
			n.rotation.z = sin(ph) * BIPED_SWING * k
			(L.knee as Node3D).rotation.z = -maxf(0.0, cos(ph)) * 0.6 * k
		else:
			var ph: float = phase + (i % 2) * PI
			n.rotation = Vector3(0, L.yaw + sin(ph) * SPLAY_SWING * k, maxf(0.0, cos(ph)) * 0.22 * k)
	if rm.legs.size() > 0:
		body.position.y = absf(sin(phase)) * 0.025 * k
	for fl in rm.flames:
		body.position.y = 0.08 + sin(t * 3.0 + phase) * 0.03
		fl.scale = Vector3(1, 0.7 + randf() * 0.6, 1)
	if rm.core:
		(rm.core.material_override as StandardMaterial3D).emission_energy_multiplier = 2.2 + sin(t * 6.0) * 1.2
