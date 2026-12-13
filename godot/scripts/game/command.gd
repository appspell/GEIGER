class_name Command
extends RefCounted
## The player's hand on the battlefield: turns taps into selection and orders,
## exactly as the web build did. UI listens to the signals and shows panels.

signal open_bay(base: GData.Struct)
signal open_orders()
signal open_info(title: String, body: String)
signal open_factory(f: GData.Struct)
signal close_panel()
signal toast(msg: String, kind: String)

const ORDER_LABEL := {"capture": "Capture", "hunt": "Hunt", "assault": "Assault", "guard": "Guard", "hold": "Hold", "move": "Move"}

var m: Match
var pick_radius := 40.0


func _init(p_match: Match) -> void:
	m = p_match


func selected() -> Array:
	var out: Array = []
	for id in m.marks.selected.keys():
		var r := m.world.robot(id)
		if r:
			out.append(r)
	return out


func select(ids: Array) -> void:
	m.marks.selected.clear()
	for id in ids:
		m.marks.selected[id] = true
	if ids.is_empty():
		close_panel.emit()
	else:
		open_orders.emit()


func select_all() -> void:
	var ids: Array = []
	for r in m.world.robots:
		if r.alive and r.side == 0:
			ids.append(r.id)
	if ids.is_empty():
		toast.emit("No robots yet", "")
	else:
		select(ids)


func order_all(kind: String) -> void:
	for r in selected():
		m.world.set_order(r, GData.Order.make(kind))


func detonate() -> void:
	for r in selected():
		if r.design.core:
			r.detonate = true


func tap(sp: Vector2) -> void:
	var w := m.world
	if m.paused or w.winner != -1:
		return
	var g := Picker.ground(m.rig.cam, m.hf, sp)
	var sel := selected()
	var r := Picker.robot(m.rig.cam, w, m.hf, sp, pick_radius)
	if r:
		if r.side == 0:
			select([r.id])
		elif not sel.is_empty():
			for s in sel:
				w.set_order(s, GData.Order.make("hunt", NAN, NAN, r.id))
			m.marks.marker(r.x, r.z, true)
			toast.emit("Hunting target", "")
		else:
			open_info.emit("%s robot" % Factions.get_data(w.factions[r.side]).name, "%s · HP %d/%d" % [Cfg.design_name(r.design), ceili(r.hp), int(r.max_hp)])
		return
	var s := Picker.structure(m.rig.cam, w, m.hf, sp, pick_radius * 1.6, g)
	if s:
		if not sel.is_empty() and s.owner != 0:
			for a in sel:
				w.set_order(a, GData.Order.make("capture", NAN, NAN, s.id))
			m.marks.marker(s.tx + 0.5, s.ty + 0.5, s.owner > 0)
			toast.emit("Capturing", "")
			return
		if not sel.is_empty() and s.owner == 0 and s.kind != "base":
			for a in sel:
				w.set_order(a, GData.Order.make("guard", s.tx + 0.5, s.ty + 0.5))
			m.marks.marker(s.tx + 0.5, s.ty + 0.5)
			toast.emit("Guarding", "")
			return
		_open_structure(s)
		return
	if not is_nan(g.x) and not sel.is_empty():
		m.marks.marker(g.x, g.z)
		for i in sel.size():
			var a: GData.Robot = sel[i]
			var ang := i * 2.4
			var off := 0.0 if i == 0 else 0.8 + i * 0.12
			var p := w.map.nearest_passable(int(floor(g.x + cos(ang) * off)), int(floor(g.z + sin(ang) * off)), a.design.chassis, 3)
			if p.x >= 0:
				w.set_order(a, GData.Order.make("move", p.x + 0.5, p.y + 0.5))
		return
	select([])


func _open_structure(s: GData.Struct) -> void:
	m.marks.selected.clear()
	if s.kind == "base" and s.owner == 0:
		open_bay.emit(s)
		return
	if s.kind == "factory" and s.owner == 0:
		open_factory.emit(s)
		return
	var owner: String = "Yours" if s.owner == 0 else (Factions.get_data(m.world.factions[s.owner]).name if s.owner > 0 else "Neutral")
	var what := ""
	if s.kind == "base":
		what = "Command base. Builds robots, pays 3 credits a day, has a defence turret."
	else:
		var part: String = Cfg.PART_LABELS[s.ftype]
		what = "%s factory. Makes 2 %s parts and 1 credit a day; parts from stock save credits." % [part, part.to_lower()]
		if Cfg.LICENSED.has(s.ftype):
			what += " Owning one lets you fit %s parts at all." % part
	open_info.emit("%s %s" % [owner, s.kind], what + " Select robots, then tap it to capture.")
