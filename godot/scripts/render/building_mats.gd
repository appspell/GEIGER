class_name BuildingMats
extends RefCounted
## Image-generated surface maps, imported and shared across all buildings.
static var _windows := {}

static func brick(tint := Color.WHITE) -> StandardMaterial3D:
	return SurfaceLibrary.material("brick", tint, 1.0, 0.0, 1.6, 0.55)

static func corrugated(tint := Color.WHITE) -> StandardMaterial3D:
	return SurfaceLibrary.material("corrugated", tint, 0.85, 0.5, 1.3, 0.7)

static func concrete(tint := Color.WHITE) -> StandardMaterial3D:
	return SurfaceLibrary.material("concrete", tint, 1.0, 0.0, 0.8, 0.35)

static func wood() -> StandardMaterial3D:
	return SurfaceLibrary.material("wood", Color.WHITE, 1.0, 0.0, 1.4, 0.4)

static func windows(lit: bool) -> StandardMaterial3D:
	if _windows.has(lit):
		return _windows[lit]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#34444a") if not lit else Color("#8d7554")
	m.metallic = 0.0
	m.roughness = 0.23
	m.emission_enabled = lit
	m.emission = Color("#bd8548")
	m.emission_energy_multiplier = 0.65
	_windows[lit] = m
	return m
