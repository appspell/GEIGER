class_name SymbolFont
## Adds our own symbols (✕ ▲ ▼ → ☢) to the engine's built-in font. Browsers
## offer no system fonts to fall back on, so these would show as boxes there.


static func install() -> void:
	var base := ThemeDB.fallback_font
	if base.fallbacks.is_empty():
		base.fallbacks = [load("res://assets/fonts/symbols.ttf") as Font]
