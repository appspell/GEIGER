extends SceneTree
## Headless checks: map invariants and AI-vs-AI matches.
## Run: godot --headless --path godot --script res://tests/sim_test.gd -- [maps] [matches]

var failures := 0


func fail(msg: String) -> void:
	failures += 1
	printerr("FAIL ", msg)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var map_count := int(args[0]) if args.size() > 0 else 60
	var match_count := int(args[1]) if args.size() > 1 else 6
	var t0 := Time.get_ticks_msec()
	for seed in range(1, map_count + 1):
		var m := MapGen.generate(seed)
		if m == null:
			fail("seed %d: no map" % seed)
			continue
		var n := m.w * m.h
		for i in n:
			if m.tiles[i] != m.tiles[n - 1 - i]:
				fail("seed %d not symmetric" % seed)
				break
		var home: GData.Struct = null
		var kinds := {}
		for s in m.structures:
			if s.home == 0:
				home = s
			if s.kind == "factory":
				kinds[s.ftype] = true
		if kinds.size() != 6:
			fail("seed %d factory kinds %d" % [seed, kinds.size()])
		for ch in ["walker", "tracks", "hover"]:
			var seen := m.reachable(home.tx + 1, home.ty, ch)
			for s in m.structures:
				var ok := false
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						if seen[m.idx(s.tx + dx, s.ty + dy)]:
							ok = true
				if not ok:
					fail("seed %d %s cannot reach %d" % [seed, ch, s.id])
	print("maps: %d in %d ms" % [map_count, Time.get_ticks_msec() - t0])

	t0 = Time.get_ticks_msec()
	var wins := [0, 0, 0, 0, 0]
	for i in range(1, match_count + 1):
		var m := MapGen.generate(i * 31)
		var w := World.new(m, i)
		w.factions = ["ironmark", "stiltborn", "kettle", "hoarfrost"]
		var ai := [Commander.new(w, 0, "normal"), Commander.new(w, 1, "adaptive"), Commander.new(w, 2, "adaptive"), Commander.new(w, 3, "adaptive")]
		while w.winner == -1 and w.time < 60.0 * 35.0:
			for a in ai:
				a.update(Cfg.TICK)
			w.step()
			w.events.clear()
			for r in w.robots:
				if r.alive and not m.passable(int(floor(r.x)), int(floor(r.z)), r.design.chassis):
					fail("match %d robot %d inside obstacle" % [i, r.id])
					r.alive = false
		wins[w.winner if w.winner >= 0 else 4] += 1
		var owned := Cfg.zeros()
		for s in m.structures:
			if s.owner >= 0:
				owned[s.owner] += 1
		print("#%d %dx%d winner=%d t=%.1fm built=%s lost=%s owned=%s skill=%.2f" % [i, m.w, m.h, w.winner, w.time / 60.0, w.stats.built, w.stats.lost, owned, ai[1].director.skill])
	print("matches: wins by side %s / timeout %d in %d ms" % [wins.slice(0, 4), wins[4], Time.get_ticks_msec() - t0])
	if failures > 0:
		printerr("%d failures" % failures)
	quit(1 if failures > 0 else 0)
