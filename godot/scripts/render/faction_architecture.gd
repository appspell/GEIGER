class_name FactionArchitecture
extends RefCounted
const P = preload("res://scripts/render/robot_parts.gd")
const M = preload("res://scripts/render/building_mats.gd")

## Shared sockets, four different architectural envelopes. Called before merging.
static func hall(n: Node3D, faction: String, factory: bool) -> void:
	var f := Factions.get_data(faction)
	var paint := SurfaceLibrary.material(faction, Color.WHITE, 0.95, 0.3, 0.9, 0.65)
	var trim := P.metal(f.trim, 0.6)
	var concrete := M.concrete()
	var origin := Vector3.ZERO if factory else Vector3(-0.2, 0, -0.35)
	var width := 1.4 if factory else 1.8
	var depth := 1.1 if factory else 1.2
	var height := 0.7 if factory else 0.85
	var floor_y := 0.12 if factory else 0.28
	match faction:
		"stiltborn":
			floor_y += 0.25
			for x in [-1, 1]:
				for z in [-1, 1]:
					P.strut(n, origin + Vector3(x * width * 0.48, 0.08, z * depth * 0.48), origin + Vector3(x * width * 0.42, floor_y, z * depth * 0.42), 0.045, trim)
			P.box(n, Vector3(width + 0.2, 0.08, depth + 0.3), M.wood(), origin + Vector3(0, floor_y, 0))
			P.box(n, Vector3(width, height * 0.85, depth), M.wood(), origin + Vector3(0, floor_y + height * 0.425, 0))
			var roof_y := floor_y + height * 0.85
			P.box(n, Vector3(width + 0.3, 0.07, depth + 0.25), M.corrugated(Color("#a4b197")), origin + Vector3(0, roof_y + 0.07, 0), Vector3(0, 0, 0.12))
			for x in [-1, 1]:
				P.strut(n, origin + Vector3(x * width * 0.4, floor_y, depth * 0.54), origin + Vector3(-x * width * 0.4, roof_y, depth * 0.54), 0.018, paint)
			# Projecting service balcony and side ladder above wet ground.
			P.box(n, Vector3(0.35, 0.06, depth), M.wood(), origin + Vector3(width * 0.5 + 0.15, floor_y, 0))
			for z in [-0.4, 0.0, 0.4]:
				P.strut(n, origin + Vector3(width * 0.5 + 0.3, floor_y, z), origin + Vector3(width * 0.5 + 0.3, floor_y + 0.28, z), 0.012, trim)
			P.strut(n, origin + Vector3(width * 0.5 + 0.3, floor_y + 0.28, -0.4), origin + Vector3(width * 0.5 + 0.3, floor_y + 0.28, 0.4), 0.013, trim)
		"hoarfrost":
			P.armor(n, Vector3(width + 0.12, height, depth + 0.08), concrete, origin + Vector3(0, floor_y + height / 2, 0), Vector3.ZERO, 0.12)
			for x in [-width * 0.4, 0.0, width * 0.4]:
				P.armor(n, Vector3(0.09, height + 0.06, depth + 0.17), paint, origin + Vector3(x, floor_y + height / 2, 0))
			Buildings.prism(n, width + 0.24, depth + 0.24, 0.52, M.corrugated(Color("#b8c7cf")), origin + Vector3(0, floor_y + height, 0))
			# Insulated entrance vestibule and protected ventilation cowls.
			P.armor(n, Vector3(0.52, 0.53, 0.32), paint, origin + Vector3(-0.2, floor_y + 0.25, depth / 2 + 0.12), Vector3.ZERO, 0.06)
			for z in [-0.25, 0.25]:
				P.cyl(n, 0.075, 0.075, 0.28, trim, origin + Vector3(width * 0.36, floor_y + height + 0.15, z), Vector3.ZERO, 8)
				P.cyl(n, 0.13, 0.13, 0.05, paint, origin + Vector3(width * 0.36, floor_y + height + 0.3, z), Vector3.ZERO, 8)
		"kettle":
			P.box(n, Vector3(width, height * 0.72, depth), M.brick(Color("#d9b09a")), origin + Vector3(0, floor_y + height * 0.36, 0))
			# Round boiler roof creates a different silhouette from the other works.
			P.cyl(n, depth * 0.47, depth * 0.47, width + 0.06, paint, origin + Vector3(0, floor_y + height * 0.72, 0), Vector3(0, 0, PI / 2), 16)
			for x in [-width * 0.4, 0.0, width * 0.4]:
				P.torus(n, depth * 0.48, 0.022, trim, origin + Vector3(x, floor_y + height * 0.72, 0), Vector3(0, 0, PI / 2))
			for x in [-0.3, 0.3]:
				P.cyl(n, 0.055, 0.07, 0.45, trim, origin + Vector3(x, floor_y + height + 0.4, -0.2), Vector3.ZERO, 8)
			P.hose(n, [origin + Vector3(-width / 2, 0.25, 0.2), origin + Vector3(-width / 2 - 0.15, 0.7, 0.2), origin + Vector3(-width / 2 - 0.15, 1.0, -0.2)], 0.04, paint)
		_: # Ironmark: brick engine works and sawtooth clerestory.
			P.box(n, Vector3(width, height, depth), M.brick(), origin + Vector3(0, floor_y + height / 2, 0))
			P.box(n, Vector3(width + 0.08, 0.06, depth + 0.08), concrete, origin + Vector3(0, floor_y + height, 0))
			if factory:
				for i in 3:
					Buildings.prism(n, width / 3 + 0.02, depth + 0.08, 0.3, M.corrugated(), origin + Vector3(-width / 3 + i * width / 3, floor_y + height + 0.04, 0), 0.85)
			else:
				Buildings.prism(n, width + 0.15, depth + 0.12, 0.42, M.corrugated(), origin + Vector3(0, floor_y + height + 0.04, 0))
			# Loading gantry carries the faction silhouette out beyond the walls.
			for x in [-0.55, 0.55]:
				P.box(n, Vector3(0.055, 1.25, 0.055), paint, origin + Vector3(x, 0.7, depth * 0.5 + 0.37))
			P.box(n, Vector3(1.25, 0.075, 0.09), paint, origin + Vector3(0, 1.34, depth * 0.5 + 0.37))
			P.strut(n, origin + Vector3(0.2, 1.3, depth * 0.5 + 0.37), origin + Vector3(0.2, 0.95, depth * 0.5 + 0.37), 0.008, trim)
	# Physical frames make windows read at close range without drawn grid textures.
	var glass_y := floor_y + height * 0.62
	for x in [-width * 0.32, width * 0.3]:
		P.box(n, Vector3(0.28, 0.23, 0.025), M.windows(false), origin + Vector3(x, glass_y, depth * 0.5 + 0.016))
		for dx in [-0.145, 0.0, 0.145]:
			P.box(n, Vector3(0.018, 0.25, 0.035), trim, origin + Vector3(x + dx, glass_y, depth * 0.5 + 0.03))
		for dy in [-0.12, 0.12]:
			P.box(n, Vector3(0.3, 0.018, 0.035), trim, origin + Vector3(x, glass_y + dy, depth * 0.5 + 0.03))
