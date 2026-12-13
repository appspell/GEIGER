class_name RobotParts
extends RefCounted
## Building blocks for robots: weathered PBR materials and primitive parts.
## Every robot is assembled from these, then merged per material for speed.

static var _mat_cache := {}


static func paint(color: Color, rust := 0.45) -> StandardMaterial3D:
	return SurfaceLibrary.material("paint", color, 0.9, 0.25, 2.0, 0.25 + rust * 0.25)


static func metal(color: Color, rough := 0.35) -> StandardMaterial3D:
	return SurfaceLibrary.material("steel", color, minf(1.0, rough + 0.4), 0.85, 2.0, 0.22)


static func glow(color: Color, energy := 3.0) -> StandardMaterial3D:
	var key := "g%s%.1f" % [color.to_html(), energy]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.BLACK
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	_mat_cache[key] = m
	return m


static func rubber() -> StandardMaterial3D:
	return SurfaceLibrary.material("rubber", Color.WHITE, 1.0, 0.0, 2.0, 0.45)


## --- primitive helpers: return a MeshInstance3D placed in the parent's space ---

static func box(parent: Node3D, size: Vector3, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _add(parent, m, mat, pos, rot)


static func cyl(parent: Node3D, r_top: float, r_bot: float, h: float, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, seg := 14) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bot
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return _add(parent, m, mat, pos, rot)


static func sphere(parent: Node3D, r: float, mat: Material, pos := Vector3.ZERO, half := false, scl := Vector3.ONE) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.is_hemisphere = half
	m.radial_segments = 12
	m.rings = 6
	var mi := _add(parent, m, mat, pos, Vector3.ZERO)
	mi.scale = scl
	return mi


static func torus(parent: Node3D, r: float, t: float, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = r - t
	m.outer_radius = r + t
	m.rings = 16
	m.ring_segments = 6
	return _add(parent, m, mat, pos, rot)


static func capsule(parent: Node3D, r: float, h: float, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 14
	m.rings = 6
	return _add(parent, m, mat, pos, rot)


## A strut (cylinder) between two points.
static func strut(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var len := a.distance_to(b)
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r * 1.12
	m.height = len
	m.radial_segments = 8
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	parent.add_child(mi)
	var dir := (b - a).normalized()
	var axis := Vector3.UP.cross(dir)
	var basis := Basis.IDENTITY
	if axis.length() > 1e-4:
		basis = Basis(axis.normalized(), acos(clampf(Vector3.UP.dot(dir), -1.0, 1.0)))
	elif dir.y < 0:
		basis = Basis(Vector3.RIGHT, PI)
	mi.transform = Transform3D(basis, (a + b) * 0.5)
	return mi


static func bolts(parent: Node3D, mat: Material, pts: Array) -> void:
	for p in pts:
		cyl(parent, 0.014, 0.014, 0.009, mat, p, Vector3(0, 0, -PI / 2), 6)


## A clipped-corner armour plate: bevels catch light without subdivision.
static func armor(parent: Node3D, size: Vector3, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, bevel := 0.025) -> MeshInstance3D:
	var half := size * 0.5
	var b := minf(bevel, minf(half.x, minf(half.y, half.z)) * 0.4)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Six inset faces, twelve edge strips and eight corner triangles.
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for sign_v in [-1.0, 1.0]:
			var points: Array[Vector3] = []
			for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := Vector3.ZERO
				p[axis] = half[axis] * sign_v
				p[u] = (half[u] - b) * corner.x
				p[v] = (half[v] - b) * corner.y
				points.append(p)
			_face(st, points)
		for a in [-1.0, 1.0]:
			for c in [-1.0, 1.0]:
				var points: Array[Vector3] = []
				for q in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
					var p := Vector3.ZERO
					p[axis] = q.x * (half[axis] - b)
					p[u] = a * (half[u] - (b if q.y == 1 else 0.0))
					p[v] = c * (half[v] - (b if q.y == 0 else 0.0))
					points.append(p)
				_face(st, points)
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				var p := Vector3(x, y, z) * (half - Vector3.ONE * b)
				_face(st, [p + Vector3(x * b, 0, 0), p + Vector3(0, y * b, 0), p + Vector3(0, 0, z * b)])
	st.generate_tangents()
	return _add(parent, st.commit(), mat, pos, rot)


static func _face(st: SurfaceTool, points: Array) -> void:
	var n: Vector3 = (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	var center := Vector3.ZERO
	for p in points:
		center += p
	# Godot fronts use clockwise winding; store explicit outward normals.
	if n.dot(center) > 0:
		points.reverse()
	else:
		n = -n
	for i in range(1, points.size() - 1):
		for p in [points[0], points[i], points[i + 1]]:
			st.set_normal(n)
			var uv := Vector2(p.x, -p.z)
			if absf(n.x) > 0.5:
				uv = Vector2(p.z, -p.y)
			elif absf(n.z) > 0.5:
				uv = Vector2(p.x, -p.y)
			st.set_uv(uv)
			st.add_vertex(p)


## Hydraulic ram: polished piston enters a separate outer sleeve.
static func piston(parent: Node3D, a: Vector3, b: Vector3, r: float, shell: Material, rod: Material) -> void:
	strut(parent, a, a.lerp(b, 0.6), r, shell)
	strut(parent, a.lerp(b, 0.5), b, r * 0.52, rod)


## Low segment hose routed through explicit control points.
static func hose(parent: Node3D, points: Array, r: float, mat: Material) -> void:
	for i in range(points.size() - 1):
		strut(parent, points[i], points[i + 1], r, mat)


static func _add(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


## Bake all static meshes under `root` into one MeshInstance per material.
static func merge(root: Node3D) -> Node3D:
	var buckets := {}
	_collect(root, Transform3D.IDENTITY, buckets, true)
	var out := Node3D.new()
	for mat in buckets:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for item in buckets[mat]:
			# append_from mixes vertex streams but does not invent indices for
			# unindexed inputs. A later indexed primitive otherwise hides all
			# earlier unindexed armour/roofs. Normalize before concatenating.
			var part := SurfaceTool.new()
			part.create_from(item[0], 0)
			part.deindex()
			st.append_from(part.commit(), 0, item[1])
		st.index()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		out.add_child(mi)
	root.free()
	return out


static func _collect(n: Node3D, xf: Transform3D, buckets: Dictionary, is_root: bool) -> void:
	var t := xf if is_root else xf * n.transform
	if n is MeshInstance3D and n.mesh:
		var mat: Material = n.material_override
		if not buckets.has(mat):
			buckets[mat] = []
		buckets[mat].append([n.mesh, t * Transform3D.IDENTITY.scaled(Vector3.ONE)])
	for c in n.get_children():
		if c is Node3D:
			_collect(c, t, buckets, false)
