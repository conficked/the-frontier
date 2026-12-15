extends Node2D

# Hunter's Art visuals. Everything is drawn on a 2-unit cell grid, matching the hunters' 2x sprite pixels.
const P := 2.0
const EARTH := [Color(0.5, 0.36, 0.22), Color(0.62, 0.48, 0.3), Color(0.36, 0.26, 0.17)]
const OAK_SPECTRE := Color(1.0, 0.68, 0.32)
const OAK_RIM := Color(1.0, 0.93, 0.7)
const OAK_HEARTWOOD := Color(0.72, 0.36, 0.1)
const OAK_HEAD_UP := 104.0
const OAK_BURY := 18.0
const OAK_SMEAR := 0.14
const OAK_TEETH_FIELD := 14
const OAK_TEETH_FOES := 8
const GHOST_SHADER := """
shader_type canvas_item;
uniform vec4 tint : source_color;
uniform float fade = 0.0;
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	ivec2 px = ivec2(floor(UV / TEXTURE_PIXEL_SIZE));
	if (t.a < 0.5 || (fade > 0.45 && (px.x + px.y) % 2 == 0) || (fade > 0.75 && px.y % 2 == 0)) {
		discard;
	}
	float lum = dot(t.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(tint.rgb, vec3(1.0), lum * 0.35), tint.a);
}
"""
const SPRITES := {
	"shield": [
		".oooooooooo.",
		"ohhhhhhhhhho",
		"ohffffffffeo",
		"ohfffbbfffeo",
		"ohfffbbfffeo",
		"ohfbbbbbbfeo",
		"ohfffbbfffeo",
		"ohfffbbfffeo",
		"ohfffbbfffeo",
		"ohffffffffeo",
		"ohffffffffeo",
		"ohffffffffeo",
		"ohffffffffeo",
		"ohffffffffeo",
		".ohfffffffo.",
		".ohffffffeo.",
		"..ohffffeo..",
		"...ohffeo...",
		"....oheo....",
		".....oo.....",
	],
	"pike": [
		"..................hw....",
		"y..............c.hhhww..",
		"ysssssssssssssscsshhhwwW",
		"y..............c.hhhww..",
		"..................hw....",
	],
	"star": [
		"...........w..",
		"ff........wWw.",
		"lllllllllwWWWw",
		"ff........wWw.",
		"...........w..",
	],
	"comet": [
		".ooo.",
		"oyyWo",
		"oyWWW",
		"oyyWo",
		".ooo.",
	],
	"sword": [
		"..ooo..",
		".oyYyo.",
		"..oyo..",
		"...g...",
		"...g...",
		"...g...",
		"oyyyyyo",
		"yYYYYYy",
		".ohWho.",
		".ohWho.",
		".ohWho.",
		".ohWho.",
		".ohWho.",
		".ohWho.",
		".ohWho.",
		".ohWho.",
		".ohWho.",
		".ohWho.",
		"..hWh..",
		"..hWh..",
		"...W...",
	],
	"soul": [
		".ww..",
		"wWWw.",
		"wWWWw",
		".wWw.",
		"..ww.",
		"...w.",
		"..w..",
	],
}
const PALETTES := {
	"shield": {"o": Color(0.78, 0.92, 1.0, 0.95), "h": Color(0.92, 0.98, 1.0, 0.8), "f": Color(0.42, 0.62, 1.0, 0.4),
		"e": Color(0.3, 0.44, 0.85, 0.55), "b": Color(0.85, 0.95, 1.0, 0.75)},
	"pike": {"y": Color(1.0, 0.82, 0.3), "s": Color(0.86, 0.6, 0.22), "c": Color(1.0, 0.95, 0.6), "h": Color(1.0, 0.86, 0.4),
		"w": Color(1.0, 0.97, 0.78), "W": Color(1, 1, 1)},
	"star": {"f": Color(0.2, 0.7, 0.4), "l": Color(0.45, 0.95, 0.6), "w": Color(0.7, 1.0, 0.8), "W": Color(1, 1, 1)},
	"comet": {"o": Color(1.0, 0.42, 0.12), "y": Color(1.0, 0.78, 0.3), "W": Color(1.0, 1.0, 0.85)},
	"soul": {"w": Color(0.78, 0.86, 1.0, 0.7), "W": Color(1, 1, 1, 0.95)},
	"sword": {"o": Color(0.72, 0.48, 0.12, 0.9), "y": Color(1.0, 0.82, 0.3, 0.9), "Y": Color(1.0, 0.95, 0.62, 0.95),
		"g": Color(0.66, 0.42, 0.12, 0.85), "h": Color(1.0, 0.9, 0.55, 0.55), "W": Color(1, 1, 0.92, 0.9)},
}

static var _textures := {}
static var _cell_cache := {}
static var _ghost_shader: Shader

var world
var items: Array[Dictionary] = []
var bits: Array[Dictionary] = []
var ghosts: Array[Dictionary] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


static func tex(id: String) -> Texture2D:
	if not _textures.has(id):
		var rows: Array = SPRITES[id]
		var w := 0
		for r in rows:
			w = maxi(w, String(r).length())
		var img := Image.create_empty(w, rows.size(), false, Image.FORMAT_RGBA8)
		for c in cells(id):
			img.set_pixelv(c[0], c[1])
		_textures[id] = ImageTexture.create_from_image(img)
	return _textures[id]


static func cells(id: String) -> Array:
	if not _cell_cache.has(id):
		var out: Array = []
		var pal: Dictionary = PALETTES[id]
		var rows: Array = SPRITES[id]
		for y in rows.size():
			var row: String = rows[y]
			for x in row.length():
				if row[x] != ".":
					out.append([Vector2i(x, y), pal[row[x]]])
		_cell_cache[id] = out
	return _cell_cache[id]


# Fades step through four levels instead of a smooth ramp.
static func _q(a: float) -> float:
	return clampf(ceilf(a * 4.0) / 4.0, 0.0, 1.0)


func _snap(p: Vector2) -> Vector2:
	return (p / P).floor() * P


func _cell(p: Vector2, c: Color, n := 1) -> void:
	draw_rect(Rect2(_snap(p), Vector2(P * n, P * n)), c)


func _ground(p: Vector2, depth := 300.0) -> Vector2:
	var hit: Dictionary = world._ray(p, p + Vector2(0, depth))
	return hit.position if not hit.is_empty() else Vector2(NAN, NAN)


func _bit(pos: Vector2, vel: Vector2, col: Color, col2: Color, life: float, g := 0.0, n := 1, flicker := false) -> void:
	if bits.size() >= 700:
		return
	bits.append({"pos": pos, "vel": vel, "col": col, "col2": col2, "life": life, "age": 0.0, "g": g, "n": n,
		"flicker": flicker, "seed": randi() % 4})


func clear() -> void:
	items.clear()
	bits.clear()
	for g in ghosts:
		if is_instance_valid(g.node):
			g.node.queue_free()
	ghosts.clear()


func step(delta: float) -> void:
	var i := items.size() - 1
	while i >= 0:
		var it: Dictionary = items[i]
		it.age += delta
		match String(it.type):
			"shield":
				it.hit = maxf(0.0, it.hit - delta)
				if not is_instance_valid(it.h) or it.h.dead:
					it.age = it.life
			"bastion":
				if not is_instance_valid(it.h) or it.h.dead:
					it.age = it.life
			"sword":
				var sm = it.m
				if not it.struck and is_instance_valid(sm) and sm.alive:
					it.at = sm.global_position
				if not it.struck and it.age >= it.land:
					it.struck = true
					twinkle(it.at, 5, Color(1, 0.85, 0.4), 0.3)
					for k in 8:
						_bit(it.at, Vector2.from_angle(randf_range(PI, TAU)) * randf_range(90.0, 220.0), Color(1, 0.95, 0.7),
							Color(0.85, 0.55, 0.15), randf_range(0.3, 0.5), 500.0)
			"shard":
				it.vel.y += 700.0 * delta
				it.pos += it.vel * delta
			"pike":
				it.flare = maxf(0.0, it.flare - delta)
			"rise":
				it.pos.y -= 1500.0 * delta
				if it.pos.y <= it.top:
					twinkle(Vector2(it.pos.x, it.top), 5, it.col, 0.4)
					it.age = it.life
			"cross":
				var m = it.m
				if is_instance_valid(m) and m.alive:
					it.at = m.global_position
				if not it.popped and it.age >= it.det:
					it.popped = true
					for ang in it.angs:
						var d := Vector2.from_angle(ang)
						for k in 5:
							_bit(it.at + d * randf_range(-20.0, 20.0), d.orthogonal() * randf_range(-120.0, 120.0) + Vector2(0, -60),
								Color(1, 0.25, 0.3), Color(0.45, 0.02, 0.08), randf_range(0.3, 0.55), 520.0)
			"fissure":
				_grow_fissure(it)
				it.flare = maxf(0.0, float(it.get("flare", 0.0)) - delta)
			"oak_axe":
				_step_oak_axe(it)
			"tooth":
				if not it.burst and it.age >= 0.0:
					it.burst = true
					_tooth_burst(it)
			"vortex":
				if is_instance_valid(it.h):
					it.pos = it.h.core_position()
			"column":
				if not it.lit and it.age >= 0.0:
					it.lit = true
					embers(Vector2(it.x, it.base - 4.0), 3 + int(it.half) * 2, 6.0 + it.half * P)
			"soul":
				it.pos.y -= 55.0 * delta
				it.pos.x = it.x + sin(it.age * 5.0 + it.ph) * 5.0
		if it.age >= it.life:
			items.remove_at(i)
		i -= 1
	i = bits.size() - 1
	while i >= 0:
		var b: Dictionary = bits[i]
		b.age += delta
		if b.age >= b.life:
			bits.remove_at(i)
		else:
			b.vel.y += b.g * delta
			b.pos += b.vel * delta
		i -= 1
	i = ghosts.size() - 1
	while i >= 0:
		var g: Dictionary = ghosts[i]
		g.age += delta
		var t: float = g.age / g.life
		if t >= 1.0 or not is_instance_valid(g.node):
			if is_instance_valid(g.node):
				g.node.queue_free()
			ghosts.remove_at(i)
		else:
			g.mat.set_shader_parameter("fade", t)
			g.mat.set_shader_parameter("tint", Color(g.col, g.a * _q(1.0 - t)))
		i -= 1
	queue_redraw()


func shield(h, life := 1.8) -> void:
	items.append({"type": "shield", "h": h, "age": 0.0, "life": life, "cracks": [], "tips": [], "hit": 0.0})
	var c := _shield_center(h)
	for k in 12:
		var from := c + Vector2.from_angle(randf() * TAU) * randf_range(40.0, 70.0)
		_bit(from, (c - from) / 0.2, Color(0.8, 0.92, 1.0), Color(0.5, 0.7, 1.0), 0.2)


func _shield_center(h) -> Vector2:
	return h.core_position() + Vector2(h.facing * 26.0, 6.0)


func shield_hit(n: int) -> void:
	for it in items:
		if it.type != "shield":
			continue
		it.hit = 0.08
		var all := cells("shield")
		var cracks: Array = it.cracks
		var tips: Array = it.tips
		for k in mini(n, 4):
			if cracks.size() >= 80:
				return
			if tips.is_empty() or randf() < 0.2:
				var start: Vector2i = all[randi() % all.size()][0]
				tips.append(start)
				cracks.append(start)
				continue
			var ti := randi() % tips.size()
			var cur: Vector2i = tips[ti]
			var dirs := [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(1, -1), Vector2i(-1, -1)]
			var nxt: Vector2i = cur + dirs[randi() % dirs.size()]
			var rows: Array = SPRITES.shield
			if nxt.y >= 0 and nxt.y < rows.size() and nxt.x >= 0 and nxt.x < String(rows[nxt.y]).length() and String(rows[nxt.y])[nxt.x] != ".":
				tips[ti] = nxt
				cracks.append(nxt)
		return


func bastion(h, radius: float, life: float) -> void:
	items.append({"type": "bastion", "h": h, "r": radius, "age": 0.0, "life": life})


func reckoning(c: Vector2, radius: float) -> void:
	items.append({"type": "reckoning", "pos": c, "r": radius, "age": 0.0, "life": 0.55})
	for k in 24:
		var d := Vector2.from_angle(TAU * k / 24.0 + randf_range(-0.08, 0.08))
		_bit(c + d * 20.0, d * randf_range(260.0, 460.0), Color(0.92, 0.97, 1.0), Color(0.3, 0.45, 0.95), randf_range(0.35, 0.55), 0.0, 2)


func spectral_sword(m, land: float) -> void:
	items.append({"type": "sword", "m": m, "at": m.global_position, "age": 0.0, "land": land, "life": land + 0.35, "struck": false})


func fracture(h) -> void:
	for i in range(items.size() - 1, -1, -1):
		var it: Dictionary = items[i]
		if it.type == "bastion":
			var bc: Vector2 = it.h.core_position() if is_instance_valid(it.h) else Vector2.ZERO
			items.remove_at(i)
			if is_instance_valid(it.h):
				for k in 20:
					var d := Vector2.from_angle(TAU * k / 20.0)
					_bit(bc + d * it.r, d * randf_range(120.0, 240.0), Color(0.85, 0.93, 1.0), Color(0.3, 0.45, 0.95), randf_range(0.3, 0.5), 200.0, 2)
			continue
		if it.type != "shield":
			continue
		items.remove_at(i)
		var rows: int = SPRITES.shield.size()
		var w: int = String(SPRITES.shield[0]).length()
		var flip: bool = h.facing < 0.0
		var center := _snap(_shield_center(h))
		var origin := center - Vector2(w, rows) * P * 0.5
		var cracked := {}
		for c in it.cracks:
			cracked[c] = true
		var groups := {}
		for c in cells("shield"):
			var cell: Vector2i = c[0]
			var x: int = (w - 1 - cell.x) if flip else cell.x
			var key := Vector2i(floori(x / 4.0), floori(cell.y / 4.0))
			var col: Color = c[1]
			if cracked.has(cell):
				col = Color(0.95, 1.0, 1.0, 0.95)
			if not groups.has(key):
				groups[key] = []
			groups[key].append([Vector2(x - key.x * 4, cell.y - key.y * 4), col])
		for key in groups:
			var pos: Vector2 = origin + Vector2(key) * 4.0 * P
			var push: Vector2 = (pos + Vector2(4, 4) * P - center) * 2.5
			items.append({"type": "shard", "pos": pos, "cells": groups[key], "age": 0.0, "life": randf_range(0.45, 0.8),
				"vel": Vector2(h.facing * randf_range(140.0, 380.0), randf_range(-240.0, 20.0)) + push})
		for k in 10:
			_bit(center, Vector2.from_angle(randf() * TAU) * randf_range(80.0, 200.0), Color(0.95, 1.0, 1.0), Color(0.4, 0.55, 1.0), 0.3)
		return


func afterimage(h, at: Vector2, col: Color, life: float, a := 0.75) -> void:
	if _ghost_shader == null:
		_ghost_shader = Shader.new()
		_ghost_shader.code = GHOST_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _ghost_shader
	mat.set_shader_parameter("tint", Color(col, a))
	var g := Sprite2D.new()
	g.texture = h.sprite.texture
	g.flip_h = h.sprite.flip_h
	g.scale = h.sprite.scale
	g.material = mat
	add_child(g)
	g.global_position = at + (h.sprite.global_position - h.global_position)
	ghosts.append({"node": g, "mat": mat, "age": 0.0, "life": life, "col": col, "a": a})


func shards_at(pos: Vector2, dir: float, n: int) -> void:
	for k in n:
		_bit(pos, Vector2(dir * randf_range(60.0, 260.0), randf_range(-220.0, 60.0)), Color(0.85, 0.95, 1.0), Color(0.35, 0.5, 0.95),
			randf_range(0.3, 0.55), 600.0, randi_range(1, 2))


func pike_embed(pos: Vector2, ang: float) -> void:
	items.append({"type": "pike", "pos": pos, "ang": ang, "age": 0.0, "life": 1.7, "flare": 0.0, "seed": randf() * 0.6})
	for k in 5:
		_bit(pos + Vector2(randf_range(-4.0, 4.0), -2.0), Vector2(randf_range(-90.0, 90.0), randf_range(-200.0, -90.0)),
			Color(0.55, 0.42, 0.28), Color(0.3, 0.22, 0.15), randf_range(0.35, 0.6), 700.0)


func flare_pikes() -> void:
	for it in items:
		if it.type == "pike":
			it.flare = 0.3


func heaven_pike(h) -> void:
	items.append({"type": "rise", "pos": h.core_position(), "top": world.view_rect.position.y + 14.0, "col": Color(1, 0.85, 0.45),
		"age": 0.0, "life": 1.0, "trail": h.core_position(), "look": "pike"})


func glint(h) -> void:
	items.append({"type": "glint", "h": h, "age": 0.0, "life": 0.24})


func dash(a: Vector2, b: Vector2, col: Color) -> void:
	items.append({"type": "dash", "a": a, "b": b, "col": col, "age": 0.0, "life": 0.5})


func cross(m, det: float) -> void:
	var a := randf_range(0.5, 1.0)
	items.append({"type": "cross", "m": m, "at": m.global_position, "det": det, "age": 0.0, "life": det + 0.45,
		"angs": [a, a + PI * 0.5 + randf_range(-0.3, 0.3)], "popped": false})


func fissure(origin: Vector2, dir: float, span: float, hot: bool, speed: float, life: float, debris: bool) -> void:
	var pts: Array = []
	var y := origin.y
	var n := int(span / 8.0)
	for i in n:
		var x := origin.x + dir * i * 8.0
		var hit: Dictionary = world._ray(Vector2(x, y - 24.0), Vector2(x, y + 32.0))
		if hit.is_empty():
			break
		y = hit.position.y
		pts.append({"p": Vector2(x, y), "depth": maxi(2, int(lerpf(7.0, 2.0, float(i) / n)) + randi_range(-1, 1)),
			"jag": randi_range(-1, 1), "branch": randf() < 0.3})
	if not pts.is_empty():
		items.append({"type": "fissure", "pts": pts, "age": 0.0, "life": life, "speed": speed, "hot": hot, "dir": dir,
			"debris": debris, "spawned": 0})


func _grow_fissure(it: Dictionary) -> void:
	var head := mini(it.pts.size(), int(it.age * it.speed / 8.0) + 1)
	while int(it.spawned) < head:
		var idx := int(it.spawned)
		var p: Vector2 = it.pts[idx].p
		if it.debris and idx % 2 == 0:
			for k in 2:
				_bit(p + Vector2(0, -2), Vector2(it.dir * randf_range(10.0, 110.0), randf_range(-360.0, -140.0)), EARTH[randi() % 3],
					Color(0.25, 0.18, 0.12), randf_range(0.5, 0.9), 900.0, randi_range(1, 2))
			if idx % 6 == 0:
				_bit(p + Vector2(0, -4), Vector2(it.dir * randf_range(5.0, 30.0), randf_range(-30.0, -10.0)), Color(0.6, 0.55, 0.48, 0.5),
					Color(0.5, 0.48, 0.45, 0.0), 1.0, 0.0, 3)
		it.spawned = idx + 1


func quake(base: Vector2) -> void:
	var g := _ground(base + Vector2(0, -20), 200.0)
	if is_nan(g.y):
		g = base
	var half: float = world.view_rect.size.x * 0.5 + 40.0
	fissure(g, 1.0, half, true, 950.0, 1.7, true)
	fissure(g, -1.0, half, true, 950.0, 1.7, true)
	for k in 10:
		_bit(g + Vector2(randf_range(-10.0, 10.0), -2.0), Vector2(randf_range(-140.0, 140.0), randf_range(-460.0, -220.0)), EARTH[k % 3],
			Color(0.3, 0.2, 0.12), randf_range(0.6, 1.0), 900.0, 2)
	for k in 6:
		_bit(g + Vector2(randf_range(-30.0, 30.0), -6.0), Vector2(randf_range(-50.0, 50.0), randf_range(-40.0, -15.0)),
			Color(0.62, 0.56, 0.5, 0.55), Color(0.5, 0.48, 0.45, 0.0), randf_range(0.8, 1.3), 0.0, 3)


# The spectral greataxe lands already buried: the swing survives only as its smear.
func oak_cleave(h, charge: float) -> Vector2:
	var f: float = 1.0 if h.facing >= 0.0 else -1.0
	var x: float = h.global_position.x + f * 96.0
	var g := _ground(Vector2(x, h.global_position.y - 60.0), 260.0)
	if is_nan(g.y):
		g = Vector2(x, h.global_position.y)
	g = _snap(g)
	items.append({"type": "oak_axe", "bite": g, "pivot": _snap(h.core_position() + Vector2(-f * 18.0, -64.0)), "f": f, "age": 0.0,
		"life": 1.2, "charge": charge, "erupt": -1.0})
	twinkle(g + Vector2(0, -4), 7, OAK_SPECTRE, 0.3)
	for k in 14:
		_bit(g + Vector2(randf_range(-30.0, 30.0), -2.0), Vector2(randf_range(-220.0, 220.0), randf_range(-420.0, -160.0)), EARTH[k % 3],
			Color(0.3, 0.2, 0.12), randf_range(0.5, 0.9), 900.0, 2)
	for k in 10:
		_bit(g + Vector2(0, -6), Vector2(f * randf_range(-80.0, 260.0), randf_range(-260.0, -60.0)), OAK_RIM, OAK_SPECTRE,
			randf_range(0.25, 0.45), 400.0)
	return g


func oak_bite(pos: Vector2) -> void:
	twinkle(pos, 5, OAK_RIM, 0.25)
	for k in 6:
		_bit(pos, Vector2(randf_range(-180.0, 180.0), randf_range(-240.0, -40.0)), OAK_RIM, OAK_SPECTRE, randf_range(0.25, 0.4), 500.0)


func oak_erupt(targets: Array) -> void:
	var from: Vector2 = world.hunter.global_position
	var lines: Array = []
	for it in items:
		if it.type == "oak_axe" and it.erupt < 0.0:
			it.erupt = it.age
			from = it.bite
			_axe_shatter(it)
		elif it.type == "fissure" and it.hot:
			it.flare = 0.3
			lines.append(it)
	var spots: Array = []
	var inside: Rect2 = world.view_rect.grow(20.0)
	for it in lines:
		var pts: Array = it.pts
		for i in range(3, pts.size(), 5):
			var p: Vector2 = pts[i].p
			if inside.has_point(p):
				spots.append([p, maxf(0.0, i * 8.0 / float(it.speed) - it.age)])
	spots.shuffle()
	for s in spots.slice(0, OAK_TEETH_FIELD):
		var p: Vector2 = s[0]
		_tooth(p + Vector2(randf_range(-6.0, 6.0), 0.0), randf_range(18.0, 46.0), randf_range(7.0, 12.0), randf_range(-0.3, 0.3),
			maxf(s[1], p.distance_to(from) / 2200.0))
	for m in targets.slice(0, OAK_TEETH_FOES):
		if not is_instance_valid(m):
			continue
		var g := _ground(m.global_position + Vector2(0, -8), 420.0)
		if is_nan(g.y):
			continue
		var reach := clampf(g.y - m.global_position.y + m.radius * 0.4, 56.0, 150.0)
		_tooth(g, reach, 20.0 if m.is_boss else 14.0, 0.0, 0.0)
		for side in [-1.0, 1.0]:
			_tooth(g + Vector2(side * randf_range(18.0, 28.0), 0.0), reach * randf_range(0.45, 0.6), 8.0, side * 0.3, 0.03)


func _tooth(base: Vector2, height: float, half: float, lean: float, delay: float) -> void:
	items.append({"type": "tooth", "pos": _snap(base), "h": height, "w": half, "lean": lean, "age": -delay, "life": 0.7,
		"seed": randi() % 97, "burst": false})


func _tooth_burst(it: Dictionary) -> void:
	var p: Vector2 = it.pos
	var big: bool = it.h > 50.0
	for k in (5 if big else 3):
		_bit(p + Vector2(randf_range(-it.w, it.w), -2.0), Vector2(randf_range(-160.0, 160.0), randf_range(-480.0, -200.0)), EARTH[k % 3],
			Color(0.3, 0.2, 0.12), randf_range(0.5, 0.8), 900.0, randi_range(1, 2))
	_bit(p + Vector2(0, -4), Vector2(randf_range(-30.0, 30.0), -30.0), Color(0.62, 0.56, 0.5, 0.5), Color(0.5, 0.48, 0.45, 0.0),
		randf_range(0.7, 1.0), 0.0, 3)
	if big:
		twinkle(p + Vector2(0, -it.h), 4, OAK_RIM, 0.2)


func _axe_shatter(it: Dictionary) -> void:
	var g: Vector2 = it.bite
	for k in 28:
		var p := g + Vector2(it.f * randf_range(-24.0, 44.0), -randf_range(4.0, OAK_HEAD_UP))
		_bit(p, Vector2(randf_range(-200.0, 200.0), randf_range(-320.0, -60.0)), OAK_RIM if k % 3 == 0 else OAK_SPECTRE,
			Color(0.55, 0.25, 0.08, 0.0), randf_range(0.3, 0.55), 600.0, randi_range(1, 2))


func _step_oak_axe(it: Dictionary) -> void:
	if it.erupt >= 0.0:
		if it.age - it.erupt >= 0.3:
			it.age = it.life
		return
	if it.age > 0.08 and randf() < 0.5:
		_bit(it.bite + Vector2(randf_range(-40.0, 40.0), -2.0), Vector2(randf_range(-20.0, 20.0), randf_range(-120.0, -40.0)),
			EARTH[randi() % 3], Color(0.3, 0.2, 0.12), randf_range(0.3, 0.5), 600.0)


func debris(pos: Vector2, n: int) -> void:
	for k in n:
		_bit(pos + Vector2(randf_range(-8.0, 8.0), 0), Vector2(randf_range(-120.0, 120.0), randf_range(-300.0, -120.0)), EARTH[k % 3],
			Color(0.3, 0.2, 0.12), randf_range(0.4, 0.7), 900.0, randi_range(1, 2))


func impact_fracture(pos: Vector2, dir: float) -> void:
	var g := _ground(pos + Vector2(0, -10), 160.0)
	if not is_nan(g.y):
		fissure(g, dir, 120.0, false, 700.0, 1.0, false)
		fissure(g, -dir, 64.0, false, 700.0, 1.0, false)
	shards_at(pos, dir, 10)


func rise(from: Vector2, col: Color) -> void:
	items.append({"type": "rise", "pos": from, "top": world.view_rect.position.y + 14.0, "col": col, "age": 0.0, "life": 1.0,
		"trail": from, "look": "star"})


func twinkle(pos: Vector2, size: int, col: Color, life: float) -> void:
	items.append({"type": "twinkle", "pos": pos, "size": size, "col": col, "age": 0.0, "life": life})


func vortex(h) -> void:
	items.append({"type": "vortex", "h": h, "pos": h.core_position(), "age": 0.0, "life": 0.8})


func unwind(pos: Vector2) -> void:
	items.append({"type": "unwind", "pos": pos, "age": 0.0, "life": 0.24, "spin": randf() * TAU})


func column(x: float, base: float, top: float, half: int, delay: float) -> void:
	items.append({"type": "column", "x": x, "base": base, "top": top, "half": half, "age": -delay, "life": 0.85, "lit": false})


func column_at(pos: Vector2, half: int, delay: float, top := NAN) -> void:
	var g := _ground(pos, 260.0)
	var base: float = g.y if not is_nan(g.y) else pos.y + 30.0
	column(pos.x, base, world.view_rect.position.y if is_nan(top) else top, half, delay)


func soul(pos: Vector2) -> void:
	items.append({"type": "soul", "pos": pos, "x": pos.x, "age": 0.0, "life": randf_range(0.9, 1.3), "ph": randf() * TAU})


func embers(pos: Vector2, n: int, spread := 14.0) -> void:
	for k in n:
		var col := Color(1, 0.92, 0.6) if k % 2 == 0 else Color(0.9, 0.95, 1.0)
		_bit(pos + Vector2(randf_range(-spread, spread), randf_range(-6.0, 6.0)), Vector2(randf_range(-18.0, 18.0), randf_range(-90.0, -40.0)),
			col, Color(1, 0.75, 0.35), randf_range(0.8, 1.5), -20.0, 1, true)


func hit(s: Dictionary) -> void:
	var p: Vector2 = s.pos
	match String(s.look):
		"pike":
			twinkle(p, 3, Color(1, 0.85, 0.4), 0.22)
			for k in 4:
				_bit(p, Vector2.from_angle(randf() * TAU) * randf_range(60.0, 160.0), Color(1, 0.95, 0.7), Color(1, 0.7, 0.25), 0.3, 300.0)
		"star":
			twinkle(p, 4, Color(0.55, 1.0, 0.7), 0.4)
			for k in 3:
				_bit(p + Vector2(randf_range(-6.0, 6.0), 0), Vector2(randf_range(-20.0, 20.0), randf_range(10.0, 40.0)), Color(0.7, 1, 0.8),
					Color(0.2, 0.7, 0.4), randf_range(0.5, 0.8), 40.0, 1, true)
		"comet":
			for k in 6:
				_bit(p, Vector2.from_angle(randf() * TAU) * randf_range(60.0, 200.0) + Vector2(0, -40), Color(1, 0.8, 0.35),
					Color(0.7, 0.15, 0.05), randf_range(0.3, 0.55), 500.0)
			_bit(p, Vector2(0, -35), Color(0.4, 0.36, 0.34, 0.6), Color(0.3, 0.3, 0.3, 0.0), 0.6, 0.0, 2)


func _draw() -> void:
	for it in items:
		match String(it.type):
			"shield":
				_draw_shield(it)
			"bastion":
				_draw_bastion(it)
			"reckoning":
				_draw_reckoning(it)
			"sword":
				_draw_sword(it)
			"shard":
				_draw_shard(it)
			"pike":
				_draw_pike(it)
			"dash":
				_draw_dash(it)
			"glint":
				_draw_glint(it)
			"cross":
				_draw_cross(it)
			"fissure":
				_draw_fissure(it)
			"oak_axe":
				_draw_oak_axe(it)
			"tooth":
				_draw_tooth(it)
			"rise":
				_draw_rise(it)
			"twinkle":
				var t: float = it.age / it.life
				_star(it.pos, int(round(it.size * sin(PI * t))), it.col, _q(1.0 - t * 0.6))
			"vortex":
				_draw_vortex(it)
			"unwind":
				var t2: float = it.age / it.life
				var col := Color(0.7, 0.45, 1.0).lerp(Color(1.0, 0.6, 0.25), t2)
				for k in 3:
					_cell(it.pos + Vector2.from_angle(it.spin + it.age * 26.0 + k * TAU / 3.0) * 8.0 * (1.0 - t2), col)
			"column":
				_draw_column(it)
			"soul":
				var t3: float = it.age / it.life
				var a := _q(1.0 - t3) * minf(1.0, it.age / 0.1)
				draw_texture_rect(tex("soul"), Rect2(_snap(it.pos) - Vector2(5, 7) * P * 0.5, Vector2(5, 7) * P), false, Color(1, 1, 1, a))
	for b in bits:
		if b.flicker and (int(b.age * 20.0) + int(b.seed)) % 4 == 0:
			continue
		var t4: float = b.age / b.life
		var c: Color = Color(b.col).lerp(b.col2, t4)
		c.a *= _q(1.0 - t4)
		_cell(b.pos, c, int(b.n))


func _star(pos: Vector2, arm: int, col: Color, a: float) -> void:
	var c := _snap(pos)
	draw_rect(Rect2(c, Vector2(P, P)), Color(1, 1, 1, a))
	for k in range(1, arm + 1):
		var f := Color(col, a * (1.0 - float(k - 1) / maxf(1.0, arm)))
		for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			draw_rect(Rect2(c + d * k * P, Vector2(P, P)), f)
	if arm >= 3:
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_rect(Rect2(c + d * P, Vector2(P, P)), Color(col, a * 0.6))


func _draw_shield(it: Dictionary) -> void:
	var h = it.h
	if not is_instance_valid(h) or h.dead:
		return
	var rows: int = SPRITES.shield.size()
	var w: int = String(SPRITES.shield[0]).length()
	var flip: bool = h.facing < 0.0
	var origin := _snap(_shield_center(h)) - Vector2(w, rows) * P * 0.5
	if it.hit > 0.0:
		origin.x += P if randf() < 0.5 else -P
	var age: float = it.age
	var reveal := int(rows * (1.0 - clampf(age / 0.18, 0.0, 1.0)))
	var band := int(fmod(age, 0.7) / 0.7 * (rows + 6)) - 3
	var fade := _q(clampf((it.life - age) / 0.15, 0.0, 1.0))
	for c in cells("shield"):
		var cell: Vector2i = c[0]
		if cell.y < reveal:
			continue
		var col: Color = c[1]
		if cell.y == band or cell.y == band + 1:
			col = col.lerp(Color.WHITE, 0.35)
		if it.hit > 0.0:
			col = col.lerp(Color(0.9, 0.97, 1.0), 0.3)
		col.a *= fade
		var x: int = (w - 1 - cell.x) if flip else cell.x
		draw_rect(Rect2(origin + Vector2(x, cell.y) * P, Vector2(P, P)), col)
	for cell: Vector2i in it.cracks:
		if cell.y < reveal:
			continue
		var x: int = (w - 1 - cell.x) if flip else cell.x
		draw_rect(Rect2(origin + Vector2(x, cell.y) * P, Vector2(P, P)), Color(0.95, 1.0, 1.0, 0.95 * fade))


func _draw_bastion(it: Dictionary) -> void:
	var h = it.h
	if not is_instance_valid(h) or h.dead:
		return
	var c: Vector2 = h.core_position()
	var age: float = it.age
	var r: float = it.r * minf(1.0, age / 0.1)
	var a := _q(clampf((it.life - age) / 0.12, 0.0, 1.0))
	var n := int(TAU * r / (P * 2.0))
	var spin := int(age * 40.0)
	for k in n:
		var p := c + Vector2.from_angle(TAU * k / maxf(1.0, n)) * r
		var lit := (k + spin) % 6 < 2
		_cell(p, Color(0.88, 0.95, 1.0, 0.9 * a) if lit else Color(0.4, 0.6, 1.0, 0.55 * a))
		if k % 3 == 0:
			_cell(p - Vector2.from_angle(TAU * k / maxf(1.0, n)) * P * 2.0, Color(0.35, 0.5, 0.95, 0.3 * a))


func _draw_reckoning(it: Dictionary) -> void:
	var c: Vector2 = it.pos
	var t: float = it.age / it.life
	var r: float = it.r * (1.0 - pow(1.0 - minf(1.0, t * 1.6), 3.0))
	var a := _q(1.0 - t)
	var n := int(TAU * r / P)
	for k in n:
		var d := Vector2.from_angle(TAU * k / maxf(1.0, n))
		_cell(c + d * r, Color(0.95, 0.98, 1.0, a))
		_cell(c + d * (r - P * 2.0), Color(0.45, 0.65, 1.0, 0.85 * a))
		if k % 2 == 0:
			_cell(c + d * (r - P * 4.0), Color(0.22, 0.34, 0.8, 0.6 * a))
	if t < 0.45:
		for s in 12:
			var d := Vector2.from_angle(TAU * s / 12.0 + PI / 12.0)
			for k in int(r * 0.85 / (P * 3.0)):
				_cell(c + d * (P * 6.0 + k * P * 3.0), Color(0.7, 0.85, 1.0, 0.7 * _q(1.0 - t / 0.45)))


func _draw_sword(it: Dictionary) -> void:
	var fall := 0.16
	var age: float = it.age
	var land: float = it.land
	if age < land - fall:
		return
	var tx := tex("sword")
	var size := Vector2(tx.get_width(), tx.get_height()) * P
	var tip: Vector2 = it.at
	var a := 1.0
	if age < land:
		var k := (age - (land - fall)) / fall
		tip.y -= 260.0 * (1.0 - k * k)
		for s in 10:
			_cell(tip + Vector2(0, -size.y - 8.0 - s * P * 3.0), Color(1, 0.9, 0.5, 0.5 * (1.0 - s / 10.0)))
	else:
		var life: float = it.life
		a = _q(1.0 - (age - land) / (life - land))
		if age - land < 0.06:
			draw_rect(Rect2(_snap(tip) - Vector2(P * 6.0, P), Vector2(P * 13.0, P * 2.0)), Color(1, 1, 0.9, a))
	draw_texture_rect(tx, Rect2(_snap(tip - Vector2(size.x * 0.5, size.y)), size), false, Color(1, 1, 1, a))


func _draw_shard(it: Dictionary) -> void:
	var a := _q(1.0 - it.age / it.life)
	var o := _snap(it.pos)
	for c in it.cells:
		var col: Color = c[1]
		draw_rect(Rect2(o + Vector2(c[0]) * P, Vector2(P, P)), Color(col, col.a * a))


func _draw_pike(it: Dictionary) -> void:
	var shown := floorf(18.0 * clampf((it.life - it.age) / 0.45, 0.0, 1.0))
	if shown < 1.0:
		return
	var mod := Color.WHITE.lerp(Color(2.0, 1.8, 1.2), it.flare / 0.3)
	draw_set_transform(_snap(it.pos), it.ang, Vector2(P, P))
	draw_texture_rect_region(tex("pike"), Rect2(-shown, -2, shown, 5), Rect2(18.0 - shown, 0, shown, 5), mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if fmod(it.age + it.seed, 0.6) < 0.1 or it.flare > 0.0:
		_star(it.pos - Vector2.from_angle(it.ang) * shown * P, 2, Color(1, 0.85, 0.4), 1.0)


func _draw_dash(it: Dictionary) -> void:
	var t: float = it.age / it.life
	var a := _q(1.0 - t)
	var a0: Vector2 = it.a
	var n := mini(300, int(a0.distance_to(it.b) / (P * 2.0)))
	var dark := Color(it.col).darkened(0.45)
	for k in n + 1:
		var c: Color = Color.WHITE if t < 0.15 else (Color(it.col) if k % 2 == 0 else dark)
		c.a = a
		_cell(a0.lerp(it.b, float(k) / maxf(1.0, n)), c)


func _draw_glint(it: Dictionary) -> void:
	var h = it.h
	if not is_instance_valid(h):
		return
	var a := _q(1.0 - maxf(0.0, it.age - 0.1) / 0.14)
	var o: Vector2 = h.core_position() + Vector2(0, 2)
	var n := int(22.0 * clampf(it.age / 0.1, 0.0, 1.0))
	for i in n:
		_cell(o + Vector2(h.facing * i * P, 0), Color(1, 1, 1, a) if i == n - 1 else Color(1, 0.3, 0.32, a))


func _draw_cross(it: Dictionary) -> void:
	var at: Vector2 = it.at
	if it.age < it.det:
		var phase := int(it.age * 30.0)
		for ang in it.angs:
			var d := Vector2.from_angle(ang)
			for k in range(-6, 7):
				if (k + phase) % 3 != 0:
					_cell(at + d * k * P, Color(0.6, 0.04, 0.1, 0.85))
		return
	var t: float = (it.age - it.det) / 0.45
	var a := _q(1.0 - t)
	var reach := int(lerpf(8.0, 12.0, minf(1.0, t * 4.0)))
	for ang in it.angs:
		var d := Vector2.from_angle(ang)
		var nrm := d.orthogonal() * t * 7.0
		for k in range(-reach, reach + 1):
			var base := at + d * k * P
			_cell(base + nrm, Color(1, 1, 1, a) if t < 0.25 and absi(k) < reach - 2 else Color(1, 0.22, 0.28, a))
			_cell(base - nrm, Color(0.75, 0.08, 0.15, a))


func _draw_fissure(it: Dictionary) -> void:
	var pts: Array = it.pts
	var head := mini(pts.size(), int(it.age * it.speed / 8.0) + 1)
	var fade := _q(clampf((it.life - it.age) / 0.4, 0.0, 1.0))
	var dark := Color(0.1, 0.06, 0.04, 0.9 * fade) if it.hot else Color(0.08, 0.12, 0.28, 0.85 * fade)
	var dir: float = it.dir
	var flare := clampf(float(it.get("flare", 0.0)) / 0.3, 0.0, 1.0)
	for i in head:
		var pt: Dictionary = pts[i]
		var born := i * 8.0 / float(it.speed)
		var heat := clampf(1.0 - (it.age - born) / (it.life * 0.7), 0.0, 1.0)
		var glow: Color
		if it.hot:
			glow = Color(0.5, 0.2, 0.08).lerp(Color(1.0, 0.62, 0.2), heat).lerp(Color(1.0, 0.95, 0.75), flare)
		else:
			glow = Color(0.35, 0.5, 0.95).lerp(Color(0.85, 0.95, 1.0), heat)
		glow.a = fade
		var p: Vector2 = pt.p
		for s in 4:
			_cell(p + Vector2(dir * s * P, 0), dark if s % 2 == 0 else glow)
		if i % 2 == 0:
			var x := 0.0
			var depth: int = pt.depth
			for d in range(1, depth):
				if d % 3 == 1:
					x += int(pt.jag) * P
				_cell(p + Vector2(x, d * P), glow if d < depth - 1 else dark)
				_cell(p + Vector2(x - P, d * P), dark)
		if pt.branch:
			for d in 3:
				_cell(p + Vector2(dir * (d + 1) * P, (d + 2) * P), dark)


func _draw_oak_axe(it: Dictionary) -> void:
	var age: float = it.age
	var f: float = it.f
	var g: Vector2 = it.bite
	var a := 1.0
	var sink := 0.0
	var hot := 0.0
	if it.erupt >= 0.0:
		var e: float = age - it.erupt
		sink = _snap(Vector2(0, minf(1.0, e / 0.05) * 20.0)).y
		hot = 1.0 if e < 0.07 else 0.0
		a = _q(1.0 - maxf(0.0, e - 0.07) / 0.23)
	else:
		a = _q(clampf((it.life - age) / 0.3, 0.0, 1.0))
		# The rim heats and flickers as the ground winds up to erupt.
		var k := clampf((age - 0.1) / maxf(0.01, it.charge - 0.1), 0.0, 1.0)
		hot = 1.0 if age < 0.06 else k * (0.6 if int(age * 30.0) % 2 == 0 else 0.25)
	if a <= 0.0:
		return
	if age < OAK_SMEAR:
		_draw_oak_smear(it, _q(1.0 - age / OAK_SMEAR))
	var top := _snap(Vector2(0, g.y - OAK_HEAD_UP + sink)).y
	var span := OAK_HEAD_UP + OAK_BURY
	var rim := OAK_RIM.lerp(Color.WHITE, hot)
	rim.a = 0.95 * a
	var body := OAK_SPECTRE.lerp(OAK_RIM, hot * 0.5)
	body.a = (0.42 + 0.2 * hot) * a
	_draw_oak_haft(it, Vector2(g.x - f * 4.0, top + 8.0), rim, a)
	var y := top
	while y < g.y:
		var t := (y - top) / span
		var back := _snap(Vector2(g.x - f * lerpf(10.0, 26.0, pow(t, 1.6)), 0)).x
		var front := _snap(Vector2(g.x + f * lerpf(14.0, 46.0, pow(t, 1.4)), 0)).x
		var lo := minf(back, front)
		var hi := maxf(back, front)
		if y == top:
			draw_rect(Rect2(lo, y, hi - lo + P, P), rim)
		else:
			draw_rect(Rect2(lo + P, y, hi - lo - P, P), body)
			draw_rect(Rect2(back, y, P, P), rim)
			var edge := Color(1, 1, 1, a) if t > 0.45 else rim
			draw_rect(Rect2(front, y, P, P), edge)
			if t > 0.45:
				draw_rect(Rect2(front - f * P, y, P, P), rim)
		y += P
	# Heartwood rings grain the blade's cheek: the oak the art is named for.
	var c := Vector2(g.x + f * 6.0, top + span * 0.42)
	for ring in [Vector2(7.0, 10.0), Vector2(14.0, 19.0)]:
		var n := int(TAU * ring.y / P)
		for s in n:
			if s % 5 == 0:
				continue
			var p: Vector2 = c + Vector2.from_angle(TAU * s / n) * ring
			if p.y < g.y:
				_cell(p, Color(OAK_HEARTWOOD, 0.8 * a))
	if hot > 0.0:
		draw_rect(Rect2(_snap(Vector2(g.x - 70.0, g.y - P)), Vector2(140.0, P * 2.0)), Color(1, 0.95, 0.8, hot * a))


func _draw_oak_haft(it: Dictionary, attach: Vector2, rim: Color, a: float) -> void:
	var pivot: Vector2 = it.pivot
	var dir := (pivot - attach).normalized()
	var nrm := dir.orthogonal()
	var steps := int((attach.distance_to(pivot) + 16.0) / P)
	var seen := {}
	for s in steps:
		var c := attach + dir * s * P
		for o in [-1, 0, 1]:
			var cell := Vector2i(((c + nrm * o * P) / P).floor())
			if seen.has(cell):
				continue
			seen[cell] = true
			var col: Color
			if s > steps - 6:
				col = rim
			elif s > steps - 30 and s % 6 < 2:
				col = Color(OAK_HEARTWOOD, 0.75 * a)
			elif o == 0:
				col = Color(OAK_SPECTRE.lerp(OAK_RIM, 0.4), 0.7 * a)
			else:
				col = Color(OAK_SPECTRE, 0.5 * a)
			draw_rect(Rect2(Vector2(cell) * P, Vector2(P, P)), col)


func _draw_oak_smear(it: Dictionary, fade: float) -> void:
	var f: float = it.f
	var g: Vector2 = it.bite
	var pv: Vector2 = it.pivot
	var hc := Vector2(g.x + f * 10.0, g.y - OAK_HEAD_UP * 0.5)
	var r := pv.distance_to(hc)
	var end := (hc - pv).angle()
	var sweep := 2.4
	var n := int(r * sweep / P)
	for k in n:
		var fr := float(k) / n
		var d := Vector2.from_angle(end - f * sweep * (1.0 - fr))
		for w in 5:
			var p := pv + d * (r - 28.0 + w * 12.0)
			if p.y > g.y:
				continue
			var col := OAK_SPECTRE.lerp(OAK_RIM, fr)
			col.a = fade * fr * (1.0 if w == 4 else 0.5)
			_cell(p, col)


func _draw_tooth(it: Dictionary) -> void:
	var age: float = it.age
	if age < 0.0:
		return
	var full: float = it.h
	var cur := full
	if age < 0.07:
		cur = full * (1.0 - pow(1.0 - age / 0.07, 3.0))
	elif age > 0.38:
		cur = full * (1.0 - (age - 0.38) / (it.life - 0.38))
	var a := _q(clampf((it.life - age) / 0.25, 0.0, 1.0))
	var base: Vector2 = it.pos
	var drop := _snap(Vector2(0, full - cur)).y
	var rows := int(full / P)
	var sd: int = it.seed
	for r in rows:
		var y := base.y + drop - r * P
		if y > base.y:
			continue
		var tf := float(r) / rows
		var hw := maxf(P, floorf(it.w * pow(1.0 - tf, 0.8) / P) * P)
		if hw > P * 2.0:
			hw += float((r * 5 + sd) % 3 - 1) * P
		var cx := _snap(Vector2(base.x + it.lean * r * P, 0)).x
		var dark: Color = EARTH[2] if tf < 0.82 else Color(0.6, 0.52, 0.4)
		var lit: Color = EARTH[1] if tf < 0.82 else Color(0.86, 0.78, 0.64)
		draw_rect(Rect2(cx - hw, y, hw, P), Color(dark, a))
		draw_rect(Rect2(cx, y, hw, P), Color(lit, a))
		if age < 0.4 and tf < 0.7 and (r + sd) % 4 != 0:
			var glow := Color(1.0, 0.62, 0.2).lerp(Color(1, 0.95, 0.8), clampf(1.0 - age / 0.12, 0.0, 1.0))
			draw_rect(Rect2(cx + float((int(r / 3.0) + sd) % 3 - 1) * P, y, P, P), Color(glow, a))


func _draw_rise(it: Dictionary) -> void:
	var p: Vector2 = it.pos
	var gold: bool = it.look == "pike"
	var n := int(minf(140.0, it.trail.y - p.y) / P)
	for k in n:
		var t := float(k) / maxf(1.0, n)
		var c := Color(1, 0.95, 0.7).lerp(Color(0.7, 0.45, 0.1), t) if gold else Color(0.8, 1, 0.88).lerp(Color(0.1, 0.55, 0.3), t)
		_cell(Vector2(p.x, p.y + k * P), Color(c, _q(1.0 - t)))
	var tx := tex(it.look)
	draw_set_transform(_snap(p), -PI * 0.5, Vector2(P, P))
	draw_texture(tx, Vector2(-tx.get_width() + 3, -2))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_vortex(it: Dictionary) -> void:
	var c: Vector2 = it.pos
	var age: float = it.age
	if age < 0.36:
		var k := age / 0.36
		var r := lerpf(96.0, 4.0, k * k)
		for arm in 3:
			for s in 14:
				var f := float(s) / 13.0
				var col := Color(0.55, 0.3, 0.95).lerp(Color(0.9, 0.8, 1.0), f)
				col.a = 0.35 + 0.65 * f
				_cell(c + Vector2.from_angle(arm * TAU / 3.0 + f * 2.6 + age * 14.0) * r * (1.0 - f * 0.85), col)
		if k > 0.8:
			_cell(c - Vector2(P, P), Color(1, 0.95, 1.0), 2)
		return
	var k2: float = (age - 0.36) / (it.life - 0.36)
	var r2 := lerpf(6.0, 120.0, 1.0 - pow(1.0 - k2, 2.0))
	var a := _q(1.0 - k2)
	for arm in 3:
		for s in 12:
			var f := float(s) / 11.0
			var col := Color(1.0, 0.85, 0.4).lerp(Color(0.85, 0.25, 0.08), f)
			col.a = a * (1.0 - f * 0.5)
			_cell(c + Vector2.from_angle(arm * TAU / 3.0 - f * 2.4 - age * 10.0) * r2 * (0.2 + f * 0.8), col)


func _draw_column(it: Dictionary) -> void:
	var age: float = it.age
	if age < 0.0:
		return
	var base: float = it.base
	var top := maxf(it.top, base - (base - it.top) * clampf(age / 0.12, 0.0, 1.0))
	var half: int = it.half
	if age > 0.38:
		half = int(round(half * (1.0 - clampf((age - 0.38) / 0.4, 0.0, 1.0))))
	var a := _q(clampf((it.life - age) / 0.3, 0.0, 1.0))
	var x0 := _snap(Vector2(it.x, 0)).x
	var y0 := _snap(Vector2(0, top)).y
	for s in range(-half - 1, half + 2):
		var d := absi(s)
		var x := x0 + s * P
		if d == half + 1:
			var y := y0 + (P if s > 0 else 0.0)
			while y < base:
				draw_rect(Rect2(x, y, P, P), Color(0.7, 0.78, 0.98, 0.35 * a))
				y += P * 2.0
		else:
			var col := Color(1, 1, 1, 0.8 * a) if d == 0 else Color(0.82, 0.88, 1.0, (0.5 - 0.08 * d) * a)
			draw_rect(Rect2(x, y0, P, base - y0), col)
	for s in range(-half - 3, half + 4):
		draw_rect(Rect2(x0 + s * P, base - P, P, P), Color(1, 0.97, 0.85, 0.7 * a))
