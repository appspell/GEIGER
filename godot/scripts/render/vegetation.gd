class_name Vegetation
extends Node3D
## Season-aware vegetation: one grass MultiMesh (the shader colours and sizes
## it per biome), firs, birches, oaks and maples chosen by the local season,
## a treeline outside the map, and snowfall over the winter corner.

const LEAF := {
	1: [Color("#8fb04a"), Color("#a3bf5a")], # spring birch
	2: [Color("#3e5a22"), Color("#4d6a2a")], # summer oak
	3: [Color("#c4651c"), Color("#9e2f14"), Color("#d89a2a")], # autumn maple
}

var _mats: Array[ShaderMaterial] = []


func build(m: GameMap, hf: Heightfield, seasons: Seasons, mobile: bool) -> void:
	var rng := GRng.new(m.seed + 777)
	var in_field := TerrainBuilder.field_mask(m)
	# phones keep the same total tuft budget however large the map is
	var area_k := clampf(3600.0 / float(m.w * m.h), 0.45, 1.0)
	_build_grass(m, hf, rng, in_field, 1.4 * area_k if mobile else 3.0)
	_build_trees(m, hf, rng, seasons, mobile)
	_build_snow(m, seasons, mobile)


func set_time(t: float) -> void:
	for mat in _mats:
		mat.set_shader_parameter("time_s", t)


func _tuft_mesh(blades: int, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for b in blades:
		var a := float(b) / blades * PI + r.randf() * 0.4
		var o := Vector3(r.randf() - 0.5, 0, r.randf() - 0.5) * 0.34
		var wv := Vector3(cos(a), 0, sin(a)) * 0.035
		var bh := h * (0.7 + r.randf() * 0.4)
		var lean := Vector3(r.randf() - 0.5, 0, r.randf() - 0.5) * 0.1
		st.set_normal(Vector3.UP)
		st.add_vertex(o - wv)
		st.add_vertex(o + wv)
		st.add_vertex(o + lean + Vector3(0, bh, 0))
	return st.commit()


func _build_grass(m: GameMap, hf: Heightfield, rng: GRng, in_field: Callable, density: float) -> void:
	var xforms: Array[Transform3D] = []
	var custom: Array[Color] = []
	for y in range(1, m.h - 1):
		for x in range(1, m.w - 1):
			var t := m.tile_at(x, y)
			if t == Cfg.Tile.WALL or t == Cfg.Tile.CHASM:
				continue
			var n := int(density * (0.5 if t == Cfg.Tile.ROUGH else 1.0) + rng.next())
			for i in n:
				var px := x + rng.next()
				var pz := y + rng.next()
				var near := false
				for s in m.structures:
					if s.center().distance_to(Vector2(px, pz)) < 1.4:
						near = true
						break
				if near:
					continue
				var sc := 0.7 + rng.next() * 0.6
				var basis := Basis(Vector3.UP, rng.next() * TAU).scaled(Vector3(sc, sc, sc))
				xforms.append(Transform3D(basis, Vector3(px, hf.at(px, pz), pz)))
				custom.append(Color(1.0 if (t == Cfg.Tile.FLAT and in_field.call(px, pz)) else 0.0, rng.next(), 0, 0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _tuft_mesh(10, 0.24)
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_custom_data(i, custom[i])
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/grass.gdshader")
	_share_seasons(mat)
	_mats.append(mat)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


var _season_params := {}

func set_season_params(corner: Vector4, size: Vector2) -> void:
	_season_params = {"corner_season": corner, "map_size": size}


func _share_seasons(mat: ShaderMaterial) -> void:
	for k in _season_params:
		mat.set_shader_parameter(k, _season_params[k])


func _build_trees(m: GameMap, hf: Heightfield, rng: GRng, seasons: Seasons, mobile: bool) -> void:
	var firs: Array[Transform3D] = []
	var leafy: Array[Transform3D] = []
	var leafy_col: Array[Color] = []
	var trunks: Array[Transform3D] = []
	var trunk_col: Array[Color] = []
	var add := func(p: Vector3) -> void:
		var season := seasons.dominant(Vector2(p.x, p.z))
		var s := 0.7 + rng.next() * 0.7
		var b := Basis(Vector3.UP, rng.next() * TAU).scaled(Vector3(s, s * (0.9 + rng.next() * 0.4), s))
		var tf := Transform3D(b, p)
		trunks.append(tf)
		if season == 0 or (season == 1 and rng.chance(0.35)):
			firs.append(tf)
			trunk_col.append(Color("#4a3a2a"))
		else:
			leafy.append(tf)
			leafy_col.append(rng.pick(LEAF[season]))
			trunk_col.append(Color("#d9d5c9") if season == 1 else Color("#4f3b28"))
	# forests climb the lower mountain slopes, inside the map and on the ring of peaks around it
	var tries := 2500 if mobile else 6000
	var M := Heightfield.MARGIN
	for i in tries:
		var px := rng.range_f(-M + 1, m.w + M - 1)
		var pz := rng.range_f(-M + 1, m.h + M - 1)
		var inside := px >= 0 and pz >= 0 and px < m.w and pz < m.h
		if inside and m.tile_at(int(px), int(pz)) != Cfg.Tile.WALL:
			continue
		var y := hf.at(px, pz)
		var slope := absf(hf.at(px + 0.3, pz) - y) + absf(hf.at(px, pz + 0.3) - y)
		if y < 0.4 or y > 3.4 or slope > 0.55:
			continue
		if rng.chance(0.55):
			add.call(Vector3(px, y - 0.05, pz))
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.04
	trunk_mesh.bottom_radius = 0.07
	trunk_mesh.height = 1.0
	trunk_mesh.radial_segments = 6
	_add_mm(_offset(trunk_mesh, 0.5), trunks, trunk_col, _foliage(0.0, 0.0, "bark"), true)
	var fir_cols: Array[Color] = []
	fir_cols.resize(firs.size())
	fir_cols.fill(Color("#2c4529"))
	_add_mm(_tiered_fir(), firs, fir_cols, _foliage(1.0, 0.03), true)
	_add_mm(_clumped_crown(), leafy, leafy_col, _foliage(0.0, 0.05), true)


func _foliage(snow: float, sway: float, surface := "leaves") -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/foliage.gdshader")
	mat.set_shader_parameter("snow", snow)
	mat.set_shader_parameter("snow_color", load("res://assets/textures/snow_albedo.png"))
	mat.set_shader_parameter("snow_normal", load("res://assets/textures/snow_normal.png"))
	mat.set_shader_parameter("surface_color", load("res://assets/textures/%s_albedo.png" % surface))
	mat.set_shader_parameter("surface_normal", load("res://assets/textures/%s_normal.png" % surface))
	mat.set_shader_parameter("sway_amount", sway)
	_mats.append(mat)
	return mat


func _offset(mesh: PrimitiveMesh, y: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.create_from(mesh, 0)
	var out := st.commit()
	var arrays := out.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i].y += y
	arrays[Mesh.ARRAY_VERTEX] = v
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am


func _add_mm(mesh: Mesh, xf: Array[Transform3D], cols: Array[Color], mat: Material, shadows: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Snow falling over the winter part of the map.
func _build_snow(m: GameMap, seasons: Seasons, mobile: bool) -> void:
	var corner_pos := [Vector2(0, m.h), Vector2(m.w, 0), Vector2(0, 0), Vector2(m.w, m.h)]
	for i in 4:
		if int(seasons.corner[i]) != 0:
			continue
		var p: Vector2 = corner_pos[i].lerp(Vector2(m.w, m.h) * 0.5, 0.35)
		var snow := GPUParticles3D.new()
		snow.amount = 1200 if mobile else 4000
		snow.lifetime = 7.0
		snow.preprocess = 7.0
		snow.visibility_aabb = AABB(Vector3(-30, -2, -30), Vector3(60, 18, 60))
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(m.w * 0.32, 0.5, m.h * 0.32)
		pm.direction = Vector3(0.3, -1, 0.1)
		pm.spread = 15.0
		pm.initial_velocity_min = 1.2
		pm.initial_velocity_max = 2.0
		pm.gravity = Vector3(0, -0.3, 0)
		pm.turbulence_enabled = not mobile
		pm.turbulence_noise_strength = 0.6
		snow.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2(0.07, 0.07)
		var flake := ShaderMaterial.new()
		flake.shader = load("res://shaders/snowflake.gdshader")
		flake.set_shader_parameter("flake_texture", load("res://assets/textures/fx/snow.png"))
		q.material = flake
		snow.draw_pass_1 = q
		snow.position = Vector3(p.x, 10, p.y)
		add_child(snow)


## Deciduous crown: several noisy lumps merged into one mesh.
func _clumped_crown() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var lumps := [Vector3(0, 1.45, 0), Vector3(0.28, 1.25, 0.1), Vector3(-0.25, 1.3, -0.15), Vector3(0.05, 1.75, -0.1), Vector3(-0.1, 1.2, 0.3)]
	for c in lumps:
		var s := SphereMesh.new()
		s.radius = 0.36 + r.randf() * 0.12
		s.height = s.radius * 1.7
		s.radial_segments = 9
		s.rings = 5
		var arr := s.get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in v.size():
			var p := v[i]
			p *= 0.85 + Seasons.noise(Vector2(p.x * 9 + c.x * 5, p.y * 9 + p.z * 7)) * 0.3 # lumpy leaf mass
			v[i] = p + c
		arr[Mesh.ARRAY_VERTEX] = v
		var tmp := ArrayMesh.new()
		tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		st.append_from(tmp, 0, Transform3D.IDENTITY)
	st.generate_normals()
	return st.commit()


## Fir: three stacked cone tiers.
func _tiered_fir() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = 0.55 - k * 0.14
		c.height = 0.9 - k * 0.15
		c.radial_segments = 9
		var tmp := ArrayMesh.new()
		tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, c.get_mesh_arrays())
		st.append_from(tmp, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.9 + k * 0.45, 0)))
	st.generate_normals()
	return st.commit()
