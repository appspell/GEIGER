"""Draws symbols.ttf: the few symbols the engine's built-in font lacks.

Browsers give Godot no system fonts, so without this they show as boxes.
Run: python3 godot/tools/make_symbol_font.py   (needs the fonttools package)
"""
import math
import pathlib

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

W = 1000


def glyph(*contours):
    pen = TTGlyphPen(None)
    for c in contours:
        pts = [(round(x), round(y)) for x, y in c]
        pen.moveTo(pts[0])
        for p in pts[1:]:
            pen.lineTo(p)
        pen.closePath()
    return pen.glyph()


def cross(cx=500, cy=350, r=300, t=48):
    a, b = r - t, r + t
    pts = [(-a, b), (0, 2 * t), (a, b), (b, a), (2 * t, 0), (b, -a), (a, -b), (0, -2 * t), (-a, -b), (-b, -a), (-2 * t, 0), (-b, a)]
    return glyph([(cx + x, cy + y) for x, y in pts])


def arc(r, a0, a1, n=16):
    return [(500 + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), 350 + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def radiation():
    blades = [arc(360, c + 30, c - 30) + arc(115, c - 30, c + 30) for c in (90, 210, 330)]
    return glyph(arc(70, 360, 0, 24)[:-1], *blades)


glyphs = {
    ".notdef": glyph(),
    "up": glyph([(150, 60), (500, 680), (850, 60)]),
    "down": glyph([(150, 640), (850, 640), (500, 20)]),
    "cross": cross(),
    "right": glyph([(80, 300), (80, 400), (600, 400), (600, 560), (920, 350), (600, 140), (600, 300)]),
    "radiation": radiation(),
}
fb = FontBuilder(W, isTTF=True)
fb.setupGlyphOrder(list(glyphs))
fb.setupCharacterMap({0x25B2: "up", 0x25BC: "down", 0x2715: "cross", 0x2192: "right", 0x2622: "radiation"})
fb.setupGlyf(glyphs)
fb.setupHorizontalMetrics({g: (W, 0) for g in glyphs})
fb.setupHorizontalHeader(ascent=800, descent=-200)
fb.setupNameTable({"familyName": "Geiger Symbols", "styleName": "Regular"})
fb.setupOS2(sTypoAscender=800, sTypoDescender=-200, usWinAscent=800, usWinDescent=200)
fb.setupPost()
out = pathlib.Path(__file__).parent.parent / "assets/fonts/symbols.ttf"
fb.save(out)
print("saved", out)
