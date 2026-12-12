extends SceneTree
## Offline lossless atlas extraction; never invents pixels or procedural detail.
## Sources are AI-generated raster sheets. Output: 256px tiles with import mipmaps.
const SETS := {
	"building": ["brick", "corrugated", "concrete", "wood"],
	"surface": ["paint", "steel", "rubber", "bark"],
	"terrain": ["grass", "leaves", "snow", "rock"],
}
const MAPS := ["albedo", "height", "normal", "roughness"]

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
				var tile := src.get_region(Rect2i(x0, y0, x1 - x0, y1 - y0))
				tile.resize(256, 256, Image.INTERPOLATE_LANCZOS)
				var path := "res://assets/textures/%s_%s.png" % [SETS[sheet][col], MAPS[row]]
				assert(tile.save_png(path) == OK)
	print("Extracted 48 authored texture maps (256px each).")
	quit()
