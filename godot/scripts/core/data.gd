class_name GData
extends RefCounted
## Plain data classes for the simulation (no rendering).

## Orders a robot can carry.
const ORDERS := ["hold", "move", "capture", "hunt", "assault", "guard"]


class Order:
	extends RefCounted
	var kind := "hold"
	var x := NAN
	var z := NAN
	var target_id := -1

	static func make(k: String, px := NAN, pz := NAN, target := -1) -> Order:
		var o := Order.new()
		o.kind = k
		o.x = px
		o.z = pz
		o.target_id = target
		return o


class Struct:
	extends RefCounted
	var id := 0
	var kind := "factory" # or "base"
	var ftype := ""
	var tx := 0
	var ty := 0
	var owner := -1
	var cap_side := -1
	var progress := 0.0
	var home := -1
	var gun_level := 1 # citadel turret mark (bases)
	var tower := false # defence tower raised on a factory

	func center() -> Vector2:
		return Vector2(tx + 0.5, ty + 0.5)


class Robot:
	extends RefCounted
	var id := 0
	var side := 0
	var design: GDesign
	var x := 0.0
	var z := 0.0
	var px := 0.0
	var pz := 0.0
	var heading := 0.0
	var turret := 0.0
	var hp := 0.0
	var max_hp := 0.0
	var speed := 1.0
	var order: Order = Order.make("hold")
	var goal := Vector2(NAN, NAN)
	var goal_structure := -1
	var path := PackedVector2Array()
	var path_idx := 0
	var repath_t := 0.0
	var think_t := 0.0
	var cooldowns := PackedFloat32Array()
	var target := -1
	var stuck_t := 0.0
	var last := Vector2.ZERO
	var alive := true
	var born_at := 0.0
	var detonate := false
	var captures := 0 # finished captures this robot stood on
	var kills := 0

	func capture_rank() -> int:
		return Cfg.rank(captures)

	func combat_rank() -> int:
		return Cfg.rank(kills)

	func pos() -> Vector2:
		return Vector2(x, z)

	func has_goal() -> bool:
		return not is_nan(goal.x)


class Projectile:
	extends RefCounted
	var side := 0
	var weapon := ""
	var s := Vector2.ZERO
	var t_pos := Vector2.ZERO
	var p := Vector2.ZERO
	var t := 0.0
	var dur := 0.1
	var target := -1
	var hit := false
	var dmg := 0.0
	var owner := -1 # robot id that fired, for kill credit
