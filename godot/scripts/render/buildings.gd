class_name Buildings
extends RefCounted
## Original dieselpunk buildings. HQ: a fortified compound with a brick
## command hall, watchtower, radio mast, sandbags, fuel tanks and a flag.
## Factory: brick works with a sawtooth roof, smoking chimney, water tower,
## pipework and a loading dock. Static parts are merged per material.

const P = preload("res://scripts/render/robot_parts.gd")
const M = preload("res://scripts/render/building_mats.gd")


## Triangular prism (gable or sawtooth roof) spanning `w` along x, `d` along z.
## `peak` in 0..1 places the ridge (0.5 = symmetric gable).
static func prism(parent: Node3D, w: float, d: float, h: float, mat: Material, pos: Vector3, peak := 0.5) -> void:
	var x0 := -w / 2
	var x1 := w / 2
	var xp := lerpf(x0, x1, peak)
	var z0 := -d / 2
	var z1 := d / 2
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := [
		[Vector3(x0, 0, z1), Vector3(xp, h, z1), Vector3(x1, 0, z1)], # gable ends
		[Vector3(x1, 0, z0), Vector3(xp, h, z0), Vector3(x0, 0, z0)],
		[Vector3(x0, 0, z0), Vector3(xp, h, z0), Vector3(xp, h, z1)], # left slope
		[Vector3(x0, 0, z0), Vector3(xp, h, z1), Vector3(x0, 0, z1)],
		[Vector3(x1, 0, z1), Vector3(xp, h, z1), Vector3(xp, h, z0)], # right slope
		[Vector3(x1, 0, z1), Vector3(xp, h, z0), Vector3(x1, 0, z0)],
	]
	for t in tris:
		for v in t:
			st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _two_sided(mat)
	mi.position = pos
	parent.add_child(mi)


static var _ts := {}

## Roof prisms are seen from both sides; a double-sided copy avoids culled slopes.
static func _two_sided(mat: Material) -> Material:
	if not (mat is BaseMaterial3D):
		return mat
	if not _ts.has(mat):
		var m: BaseMaterial3D = mat.duplicate()
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_ts[mat] = m
	return _ts[mat]


static func _sandbags(n: Node3D, from_a: float, to_a: float, r: float, mat: Material) -> void:
	var a := from_a
	while a < to_a:
		for layer in 2:
			var aa := a + (0.06 if layer else 0.0)
			var bag := P.capsule(n, 0.045, 0.2, mat, Vector3(cos(aa) * r, 0.22 + layer * 0.07, sin(aa) * r), Vector3(0, -aa, PI / 2))
			bag.scale = Vector3(1, 1, 0.75)
		a += 0.12


static func hq(n: Node3D, light: Material, flag_mat: ShaderMaterial) -> void:
	var conc := M.concrete()
	var brick := M.brick()
	var corr := M.corrugated()
	var wood := M.wood()
	var dark := P.metal(Color("#2a2520"), 0.6)
	var steel := P.metal(Color("#9c968a"), 0.4)
	var canvas := P.paint(Color("#8a8466"), 0.2)
	var s := Node3D.new()
	# foundation slab with a raised kerb and the team light strip
	P.box(s, Vector3(3.6, 0.16, 3.6), conc, Vector3(0, 0.08, 0))
	P.torus(s, 1.82, 0.025, light, Vector3(0, 0.17, 0))
	# brick command hall, plinth, cornice and gable roof of corrugated iron
	P.box(s, Vector3(1.9, 0.12, 1.3), conc, Vector3(-0.2, 0.22, -0.35))
	P.box(s, Vector3(1.8, 0.85, 1.2), brick, Vector3(-0.2, 0.7, -0.35))
	P.box(s, Vector3(1.88, 0.06, 1.28), conc, Vector3(-0.2, 1.14, -0.35))
	prism(s, 1.95, 1.32, 0.45, corr, Vector3(-0.2, 1.17, -0.35))
	# assembly bay door with hazard stripes on the front wall
	P.box(s, Vector3(0.7, 0.6, 0.04), corr, Vector3(-0.35, 0.58, 0.27))
	P.box(s, Vector3(0.78, 0.06, 0.05), P.paint(Color("#d9a91f"), 0.3), Vector3(-0.35, 0.91, 0.27))
	for wx in [0.35, 0.6]: # small windows
		P.box(s, Vector3(0.16, 0.2, 0.03), M.windows(true), Vector3(wx, 0.78, 0.26))
	# rooftop gun emplacement
	P.cyl(s, 0.16, 0.2, 0.12, dark, Vector3(-0.6, 1.5, -0.35))
	P.cyl(s, 0.03, 0.03, 0.5, steel, Vector3(-0.38, 1.58, -0.35), Vector3(0, 0, -PI / 2))
	# timber watchtower with a tin roof and floodlights
	var tw := Vector3(1.15, 0, 0.95)
	for c in [Vector3(-0.2, 0, -0.2), Vector3(0.2, 0, -0.2), Vector3(-0.2, 0, 0.2), Vector3(0.2, 0, 0.2)]:
		P.strut(s, tw + c * 1.25, tw + c * 0.85 + Vector3(0, 1.5, 0), 0.025, wood)
	P.strut(s, tw + Vector3(-0.25, 0.2, -0.25), tw + Vector3(0.25, 1.1, 0.25), 0.012, wood) # bracing
	P.strut(s, tw + Vector3(0.25, 0.2, -0.25), tw + Vector3(-0.25, 1.1, 0.25), 0.012, wood)
	P.box(s, Vector3(0.5, 0.05, 0.5), wood, tw + Vector3(0, 1.5, 0))
	P.box(s, Vector3(0.5, 0.2, 0.03), wood, tw + Vector3(0, 1.62, 0.24))
	P.box(s, Vector3(0.03, 0.2, 0.5), wood, tw + Vector3(0.24, 1.62, 0))
	prism(s, 0.6, 0.6, 0.22, corr, tw + Vector3(0, 1.85, 0))
	for c in [Vector3(-0.17, 0, 0.17), Vector3(0.17, 0, -0.17)]:
		P.strut(s, tw + c + Vector3(0, 1.5, 0), tw + c + Vector3(0, 1.85, 0), 0.012, wood)
	P.box(s, Vector3(0.08, 0.06, 0.06), P.glow(Color("#fff1c8"), 3.0), tw + Vector3(0.22, 1.72, 0.22))
	# radio mast on guy wires
	var mast := Vector3(-1.25, 0, -1.2)
	P.cyl(s, 0.025, 0.045, 2.8, steel, mast + Vector3(0, 1.4, 0))
	P.box(s, Vector3(0.4, 0.02, 0.02), steel, mast + Vector3(0, 2.6, 0))
	for g in [Vector3(0.9, 0, 0.3), Vector3(-0.3, 0, 0.9), Vector3(0.2, 0, -0.5)]:
		P.strut(s, mast + Vector3(0, 2.4, 0), mast + g + Vector3(0, 0.16, 0), 0.004, dark)
	P.sphere(s, 0.05, light, mast + Vector3(0, 2.85, 0))
	# sandbag walls on two sides, fuel tanks, crates, tarp stack
	_sandbags(s, 0.2, 1.3, 1.62, canvas)
	_sandbags(s, 3.4, 4.6, 1.62, canvas)
	for z in [-0.95, -0.6]:
		P.cyl(s, 0.16, 0.16, 0.7, P.paint(Color("#7a2a1a"), 0.6), Vector3(1.05, 0.33, z), Vector3(0, 0, PI / 2))
		P.box(s, Vector3(0.06, 0.14, 0.3), dark, Vector3(0.8, 0.22, z))
		P.box(s, Vector3(0.06, 0.14, 0.3), dark, Vector3(1.3, 0.22, z))
	for c in [Vector3(0.55, 0.26, 1.15), Vector3(0.75, 0.26, 1.25), Vector3(0.62, 0.45, 1.2)]:
		P.box(s, Vector3(0.2, 0.2, 0.2), wood, c, Vector3(0, c.x * 3.0, 0))
	n.add_child(P.merge(s))
	# flag on its own pole (animated, not merged)
	P.cyl(n, 0.012, 0.018, 1.8, steel, Vector3(-1.35, 1.06, 1.25))
	var q := QuadMesh.new()
	q.size = Vector2(0.55, 0.34)
	var flag := MeshInstance3D.new()
	flag.mesh = q
	flag.material_override = flag_mat
	flag.position = Vector3(-1.35 + 0.29, 1.75, 1.25)
	n.add_child(flag)


static func factory(n: Node3D, light: Material, ftype: String) -> MeshInstance3D:
	var conc := M.concrete()
	var brick := M.brick(Color("#7e4430"))
	var corr := M.corrugated()
	var dark := P.metal(Color("#2a2520"), 0.6)
	var steel := P.metal(Color("#8c867a"), 0.45)
	var rust := M.corrugated(Color("#6b4a33"))
	var s := Node3D.new()
	P.box(s, Vector3(1.9, 0.12, 1.7), conc, Vector3(0, 0.06, 0))
	P.box(s, Vector3(1.4, 0.7, 1.1), brick, Vector3(0, 0.47, 0))
	P.box(s, Vector3(1.46, 0.05, 1.16), conc, Vector3(0, 0.84, 0)) # cornice
	# sawtooth roof: three teeth, steep glazed faces towards +x
	for i in 3:
		prism(s, 0.47, 1.12, 0.3, corr, Vector3(-0.47 + i * 0.47, 0.86, 0), 0.85)
	# brick chimney with iron bands and a cap
	var ch := Vector3(-0.55, 0, -0.42)
	P.cyl(s, 0.09, 0.14, 2.3, brick, ch + Vector3(0, 1.15, 0), Vector3.ZERO, 12)
	for y in [0.8, 1.5, 2.1]:
		P.cyl(s, 0.13 - y * 0.02, 0.13 - y * 0.02, 0.04, dark, ch + Vector3(0, y, 0), Vector3.ZERO, 12)
	P.cyl(s, 0.12, 0.1, 0.08, dark, ch + Vector3(0, 2.32, 0), Vector3.ZERO, 12)
	# water tower on four legs
	var wt := Vector3(0.62, 0, -0.55)
	for c in [Vector3(-0.12, 0, -0.12), Vector3(0.12, 0, -0.12), Vector3(-0.12, 0, 0.12), Vector3(0.12, 0, 0.12)]:
		P.strut(s, wt + c * 1.2, wt + c + Vector3(0, 1.1, 0), 0.015, steel)
	P.cyl(s, 0.2, 0.2, 0.36, rust, wt + Vector3(0, 1.28, 0), Vector3.ZERO, 16)
	P.cyl(s, 0.0, 0.22, 0.14, dark, wt + Vector3(0, 1.53, 0), Vector3.ZERO, 16)
	# pipework along the front wall and down into the ground
	P.cyl(s, 0.035, 0.035, 1.3, steel, Vector3(0, 0.62, 0.58), Vector3(0, 0, PI / 2))
	P.cyl(s, 0.035, 0.035, 0.55, steel, Vector3(0.64, 0.36, 0.58))
	P.cyl(s, 0.05, 0.05, 0.06, dark, Vector3(0.64, 0.62, 0.58))
	# loading dock with a roll-up door
	P.box(s, Vector3(0.6, 0.16, 0.3), conc, Vector3(-0.25, 0.2, 0.7))
	P.box(s, Vector3(0.5, 0.42, 0.03), corr, Vector3(-0.25, 0.45, 0.56))
	P.box(s, Vector3(0.56, 0.05, 0.04), P.paint(Color("#d9a91f"), 0.3), Vector3(-0.25, 0.68, 0.565))
	# owner light strip and the part sign
	P.box(s, Vector3(1.42, 0.03, 1.12), light, Vector3(0, 0.76, 0))
	P.box(s, Vector3(0.36, 0.36, 0.03), dark, Vector3(0.35, 0.95, 0.56))
	P.cyl(s, 0.12, 0.12, 0.02, P.glow(Cfg.PART_COLORS[ftype], 2.6), Vector3(0.35, 0.95, 0.575), Vector3(PI / 2, 0, 0))
	n.add_child(P.merge(s))
	# side windows (separate so they can light up when the factory is ours)
	var win := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(1.2, 0.24, 1.12)
	win.mesh = wm
	win.material_override = M.windows(false)
	win.position = Vector3(0, 0.55, 0)
	n.add_child(win)
	return win


## Smoke rising from a chimney top (local position).
static func smoke(n: Node3D, at: Vector3, mobile: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 14 if mobile else 32
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.position = at
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.25, 1, 0.1)
	pm.spread = 12.0
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 0.55
	pm.gravity = Vector3(0.12, 0.05, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.3))
	curve.add_point(Vector2(1, 1.6))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.32, 0.31, 0.3, 0.55))
	ramp.set_color(1, Color(0.6, 0.6, 0.6, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.35)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	var sg := Gradient.new()
	sg.set_color(0, Color(1, 1, 1, 1))
	sg.set_color(1, Color(1, 1, 1, 0))
	soft.gradient = sg
	mat.albedo_texture = soft
	q.material = mat
	p.draw_pass_1 = q
	n.add_child(p)
	return p
