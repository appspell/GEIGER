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


## All four factions shuffled over the four sides; side 0 is the player.
static func draw(rng: RandomNumberGenerator) -> Array:
	var ids: Array = IDS.duplicate()
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = ids[i]
		ids[i] = ids[j]
		ids[j] = t
	return ids


## Season of each map corner in the order the shaders use: bottom-left (side 0),
## top-right (side 2), top-left (side 1), bottom-right (side 3).
static func quadrant_seasons(factions: Array) -> Array:
	return [DATA[factions[0]].season, DATA[factions[2]].season, DATA[factions[1]].season, DATA[factions[3]].season]
