extends SceneTree
## Four-AI match with a status line every 2 minutes: why do games stall?

func _init() -> void:
	var m := MapGen.generate(31 * 3)
	var w := World.new(m, 1)
	w.factions = ["ironmark", "stiltborn", "kettle", "hoarfrost"]
	var ai := [Commander.new(w, 0, "normal"), Commander.new(w, 1, "adaptive"), Commander.new(w, 2, "adaptive"), Commander.new(w, 3, "adaptive")]
	var next := 120.0
	while w.winner == -1 and w.time < 60.0 * 30.0:
		for a in ai:
			a.update(Cfg.TICK)
		w.step()
		w.events.clear()
		if w.time > 900.0 and fmod(w.time, 20.0) < Cfg.TICK:
			var alive := w.alive_sides()
			var weak: int = alive[0]
			for sd in alive:
				if w.bases_of(sd).size() < w.bases_of(weak).size():
					weak = sd
			for b in w.bases_of(weak):
				var near := Cfg.zeros()
				var goals := Cfg.zeros()
				for r in w.robots:
					if r.alive and r.pos().distance_to(b.center()) < 5.0:
						near[r.side] += 1
					if r.alive and r.goal_structure == b.id:
						goals[r.side] += 1
				print("  t=%.1fm weak s%d base %d gun%d prog %.2f cap_side %d near %s heading-here %s" % [w.time / 60, weak, b.id, b.gun_level, b.progress, b.cap_side, near, goals])
		if w.time >= next:
			next += 120.0
			var line := "t=%dm" % int(w.time / 60)
			for sd in Cfg.SIDES:
				var bases: Array = w.bases_of(sd)
				var guns: Array = bases.map(func(b): return b.gun_level)
				var fac := m.structures.filter(func(s): return s.kind == "factory" and s.owner == sd).size()
				var orders := {}
				for r in w.robots:
					if r.alive and r.side == sd:
						orders[r.order.kind] = orders.get(r.order.kind, 0) + 1
				line += " | s%d b%d%s f%d r%d %s foc%d sk%.2f cr%d" % [sd, bases.size(), guns, fac, w.alive_count(sd), orders, w.focus[sd], ai[sd].director.skill, int(w.res[sd].general)]
			print(line)
	print("winner ", w.winner, " t=", w.time / 60.0)
	quit()
