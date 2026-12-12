class_name RobotParts
extends RefCounted
## Building blocks for robots: weathered PBR materials and primitive parts.
## Every robot is assembled from these, then merged per material for speed.

static var _mat_cache := {}
static var _grime: NoiseTexture2D
static var _bumps: NoiseTexture2D


static func _noise_tex(freq: float, normal: bool, seed: int) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = freq
	n.fractal_octaves = 5
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.noise = n
	t.as_normal_map = normal
	t.bump_strength = 6.0
	return t


## Worn paint: base colour broken up by rust and grime, dented normals.
static func paint(color: Color, rust := 0.45) -> StandardMaterial3D:
	var key := "p%s%.2f" % [color.to_html(), rust]
	if _mat_cache.has(key):
		return _mat_cache[key]
	if _grime == null:
		_grime = _noise_tex(0.02, false, 3)
		_bumps = _noise_tex(0.06, true, 5)
	var m := StandardMaterial3D.new()
	var ramp := Gradient.new()
	ramp.set_color(0, Color("#5a2c12")) # rust
	ramp.set_color(1, color)
	ramp.add_point(clampf(0.45 - rust * 0.3, 0.05, 0.6), Color("#7a4020"))
	ramp.add_point(clampf(0.55 - rust * 0.25, 0.1, 0.7), color.darkened(0.15))
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	var n := FastNoiseLite.new()
	n.seed = int(color.r * 97 + color.g * 31)
	n.frequency = 0.03
	n.fractal_octaves = 5
	tex.noise = n
	tex.color_ramp = ramp
	m.albedo_texture = tex
	m.roughness = 0.62
	m.metallic = 0.45
	m.normal_enabled = true
	m.normal_texture = _bumps
	m.normal_scale = 0.6
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(2, 2, 2)
	_mat_cache[key] = m
	return m


static func metal(color: Color, rough := 0.35) -> StandardMaterial3D:
	var key := "m%s%.2f" % [color.to_html(), rough]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.95
	m.roughness = rough
	_mat_cache[key] = m
	return m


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
	return metal(Color("#1b1916"), 0.9)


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
	m.radial_segments = 18
	m.rings = 10
	var mi := _add(parent, m, mat, pos, Vector3.ZERO)
	mi.scale = scl
	return mi


static func torus(parent: Node3D, r: float, t: float, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = r - t
	m.outer_radius = r + t
	m.rings = 24
	m.ring_segments = 8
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
		sphere(parent, 0.014, mat, p)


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
			st.append_from(item[0], 0, item[1])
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
