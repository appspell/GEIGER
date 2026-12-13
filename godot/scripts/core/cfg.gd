class_name Cfg
extends RefCounted
## Balance numbers and shared enums (ported from the web build's config.ts).

enum Tile { FLAT, ROUGH, CHASM, WALL }

const TICK := 1.0 / 30.0
## Four commanders, one per map corner: side 0 is the player (bottom-left),
## then clockwise in 90° steps: top-left, top-right, bottom-right.
const SIDES := 4
const TEAM_COLORS := [Color("#35d6ff"), Color("#ff4a3a"), Color("#b779ff"), Color("#ffb02e")]
const NEUTRAL_COLOR := Color("#8a97a8")
const DAY_SECONDS := 8.0
const ROBOT_CAP := 16
const START_GENERAL := 30.0

const FACTORY_KINDS := ["chassis", "cannon", "rocket", "laser", "core", "circuit"]
const RES_KINDS := ["general", "chassis", "cannon", "rocket", "laser", "core", "circuit"]

const INCOME_BASE := 3.0
const INCOME_FACTORY_GENERAL := 1.0
const INCOME_FACTORY_SPECIFIC := 2.0

const CAPTURE_FACTORY_R := 1.9
const CAPTURE_BASE_R := 2.4
# one robot alone: factory 10 s, base 22 s; helpers add half a robot each (max 3)
const CAPTURE_FACTORY_RATE := 1.0 / 10.0
const CAPTURE_BASE_RATE := 1.0 / 22.0
const CAPTURE_DECAY := 1.0 / 8.0

## Parts missing from stock are bought with credits at this markup, so every
## factory you hold makes robots cheaper. Advanced parts also need a licence:
## at least one factory of that type, or they cannot be fitted at all.
const PART_MARKUP := 1.5

## Dominance victory: hold this share of all structures for DOMINANCE_TIME.
const DOMINANCE_SHARE := 0.65
const DOMINANCE_TIME := 150.0
const LICENSED := ["laser", "core", "circuit"]

## Veterancy: ranks 1-3 earned by finished captures and by kills.
const RANK_AT := [2, 4, 7]
const CAPTURE_RANK_BONUS := 0.25 # capture speed per rank
const COMBAT_RANK_DMG := 0.12 # damage per rank
const COMBAT_RANK_ACC := 0.03 # hit chance per rank

## Chassis decide speed and where a robot can go. Speeds are multipliers on
## each terrain; 0 means impassable. Mountains stop everything.
##   legs: slow, wade through water, cannot climb rocky ground
##   tracks: faster, crawl over rocks slowly, cannot enter water
##   hover: fastest, crosses rocks and water alike, thin armour
const CHASSIS := {
	"walker": {"label": "Strider", "cost": 4, "hp": 10, "speed": 1.0, "rough": 0.0, "water": 0.6},
	"tracks": {"label": "Crawler", "cost": 7, "hp": 17, "speed": 1.5, "rough": 0.45, "water": 0.0},
	"hover": {"label": "Skimmer", "cost": 11, "hp": 8, "speed": 2.1, "rough": 1.0, "water": 1.0},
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
## Defence towers: only on a factory you own, one each, at most TOWER_CAP per
## side, weaker than a citadel turret, and lost when the factory falls. They
## guard the economy without walling off lanes.
const TOWER := {"range": 4.5, "dmg": 2.0, "cooldown": 1.4, "credits": 15, "cannon": 5}
const TOWER_CAP := 3

## Citadel turret marks; index = level - 1. Upgrades stay with the building.
const GUN_LEVELS := [
	{"range": 5.5, "dmg": 2.5, "cooldown": 1.3, "cost": 0},
	{"range": 6.0, "dmg": 3.0, "cooldown": 1.15, "cost": 20},
	{"range": 6.5, "dmg": 3.5, "cooldown": 1.0, "cost": 35},
]

const PART_COLORS := {
	"chassis": Color("#9be15d"), "cannon": Color("#ffd166"), "rocket": Color("#ff8c42"),
	"laser": Color("#ff4fd8"), "core": Color("#7cf7ff"), "circuit": Color("#a28bff"),
}
const PART_LABELS := {
	"chassis": "Chassis", "cannon": "Cannon", "rocket": "Rockets", "laser": "Lance", "core": "Fusion", "circuit": "Circuits",
}


static func team_color(side: int) -> Color:
	return TEAM_COLORS[side] if side >= 0 and side < SIDES else NEUTRAL_COLOR


static func zeros() -> Array:
	var a: Array = []
	a.resize(SIDES)
	a.fill(0)
	return a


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


## What a design costs from this stockpile: parts taken from stock by kind,
## and the credits for whatever is missing (at PART_MARKUP).
static func quote(res: Dictionary, d: GDesign) -> Dictionary:
	var spec := {}
	var credits := 0.0
	for p in design_parts(d):
		var k: String = p[0]
		var c: float = p[1]
		var avail: float = res[k] - spec.get(k, 0.0)
		var use := minf(avail, c)
		spec[k] = spec.get(k, 0.0) + use
		credits += (c - use) * PART_MARKUP
	return {"parts": spec, "credits": credits}


static func can_afford(res: Dictionary, d: GDesign) -> bool:
	return quote(res, d).credits <= res.general + 1e-4


static func pay(res: Dictionary, d: GDesign) -> void:
	var q := quote(res, d)
	for k in q.parts:
		res[k] -= q.parts[k]
	res.general -= q.credits


## Advanced parts this design needs a factory licence for and `owned` lacks.
static func missing_licences(d: GDesign, owned: Dictionary) -> Array:
	var need: Array = []
	for k in LICENSED:
		var uses: bool = d.weapons.has(k) if k == "laser" else (d.core if k == "core" else d.circuit)
		if uses and not owned.has(k):
			need.append(k)
	return need


static func rank(count: int) -> int:
	var r := 0
	for t in RANK_AT:
		if count >= t:
			r += 1
	return r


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
