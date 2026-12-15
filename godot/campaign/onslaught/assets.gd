extends RefCounted

const ROOT := "res://assets/onslaught/"

var manifest: Dictionary
var _tex := {}
var bullet_tex := {}
var title_font: FontFile
var ui_font: FontFile
var ui_bold: FontFile
var title_pixel := false
var title_base := 16


func _init() -> void:
	var f := FileAccess.open(ROOT + "manifest.json", FileAccess.READ)
	manifest = JSON.parse_string(f.get_as_text())
	ui_font = load(ROOT + "ui/PixelOperator8.ttf")
	ui_bold = load(ROOT + "ui/PixelOperator8-Bold.ttf")
	for font in [ui_font, ui_bold]:
		font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		font.hinting = TextServer.HINTING_NONE
	if FileAccess.file_exists(ROOT + "ui/font/title_font.json"):
		title_font = _pixel_font(ROOT + "ui/font/title_font_lit.png", ROOT + "ui/font/title_font.json")
		title_pixel = true
	else:
		title_font = load(ROOT + "ui/MedievalSharp-Regular.ttf")
		title_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_build_bullets()


# Builds a bitmap FontFile from the hand-drawn title atlas, re-packing each glyph with a baked
# 1px black outline so tinting colours the letter but leaves the outline dark.
func _pixel_font(png: String, meta_path: String) -> FontFile:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
	var src := Image.new()
	src.load_png_from_buffer(FileAccess.get_file_as_bytes(png))
	src.convert(Image.FORMAT_RGBA8)
	var glyphs: Dictionary = meta.glyphs
	var cols := 16
	var cell := Vector2i(0, 0)
	for ch in glyphs:
		cell.x = maxi(cell.x, int(glyphs[ch].w) + 4)
		cell.y = maxi(cell.y, int(glyphs[ch].h) + 4)
	var rows := int(ceil(glyphs.size() / float(cols)))
	var atlas := Image.create(cols * cell.x, rows * cell.y, false, Image.FORMAT_RGBA8)
	var fs: int = int(meta.line_height)
	title_base = fs
	var size := Vector2i(fs, 0)
	var f := FontFile.new()
	f.fixed_size = fs
	f.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.set_cache_ascent(0, fs, float(meta.ascent) + 1.0)
	f.set_cache_descent(0, fs, float(meta.descent) + 1.0)
	var i := 0
	for ch in glyphs:
		var g: Dictionary = glyphs[ch]
		var w := int(g.w)
		var h := int(g.h)
		var at := Vector2i((i % cols) * cell.x + 1, (i / cols) * cell.y + 1)
		for y in h:
			for x in w:
				var p := src.get_pixel(int(g.x) + x, int(g.y) + y)
				if p.a > 0.5:
					for dy in range(-1, 2):
						for dx in range(-1, 2):
							var q := at + Vector2i(x + 1 + dx, y + 1 + dy)
							if atlas.get_pixelv(q).a < 0.5:
								atlas.set_pixelv(q, Color(0.02, 0.01, 0.01, 1.0))
		for y in h:
			for x in w:
				var p := src.get_pixel(int(g.x) + x, int(g.y) + y)
				if p.a > 0.5:
					atlas.set_pixelv(at + Vector2i(x + 1, y + 1), p)
		var cp: int = String(ch).unicode_at(0)
		f.set_glyph_advance(0, fs, cp, Vector2(float(g.advance), 0.0))
		f.set_glyph_offset(0, size, cp, Vector2(float(g.ox) - 1.0, float(g.oy) - float(meta.ascent) - 1.0))
		f.set_glyph_size(0, size, cp, Vector2(w + 2, h + 2))
		f.set_glyph_uv_rect(0, size, cp, Rect2(at, Vector2(w + 2, h + 2)))
		f.set_glyph_texture_idx(0, size, cp, 0)
		i += 1
	f.set_texture_image(0, size, 0, atlas)
	f.set_glyph_advance(0, fs, 32, Vector2(float(meta.space), 0.0))
	for pair in meta.get("kerning", {}):
		var p := String(pair)
		f.set_kerning(0, fs, Vector2i(p.unicode_at(0), p.unicode_at(1)), Vector2(float(meta.kerning[pair]), 0.0))
	return f


# Maps a nominal point size onto a whole-number multiple of the pixel title face.
func title_size(size: int) -> int:
	if not title_pixel:
		return size
	return title_base * maxi(1, roundi(size / 18.0))


func tex(rel: String) -> Texture2D:
	if not _tex.has(rel):
		_tex[rel] = load(ROOT + rel)
	return _tex[rel]


func has_tex(rel: String) -> bool:
	return _tex.has(rel)


func actor(id: String) -> Dictionary:
	return manifest.actors[id]


func fx(id: String) -> Dictionary:
	return manifest.fx[id]


func icon(key: String) -> Texture2D:
	return tex(manifest.ui[key])


func backgrounds(region_id: String) -> Array:
	return manifest.backgrounds[region_id]


func has_music(key: String) -> bool:
	return manifest.music.has(key) and ResourceLoader.exists(ROOT + manifest.music[key])


func music_path(key: String) -> String:
	return ROOT + manifest.music[key]


func sfx_path(key: String) -> String:
	if manifest.sfx.has(key):
		return ROOT + manifest.sfx[key]
	return ROOT + "sfx/%s.wav" % key


func has_sfx(key: String) -> bool:
	return manifest.sfx.has(key) or ResourceLoader.exists(ROOT + "sfx/%s.wav" % key)


func _radial(size: int, falloff: float) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := (size - 1) / 2.0
	for y in size:
		for x in size:
			var d := Vector2(x - c, y - c).length() / c
			var a := 0.0
			if d < 1.0:
				a = pow(1.0 - d, falloff)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


func _shape(w: int, h: int, kind: String) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			img.set_pixel(x, y, _pixel(kind, x, y, w, h))
	return ImageTexture.create_from_image(img)


func _soft(d: float, core: float, edge: float) -> Color:
	if d > 1.0:
		return Color(0, 0, 0, 0)
	if d < core:
		return Color(1, 1, 1, 1)
	return Color(1, 1, 1, clampf((1.0 - d) * edge, 0.0, 1.0))


func _pixel(kind: String, x: int, y: int, w: int, h: int) -> Color:
	var cx := (w - 1) / 2.0
	var cy := (h - 1) / 2.0
	var p := Vector2((x - cx) / cx, (y - cy) / cy)
	match kind:
		"orb":
			return _soft(p.length(), 0.55, 4.0)
		"big":
			return _soft(p.length(), 0.6, 3.0)
		"rice":
			return _soft(p.length(), 0.55, 3.0)
		"star":
			var q := Vector2(x - cx, y - cy)
			var r := cx * (0.55 + 0.45 * absf(cos(q.angle() * 2.5)))
			return _soft(q.length() / r, 0.5, 3.0)
		"fire":
			var f := Vector2((x - w * 0.6) / (w * 0.4), (y - cy) / cy)
			if f.x < 0.0:
				f.x *= 0.55
			return _soft(f.length(), 0.5, 3.0)
	return Color(0, 0, 0, 0)


func _build_bullets() -> void:
	bullet_tex.glow = _radial(64, 2.2)
	bullet_tex.orb = _shape(16, 16, "orb")
	bullet_tex.big = _shape(32, 32, "big")
	bullet_tex.rice = _shape(20, 10, "rice")
	bullet_tex.star = _shape(20, 20, "star")
	bullet_tex.fire = _shape(22, 14, "fire")
	bullet_tex.spark = _radial(8, 1.0)
	for key in ["arrow_soldier", "arrow_elf", "arrow_bone", "arrow_demon", "cannonball", "spear"]:
		bullet_tex[key] = tex(manifest.fx[key].path)
	for key in ["rock", "boulder", "axe", "bone", "spore", "glob", "blood", "lava", "ice"]:
		bullet_tex[key] = tex("fx/proj_%s.png" % key)
