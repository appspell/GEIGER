class_name Cfg
extends RefCounted
## Balance numbers and shared enums (ported from the web build's config.ts).

enum Tile { FLAT, ROUGH, CHASM, WALL }

const TICK := 1.0 / 30.0
const DAY_SECONDS := 8.0
const ROBOT_CAP := 16
const START_GENERAL := 25.0

const FACTORY_KINDS := ["chassis", "cannon", "rocket", "laser", "core", "circuit"]
const RES_KINDS := ["general", "chassis", "cannon", "rocket", "laser", "core", "circuit"]

const INCOME_BASE := 3.0
const INCOME_FACTORY_GENERAL := 1.0
const INCOME_FACTORY_SPECIFIC := 2.0

const CAPTURE_FACTORY_R := 1.9
const CAPTURE_BASE_R := 2.4
const CAPTURE_FACTORY_RATE := 1.0 / 4.0
const CAPTURE_BASE_RATE := 1.0 / 18.0
const CAPTURE_DECAY := 1.0 / 3.0

const CHASSIS := {
	"walker": {"label": "Strider", "cost": 4, "hp": 10, "speed": 1.15, "rough": 0.85, "chasm": false},
	"tracks": {"label": "Crawler", "cost": 7, "hp": 17, "speed": 1.5, "rough": 0.45, "chasm": false},
	"hover": {"label": "Skimmer", "cost": 11, "hp": 8, "speed": 2.3, "rough": 1.0, "chasm": true},
}

const WEAPONS := {
	"cannon": {"label": "Autocannon", "cost": 5, "range": 4.0, "dmg": 2.0, "cooldown": 1.0, "proj_speed": 11.0, "splash": 0.0},
	"rocket": {"label": "Rockets", "cost": 9, "range": 6.5, "dmg": 4.0, "cooldown": 2.4, "proj_speed": 7.0, "splash": 0.9},
	"laser": {"label": "Lance", "cost": 13, "range": 5.0, "dmg": 3.4, "cooldown": 1.1, "proj_speed": 0.0, "splash": 0.0},
}

const CORE := {"label": "Fusion charge", "cost": 22, "radius": 3.6}
const CIRCUIT := {"label": "Targeting computer", "cost": 10, "acc": 0.25, "range": 0.5}
const BASE_ACCURACY := 0.68
const BASE_GUN := {"range": 5.5, "dmg": 2.5, "cooldown": 1.3}

const PART_COLORS := {
	"chassis": Color("#9be15d"), "cannon": Color("#ffd166"), "rocket": Color("#ff8c42"),
	"laser": Color("#ff4fd8"), "core": Color("#7cf7ff"), "circuit": Color("#a28bff"),
}
const PART_LABELS := {
	"chassis": "Chassis", "cannon": "Cannon", "rocket": "Rockets", "laser": "Lance", "core": "Fusion", "circuit": "Circuits",
}


static func empty_res() -> Dictionary:
	var r := {}
	for k in RES_KINDS:
		r[k] = 0.0
	return r


## Itemised cost: array of [kind, amount].
static func design_parts(d: GDesign) -> Array:
	var parts := [["chassis", float(CHASSIS[d.chassis].cost)]]
	for w in d.weapons:
		parts.append([w, float(WEAPONS[w].cost)])
	if d.core:
		parts.append(["core", float(CORE.cost)])
	if d.circuit:
		parts.append(["circuit", float(CIRCUIT.cost)])
	return parts


static func design_total(d: GDesign) -> float:
	var t := 0.0
	for p in design_parts(d):
		t += p[1]
	return t


static func is_valid(d: GDesign) -> bool:
	return d.weapons.size() > 0 or d.core


## Specific stock is spent first; the remainder comes out of general.
static func can_afford(res: Dictionary, d: GDesign) -> bool:
	var general: float = res.general
	var spec := {}
	for p in design_parts(d):
		var k: String = p[0]
		var c: float = p[1]
		var avail: float = spec.get(k, res[k])
		var use := minf(avail, c)
		spec[k] = avail - use
		general -= c - use
	return general >= 0.0


static func pay(res: Dictionary, d: GDesign) -> void:
	for p in design_parts(d):
		var use := minf(res[p[0]], p[1])
		res[p[0]] -= use
		res.general -= p[1] - use


static func stats(d: GDesign) -> Dictionary:
	var ch: Dictionary = CHASSIS[d.chassis]
	var modules := d.weapons.size() + (1 if d.core else 0) + (1 if d.circuit else 0)
	var max_hp := float(ch.hp) + d.weapons.size() * 2 + (1 if d.circuit else 0)
	var speed: float = ch.speed * maxf(0.7, 1.0 - modules * 0.05)
	var rng := 0.0
	var dps := 0.0
	for w in d.weapons:
		rng = maxf(rng, WEAPONS[w].range)
		dps += WEAPONS[w].dmg / WEAPONS[w].cooldown
	if rng > 0 and d.circuit:
		rng += CIRCUIT.range
	dps *= BASE_ACCURACY + (CIRCUIT.acc if d.circuit else 0.0)
	return {"max_hp": max_hp, "speed": speed, "range": rng, "dps": dps}


static func design_name(d: GDesign) -> String:
	var w := ""
	for x in d.weapons:
		w += x.substr(0, 1).to_upper()
	return CHASSIS[d.chassis].label + ("-" + w if w != "" else "") + ("☢" if d.core else "") + ("+" if d.circuit else "")
