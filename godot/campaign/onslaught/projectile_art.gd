extends RefCounted

# Hand-authored 1x pixel-art enemy projectiles, drawn at SCALE. Every sprite faces +x.
# Keys: o outline, d dark, m mid, l light, w core; horn adds g/a gold roots, arrow adds f/s, spear adds s.
const SCALE := 2.0

const GRIDS := {
	"ford_barb": [
		".......oo.....",
		"......olmoo...",
		"ooooooowllloo.",
		"odmlllmwwwwlmo",
		"ooooooowllloo.",
		"......odmoo...",
		".......oo.....",
	],
	"slag": [
		"...oooo..",
		"..olwwmo.",
		".olldmllo",
		"olmdlmwmo",
		"ommlwmdmo",
		"odlwmdmdo",
		".omddmdo.",
		"..oomdo..",
		"....oo...",
	],
	"fen_flame": [
		"..o......",
		"..oo..o..",
		"..omo.o..",
		".omloomo.",
		"oolmlmmo.",
		"omlwlwlmo",
		"odlwwwlmo",
		".omlwlmo.",
		"..odmdo..",
		"...ooo...",
	],
	"fen_lamp": [
		"...ooo...",
		"..oo.oo..",
		".ooooooo.",
		"odmlwlmdo",
		".odmmldo.",
		".olmwllo.",
		".olwwllo.",
		".odlmldo.",
		"oomlllmoo",
		"..ooodo..",
		"....oo...",
	],
	"quay_hook": [
		"....ooo....",
		"...olwlo...",
		"....olo....",
		".oo.olo.oo.",
		".omolwlomo.",
		"..olmwmlo..",
		"oo.olwlo.oo",
		"oloolmoollo",
		"omllmlllmmo",
		".oodmmmdoo.",
		"...ooooo...",
	],
	"quay_wave": [
		"....oooo..",
		"..oolwwlo.",
		".olwwllmmo",
		"olwlmooooo",
		"omwlo..oo.",
		"odllmoomo.",
		".omllllo..",
		"..ooooo...",
	],
	"tithe_blade": [
		".....o.......",
		"....olo.oo...",
		".oooowoolloo.",
		"olmmmlmrwwrlo",
		".oooodooddoo.",
		"....omo.oo...",
		".....o.......",
	],
	"tithe_seal": [
		"....o....",
		"...oro...",
		"..olwlo..",
		".olr.rlo.",
		"orw...wro",
		".olr.rlo.",
		"..olwlo..",
		"...oro...",
		"....o....",
	],
	"rice": [
		"..oooooo...",
		".ommmllloo.",
		"ommllwwwwlo",
		".ommmllloo.",
		"..oooooo...",
	],
	"star": [
		"....o....",
		"...olo...",
		"...omo...",
		".oomlmoo.",
		"olmlwlmlo",
		".oomlmoo.",
		"...omo...",
		"...olo...",
		"....o....",
	],
	"fire": [
		"......oooo..",
		"..oooddmmmo.",
		"oodddmmllllo",
		".oddmmlwwwlo",
		"oodddmmllllo",
		"..oooddmmmo.",
		"......oooo..",
	],
	"horn": [
		"............oo",
		"..........oolo",
		".ooo.....olmdo",
		"ogaaoooollmdo.",
		"ogaammmlllddo.",
		".ogaadddddoo..",
		"..ooooooooo...",
	],
	"arrow": [
		".oo.......oo....",
		"offoooooooomlo..",
		"offssssssssmllwo",
		"offoooooooomlo..",
		".oo.......oo....",
	],
	"spear": [
		"...............ooo....",
		"oooooooooooooooldlooo.",
		"odssssssssssssomllllwo",
		"oooooooooooooooddmooo.",
		"...............ooo....",
	],
	"arcane": [
		"....o....",
		"...omo...",
		"..omlmo..",
		".omlwlmo.",
		"omlwwwlmo",
		".omlwlmo.",
		"..omlmo..",
		"...omo...",
		"....o....",
	],
	"spectral": [
		"......oooo..",
		".o.ooodmmmo.",
		"ododdmmllolo",
		".oddmmllwllo",
		"ododdmmllolo",
		".o.ooodmmmo.",
		"......oooo..",
	],
	"rock": [
		"...oooo..",
		"..orrlmo.",
		".orllmmdo",
		"orlmmlmdo",
		"olmmdmddo",
		"ommdmddo.",
		".oddddo..",
		"..oooo...",
	],
}

const FIXED := {
	"ford_barb": {"o": Color("#210e1b"), "d": Color("#803225"), "m": Color("#e36921"), "l": Color("#ffb653"), "w": Color("#fff2cb")},
	"slag": {"o": Color("#210e1b"), "d": Color("#803225"), "m": Color("#e36921"), "l": Color("#ffb653"), "w": Color("#fff2cb")},
	"fen_flame": {"o": Color("#071727"), "d": Color("#097078"), "m": Color("#12d5a3"), "l": Color("#96ffda"), "w": Color("#f6fff1")},
	"fen_lamp": {"o": Color("#071727"), "d": Color("#097078"), "m": Color("#12d5a3"), "l": Color("#96ffda"), "w": Color("#f6fff1")},
	"quay_hook": {"o": Color("#0b102f"), "d": Color("#3048af"), "m": Color("#478bff"), "l": Color("#87dcff"), "w": Color("#ffffff")},
	"quay_wave": {"o": Color("#0b102f"), "d": Color("#3048af"), "m": Color("#478bff"), "l": Color("#87dcff"), "w": Color("#ffffff")},
	"tithe_blade": {"o": Color("#330b24"), "d": Color("#8f1533"), "m": Color("#e73538"), "l": Color("#ffc44d"), "w": Color("#fff5ba"), "r": Color("#ff4259")},
	"tithe_seal": {"o": Color("#330b24"), "d": Color("#8f1533"), "m": Color("#e73538"), "l": Color("#ffc44d"), "w": Color("#fff5ba"), "r": Color("#ff4259")},
	"fire": {"o": Color(0.22, 0.04, 0.02), "d": Color(0.78, 0.12, 0.04), "m": Color(1.0, 0.45, 0.06),
		"l": Color(1.0, 0.82, 0.25), "w": Color(1.0, 1.0, 0.82)},
	"horn": {"o": Color(0.1, 0.06, 0.04), "g": Color(0.62, 0.34, 0.06), "a": Color(0.98, 0.7, 0.18),
		"d": Color(0.7, 0.62, 0.46), "m": Color(0.9, 0.85, 0.7), "l": Color(1.0, 0.98, 0.9)},
	"arrow": {"o": Color(0.07, 0.05, 0.04), "f": Color(0.86, 0.22, 0.14), "s": Color(0.62, 0.4, 0.2),
		"m": Color(0.66, 0.7, 0.76), "l": Color(0.92, 0.95, 1.0), "w": Color(1, 1, 1)},
	"arcane": {"o": Color(0.1, 0.02, 0.16), "m": Color(0.7, 0.24, 0.95), "l": Color(0.96, 0.66, 1.0),
		"w": Color(1, 1, 1)},
	"spear": {"o": Color(0.06, 0.05, 0.05), "s": Color(0.58, 0.38, 0.2), "d": Color(0.38, 0.42, 0.5),
		"m": Color(0.7, 0.75, 0.82), "l": Color(0.9, 0.94, 1.0), "w": Color(1, 1, 1)},
	"spectral": {"o": Color(0.03, 0.09, 0.11), "d": Color(0.16, 0.5, 0.52), "m": Color(0.42, 0.88, 0.8),
		"l": Color(0.82, 1.0, 0.95), "w": Color(1, 1, 1)},
	"rock": {"o": Color(0.05, 0.035, 0.03), "r": Color(1.0, 0.86, 0.6), "l": Color(0.84, 0.72, 0.56),
		"m": Color(0.6, 0.51, 0.42), "d": Color(0.37, 0.3, 0.26)},
}

# Physical shapes face their flight; mirrored kinds flip vertically when flying left so curves stay upright.
const FACES := {"ford_barb": true, "tithe_blade": true, "quay_wave": true, "rice": true, "fire": true, "horn": true, "arrow": true, "spear": true, "spectral": true}
const MIRROR := {"horn": true}
const SPINS := {"slag": 6.0, "tithe_seal": 2.5, "star": 5.0, "big": 0.9, "arcane": 2.5}
const MAGIC := {"orb": true, "big": true, "rice": true, "star": true, "fire": true, "arcane": true, "spectral": true}

static var _cache := {}


static func has(kind: String) -> bool:
	return GRIDS.has(kind) or kind == "orb" or kind == "big"


static func tex(kind: String, tint: Color) -> Texture2D:
	var fixed := FIXED.has(kind)
	var key := kind if fixed else "%s:%d" % [kind, tint.to_rgba32()]
	var t: Texture2D = _cache.get(key)
	if t == null:
		var pal: Dictionary = FIXED[kind] if fixed else _tint_palette(tint)
		var img := _round(4, false, pal) if kind == "orb" else (_round(8, true, pal) if kind == "big" else _grid(GRIDS[kind], pal))
		t = ImageTexture.create_from_image(img)
		_cache[key] = t
	return t


static func _tint_palette(c: Color) -> Dictionary:
	return {"o": c.darkened(0.82), "d": c.darkened(0.42), "m": c, "l": c.lerp(Color.WHITE, 0.55), "w": Color(1, 1, 1)}


static func _grid(rows: Array, pal: Dictionary) -> Image:
	var img := Image.create_empty(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if ch != ".":
				img.set_pixel(x, y, pal[ch])
	return img


# Round sprites: hard-edged rings, no soft falloff. "big" carries a cross rune so its slow spin reads.
static func _round(r: int, rune: bool, pal: Dictionary) -> Image:
	var n := r * 2
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var q := Vector2(x + 0.5 - r, y + 0.5 - r)
			var d := q.length()
			if d > r:
				continue
			var c: Color
			if d > r - 1.0:
				c = pal.o
			elif not rune:
				c = pal.w if (q + Vector2(0.8, 0.8)).length() < 1.3 else (pal.l if d < r - 2.0 else pal.m)
			elif d > r - 2.0:
				c = pal.l
			elif d > r - 3.6:
				c = pal.m
			elif absf(q.x) < 1.0 or absf(q.y) < 1.0:
				c = pal.w
			else:
				c = pal.d
			img.set_pixel(x, y, c)
	return img
