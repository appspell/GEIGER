extends SceneTree
## Offline atlas extraction/resizing; never invents surface detail.
## Sources are AI-generated raster sheets. Output: 256px tiles with import mipmaps.
const SETS := {
	"building": ["brick", "corrugated", "concrete", "wood"],
	"surface": ["paint", "steel", "rubber", "bark"],
	"terrain": ["grass", "leaves", "snow", "rock"],
}
const MAPS := ["albedo", "height", "normal", "roughness"]
const GUTTER := 2 # Exclude generated sheet boundaries / neighbouring map pixels.

func _init() -> void:
	for sheet in SETS:
		var src := Image.load_from_file("res://assets/textures/generated/%s_atlas.png" % sheet)
		assert(src != null and not src.is_empty())
		for col in 4:
			for row in 4:
				var x0 := roundi(src.get_width() * col / 4.0)
				var y0 := roundi(src.get_height() * row / 4.0)
				var x1 := roundi(src.get_width() * (col + 1) / 4.0)
				var y1 := roundi(src.get_height() * (row + 1) / 4.0)
				var tile := src.get_region(Rect2i(x0 + GUTTER, y0 + GUTTER, x1 - x0 - GUTTER * 2, y1 - y0 - GUTTER * 2))
				tile.resize(256, 256, Image.INTERPOLATE_LANCZOS)
				var path := "res://assets/textures/%s_%s.png" % [SETS[sheet][col], MAPS[row]]
				assert(tile.save_png(path) == OK)
	for faction in ["ironmark", "hoarfrost", "stiltborn", "kettle"]:
		var src := Image.load_from_file("res://assets/textures/generated/%s_atlas.png" % faction)
		assert(src != null and not src.is_empty())
		var maps := ["albedo", "normal", "height", "roughness"]
		for i in 4:
			var col := i % 2
			var row := i / 2
			var x0 := roundi(src.get_width() * col / 2.0)
			var y0 := roundi(src.get_height() * row / 2.0)
			var x1 := roundi(src.get_width() * (col + 1) / 2.0)
			var y1 := roundi(src.get_height() * (row + 1) / 2.0)
			var tile := src.get_region(Rect2i(x0 + GUTTER, y0 + GUTTER, x1 - x0 - GUTTER * 2, y1 - y0 - GUTTER * 2))
			tile.resize(512, 512, Image.INTERPOLATE_LANCZOS)
			assert(tile.save_png("res://assets/textures/%s_%s.png" % [faction, maps[i]]) == OK)
	print("Extracted 48 shared 256px maps and 16 faction 512px maps.")
	quit()
