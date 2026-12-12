class_name Factions
extends RefCounted
## Four cosmetic factions, each tied to a season biome and its own robots.

const IDS := ["ironmark", "stiltborn", "kettle", "hoarfrost"]

const DATA := {
	"ironmark": {
		"name": "Ironmark Union", "motto": "Heavy iron, steady stride.", "season": "summer",
		"paint": Color("#c9a227"), "trim": Color("#4a4438"), "legs": "biped", "head": "dome",
	},
	"stiltborn": {
		"name": "Stiltborn", "motto": "High above the mud.", "season": "spring",
		"paint": Color("#5b6450"), "trim": Color("#3a3d33"), "legs": "stilt", "head": "visor",
	},
	"kettle": {
		"name": "Kettle Clans", "motto": "Steam, copper and spite.", "season": "autumn",
		"paint": Color("#9a5a36"), "trim": Color("#5a4a2a"), "legs": "digi", "head": "periscope",
	},
	"hoarfrost": {
		"name": "Hoarfrost Pact", "motto": "The cold remembers.", "season": "winter",
		"paint": Color("#c8d0d4"), "trim": Color("#3e4a52"), "legs": "hexa", "head": "lamp",
	},
}

const SEASONS := ["winter", "spring", "summer", "autumn"]


static func get_data(id: String) -> Dictionary:
	return DATA[id]


## Random faction for the player, a different one for the enemy.
static func draw(rng: RandomNumberGenerator) -> Array:
	var a: String = IDS[rng.randi() % IDS.size()]
	var rest := IDS.filter(func(f): return f != a)
	return [a, rest[rng.randi() % rest.size()]]


## Season of each map quadrant: player's corner, enemy's corner, then the two neutral corners.
static func quadrant_seasons(player: String, enemy: String) -> Array:
	var ps: String = DATA[player].season
	var es: String = DATA[enemy].season
	var rest := SEASONS.filter(func(s): return s != ps and s != es)
	return [ps, es, rest[0], rest[1]]
