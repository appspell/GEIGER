extends SceneTree
## Integration checks for every UI-selectable design, topology, materials and budgets.
var failures := 0
var _checked_materials := {}
var _max_tris := 0
var _max_draws := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func inspect(n: Node, counts: Array) -> void:
	if n is MeshInstance3D and n.mesh:
		for surface in n.mesh.get_surface_count():
			var arr: Array = n.mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			counts[0] += (indices.size() if not indices.is_empty() else verts.size()) / 3
			counts[1] += 1
			for v in verts:
				check(v.is_finite(), "non-finite model vertex")
		var mat: Material = n.material_override
		if mat is StandardMaterial3D and not _checked_materials.has(mat):
			_checked_materials[mat] = true
			check(not (mat.albedo_texture is NoiseTexture2D), "procedural albedo")
			check(not (mat.normal_texture is NoiseTexture2D), "procedural normal")
			if mat.normal_enabled:
				check(mat.normal_texture != null, "missing normal map")
				check(mat.albedo_texture != null, "missing colour map")
				check(not mat.uv1_world_triplanar, "moving textures must use object space")
	for c in n.get_children(): inspect(c, counts)

func _init() -> void:
	call_deferred("run")

func run() -> void:
	# Mixed indexed BoxMesh / unindexed authored roofs and armour must survive
	# a material merge in either order (the lost-roof regression).
	for reversed_order in [false, true]:
		var parts := Node3D.new()
		var material := BuildingMats.corrugated()
		if reversed_order: RobotParts.box(parts, Vector3.ONE, material)
		Buildings.prism(parts, 2, 2, 1, material, Vector3(0, 2, 0))
		RobotParts.armor(parts, Vector3.ONE, material, Vector3(3, 0, 0))
		if not reversed_order: RobotParts.box(parts, Vector3.ONE, material)
		var before := [0, 0]
		inspect(parts, before)
		var merged := RobotParts.merge(parts)
		var after := [0, 0]
		inspect(merged, after)
		check(before[0] == after[0], "merge lost authored triangles")
		merged.free()
	var models := 0
	var signatures := {}
	for faction in Factions.IDS:
		for chassis in Cfg.CHASSIS:
			for mask in 8:
				var weapons: Array = []
				for i in 3:
					if mask & (1 << i): weapons.append(["cannon", "laser", "rocket"][i])
				for modules in 4:
					var d := GDesign.make(chassis, weapons, bool(modules & 1), bool(modules & 2))
					if not Cfg.is_valid(d): continue
					var model := RobotFactory.build(d, 0, faction)
					var counts := [0, 0]
					inspect(model.root, counts)
					_max_tris = maxi(_max_tris, counts[0])
					_max_draws = maxi(_max_draws, counts[1])
					check(counts[0] < 16000, "%s %s triangle budget: %s" % [faction, chassis, counts[0]])
					check(counts[1] <= 64, "%s %s draw budget: %s" % [faction, chassis, counts[1]])
					check((model.core != null) == d.core, "fusion module visibility")
					check((not model.legs.is_empty()) == (chassis == "walker"), "chassis legs mismatch")
					check((not model.flames.is_empty()) == (chassis == "hover"), "hover nozzles mismatch")
					RobotFactory.animate(model, 1.0, 1.0, 1.5)
					if mask == 7 and modules == 3:
						var key := "%s:%s:%s" % [chassis, counts[0], model.legs.size()]
						check(not signatures.has(key), "identical faction silhouette topology: " + key)
						signatures[key] = faction
						print("ART_BUDGET ", faction, " ", chassis, " triangles=", counts[0], " surfaces=", counts[1])
					model.root.free()
					models += 1
	for faction in Factions.IDS:
		for kind in ["hq", "factory"]:
			var n := Node3D.new()
			var light := RobotParts.glow(Color.WHITE)
			if kind == "hq":
				var flag := ShaderMaterial.new()
				flag.shader = load("res://shaders/flag.gdshader")
				Buildings.hq(n, light, flag, faction)
			else:
				Buildings.factory(n, light, "chassis", faction)
			var counts := [0, 0]
			inspect(n, counts)
			check(counts[0] < 40000, "building triangle budget")
			print("ART_BUILDING ", faction, " ", kind, " triangles=", counts[0], " surfaces=", counts[1])
			n.free()
	for peak in [0.5, 0.85]:
		var n := Node3D.new()
		Buildings.prism(n, 2, 2, 1, BuildingMats.corrugated(), Vector3.ZERO, peak)
		var mesh: Mesh = n.get_child(0).mesh
		var arr := mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for i in range(6, verts.size()):
			check(norms[i].y > 0.0, "roof slope normal points inward")
		n.free()
	check(RobotParts.rubber().metallic == 0.0, "rubber must be dielectric")
	print("ART_RESULT models=", models, " max_triangles=", _max_tris, " max_surfaces=", _max_draws, " failures=", failures)
	quit(1 if failures else 0)
