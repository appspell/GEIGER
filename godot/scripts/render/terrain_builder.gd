class_name TerrainBuilder
extends RefCounted
## Builds the terrain mesh, the pond surface and the territory texture.

const RES := 3 # vertices per tile edge


static func field_mask(m: GameMap) -> Callable:
	var noise := GRng.VNoise.new(GRng.new(m.seed + 4242))
	return func(x: float, z: float) -> bool:
		var cx := floorf(x / 7.0)
		var cz := floorf(z / 6.0)
		var fx := x / 7.0 - cx
		var fz := z / 6.0 - cz
		return noise.fbm(cx * 0.9 + 3.1, cz * 0.9 + 7.7, 1) > 0.52 and fx > 0.08 and fx < 0.92 and fz > 0.1 and fz < 0.9


static func build_terrain(m: GameMap, hf: Heightfield, mat: ShaderMaterial) -> MeshInstance3D:
	var in_field := field_mask(m)
	var gs := hf.grid_size()
	var nx := gs.x
	var nz := gs.y
	var res := float(hf.res)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	verts.resize(nx * nz)
	cols.resize(nx * nz)
	uvs.resize(nx * nz)
	for j in nz:
		for i in nx:
			var x := i / res - Heightfield.MARGIN
			var z := j / res - Heightfield.MARGIN
			var inside := x >= 0 and z >= 0 and x < m.w and z < m.h
			var t := m.tile_at(int(floor(x)), int(floor(z))) if inside else Cfg.Tile.WALL
			var k := j * nx + i
			verts[k] = Vector3(x, hf.grid_value(i, j), z)
			cols[k] = Color(t / 3.0, 1.0 if (t == Cfg.Tile.FLAT and in_field.call(x, z)) else 0.0, 0.0)
			uvs[k] = Vector2(x, z)
	var idx := PackedInt32Array()
	idx.resize((nx - 1) * (nz - 1) * 6)
	var c := 0
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			idx[c] = a; idx[c + 1] = a + 1; idx[c + 2] = a + nx
			idx[c + 3] = a + 1; idx[c + 4] = a + nx + 1; idx[c + 5] = a + nx
			c += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	arr[Mesh.ARRAY_NORMAL] = _normals(verts, nx, nz)
	arr[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	return mi


static func _normals(v: PackedVector3Array, nx: int, nz: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(v.size())
	for j in nz:
		for i in nx:
			var l := v[j * nx + maxi(i - 1, 0)]
			var r := v[j * nx + mini(i + 1, nx - 1)]
			var d := v[maxi(j - 1, 0) * nx + i]
			var u := v[mini(j + 1, nz - 1) * nx + i]
			out[j * nx + i] = (u - d).cross(r - l).normalized()
	return out


static func build_water(m: GameMap, mat: ShaderMaterial) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = Vector2(m.w + Heightfield.MARGIN * 2, m.h + Heightfield.MARGIN * 2)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.position = Vector3(m.w / 2.0, -0.3, m.h / 2.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## R = player influence, G = enemy influence around owned structures.
static func territory_image(m: GameMap) -> Image:
	var img := Image.create(m.w, m.h, false, Image.FORMAT_RGBA8)
	for y in m.h:
		for x in m.w:
			var a := 0.0
			var b := 0.0
			for s in m.structures:
				if s.owner == -1:
					continue
				var R := 6.5 if s.kind == "base" else 3.8
				var v := maxf(0.0, 1.0 - Vector2(s.tx - x, s.ty - y).length() / R)
				if s.owner == 0:
					a = maxf(a, v)
				else:
					b = maxf(b, v)
			img.set_pixel(x, y, Color(minf(1.0, a * 2.0), minf(1.0, b * 2.0), 0.0, 1.0))
	return img
