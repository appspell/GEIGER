extends SceneTree
## Regression checks: raster alpha, mobile particle limits, delayed birth and cleanup.
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func _init() -> void:
	call_deferred("run")

func run() -> void:
	var fx := FxViews.new()
	fx.world = World.new(GameMap.new(), 1)
	root.add_child(fx)
	for name in ["smoke", "snow", "flash", "explosion"]:
		var tex: Texture2D = load("res://assets/textures/fx/%s.png" % name)
		var img := tex.get_image()
		check(img.has_mipmaps(), name + " lacks mipmaps")
		check(img.get_pixel(0, 0).a < 0.05, name + " has opaque corners")
	fx.smoke(Vector3.ZERO, 1, 2)
	check(fx._puffs.size() == 3, "smoke birth")
	check(not fx._puffs[1].node.visible, "delayed smoke must start hidden")
	fx.sync(0.13, 0)
	check(fx._puffs[1].node.visible, "delayed smoke must become visible")
	for i in 300:
		fx.puff(Vector3.ZERO, FxViews.FIRE, 0.1, 1, 0.3, 0)
		fx.smoke(Vector3.ZERO, 1, 2)
	check(fx._puffs.size() == fx._puff_limit, "cosmetic particle cap")
	for p in fx._puffs:
		check(p.node.mesh is QuadMesh, "effects must use billboards")
		check(p.mat.albedo_texture != null, "effect missing raster")
	fx._warn_ring(Vector3.ZERO, 2)
	check(fx._puffs.size() == fx._puff_limit + 1, "warning ring lost at cosmetic limit")
	for i in 100:
		fx._beam(Vector3.ZERO, Vector3.UP, Color.WHITE)
		fx._flash(Vector3.ZERO, Color.WHITE, 2, 0.3)
	check(fx._beams.size() == 48, "beam cap")
	check(fx._lights.size() == 4, "light cap")
	fx.sync(10.0, 0)
	check(fx._puffs.is_empty() and fx._beams.is_empty() and fx._lights.is_empty(), "effects leaked after expiry")
	fx.queue_free()
	await process_frame
	print("FX_RESULT failures=", failures)
	quit(1 if failures else 0)
