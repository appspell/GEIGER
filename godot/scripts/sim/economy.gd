class_name Economy
extends RefCounted
## Daily income and the capture rules.


static func pay_income(w: World) -> void:
	for s in w.map.structures:
		if s.owner == -1:
			continue
		var r: Dictionary = w.res[s.owner]
		var mul: float = w.income_mul[s.owner]
		if s.kind == "base":
			r.general += Cfg.INCOME_BASE * mul
		else:
			r.general += Cfg.INCOME_FACTORY_GENERAL * mul
			r[s.ftype] += Cfg.INCOME_FACTORY_SPECIFIC * mul


static func capture_radius(s: GData.Struct) -> float:
	return Cfg.CAPTURE_BASE_R if s.kind == "base" else Cfg.CAPTURE_FACTORY_R


## A structure flips when only one side's robots stand on its pad long enough.
## Contested pads freeze; an unattended pad slowly loses partial progress.
static func update_capture(w: World, dt: float) -> void:
	for s in w.map.structures:
		var c: Vector2 = s.center()
		var R := capture_radius(s)
		var n := Cfg.zeros()
		var crews: Array = []
		for i in Cfg.SIDES:
			crews.append([])
		for r in w.robots:
			if r.alive and r.pos().distance_squared_to(c) <= R * R:
				n[r.side] += 1
				crews[r.side].append(r)
		# the side with the most robots on the pad works it; a tie freezes it
		var side := -1
		var most := 0
		var tie := false
		for i in Cfg.SIDES:
			if n[i] > most:
				most = n[i]
				side = i
				tie = false
			elif n[i] == most and most > 0:
				tie = true
		if tie:
			continue
		if side == -1 or side == s.owner:
			s.progress = maxf(0.0, s.progress - Cfg.CAPTURE_DECAY * dt)
			if s.progress == 0.0:
				s.cap_side = -1
			continue
		if s.cap_side != side and s.progress > 0.0:
			s.progress = maxf(0.0, s.progress - Cfg.CAPTURE_DECAY * 2.0 * dt)
			continue
		s.cap_side = side
		var rate := Cfg.CAPTURE_BASE_RATE if s.kind == "base" else Cfg.CAPTURE_FACTORY_RATE
		s.progress += rate * crew_power(crews[side]) * dt
		if s.progress >= 1.0:
			var prev: int = s.owner
			s.owner = side
			s.progress = 0.0
			s.cap_side = -1
			s.tower = false # a fallen factory loses its tower
			for r in crews[side]:
				w.award(r, "capture")
			w.emit("capture", {"id": s.id, "owner": side, "prev": prev})


## Capture speed of the robots on a pad: the best counts fully, the next two
## add half each; veterans of capture work faster.
static func crew_power(crew: Array) -> float:
	var power: Array = crew.map(func(r): return 1.0 + r.capture_rank() * Cfg.CAPTURE_RANK_BONUS)
	power.sort()
	power.reverse()
	var total := 0.0
	for i in mini(3, power.size()):
		total += power[i] * (1.0 if i == 0 else 0.5)
	return total
