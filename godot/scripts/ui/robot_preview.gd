class_name RobotPreview
extends SubViewportContainer
## Live 3D turntable of the design being assembled. Uses the same
## RobotFactory as the battlefield, in its own small world, and only
## renders while visible.

var _vp: SubViewport
var _stage: Node3D
var _model: Dictionary = {}
var _key := ""
var _t := 0.0


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b8c4cc")
	env.ambient_light_energy = 1.1
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, -35, 0)
	key.light_color = Color("#ffe8cf")
	key.light_energy = 2.8
	_vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 150, 0)
	rim.light_color = Color("#9abdd6")
	rim.light_energy = 1.6
	_vp.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 30.0
	_vp.add_child(cam)
	cam.transform = Transform3D.IDENTITY.looking_at(Vector3(0, 0.9, 0) - Vector3(0, 2.8, 6.6)).translated(Vector3(0, 2.8, 6.6))
	var pad := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.15
	disc.bottom_radius = 1.2
	disc.height = 0.06
	pad.mesh = disc
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color("#2a2a26")
	pm.metallic = 0.6
	pm.roughness = 0.5
	pad.material_override = pm
	pad.position.y = -0.03
	_vp.add_child(pad)
	_stage = Node3D.new()
	_vp.add_child(_stage)


func show_design(d: GDesign, faction: String) -> void:
	var k := d.key() + faction
	if k == _key:
		return
	_key = k
	var yaw := 0.6
	if not _model.is_empty():
		yaw = (_model.root as Node3D).rotation.y
		(_model.root as Node3D).queue_free()
	_model = RobotFactory.build(d, 0, faction)
	(_model.root as Node3D).rotation.y = yaw
	_stage.add_child(_model.root)


func _process(dt: float) -> void:
	if not is_visible_in_tree() or _model.is_empty():
		return
	_t += dt
	(_model.root as Node3D).rotation.y += dt * 0.5
	RobotFactory.animate(_model, _t, 0.0, _t)
