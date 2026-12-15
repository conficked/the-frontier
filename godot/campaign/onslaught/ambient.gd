extends Node2D

const DIR := "res://assets/onslaught/ambient/"

# Per wild: [kind, particles per second, drift velocity, spread, colour if the sprite is missing]
const WEATHER := {
	"camp": [["leaf", 1.2, Vector2(-22, 34), 18.0, Color(0.6, 0.8, 0.3)], ["dust", 2.0, Vector2(6, -6), 10.0, Color(1, 0.95, 0.8)]],
	0: [["leaf", 3.0, Vector2(-30, 40), 22.0, Color(0.55, 0.85, 0.3)], ["firefly", 1.2, Vector2(0, -8), 14.0, Color(0.85, 1.0, 0.4)]],
	1: [["leaf", 2.0, Vector2(-60, 30), 20.0, Color(0.8, 0.65, 0.3)], ["dust", 3.0, Vector2(-30, 0), 12.0, Color(1, 0.9, 0.75)]],
	2: [["firefly", 3.0, Vector2(0, -10), 16.0, Color(1.0, 0.75, 0.9)], ["dust", 2.0, Vector2(4, -4), 8.0, Color(0.9, 0.8, 1.0)]],
	3: [["spore", 4.0, Vector2(6, -14), 12.0, Color(0.4, 1.0, 0.85)], ["mist", 0.35, Vector2(10, 0), 4.0, Color(0.6, 0.9, 0.9)]],
	4: [["dust", 4.0, Vector2(0, 10), 8.0, Color(0.9, 0.85, 0.7)], ["mist", 0.4, Vector2(-8, 0), 4.0, Color(0.7, 0.75, 0.8)]],
	5: [["snowflake", 9.0, Vector2(-40, 70), 24.0, Color(0.95, 0.97, 1.0)], ["mist", 0.3, Vector2(-14, 0), 4.0, Color(0.85, 0.9, 1.0)]],
	6: [["ash", 5.0, Vector2(-20, 36), 16.0, Color(0.6, 0.55, 0.55)], ["ember", 2.5, Vector2(10, -50), 20.0, Color(1.0, 0.55, 0.2)]],
	7: [["ember", 6.0, Vector2(0, -60), 24.0, Color(1.0, 0.45, 0.15)], ["ash", 4.0, Vector2(-14, 28), 14.0, Color(0.45, 0.4, 0.4)]],
	8: [["mist", 0.48, Vector2(17, -2), 4.0, Color(0.48, 0.75, 0.66)], ["firefly", 2.2, Vector2(0, -14), 12.0, Color(0.64, 1.0, 0.58)]],
	9: [["dust", 4.0, Vector2(-55, 14), 16.0, Color(0.89, 0.86, 0.68)], ["mist", 0.25, Vector2(-30, 0), 4.0, Color(0.54, 0.7, 0.86)]],
	10: [["mist", 0.35, Vector2(-24, 0), 4.0, Color(0.7, 0.78, 0.9)], ["ash", 3.0, Vector2(-40, 30), 14.0, Color(0.75, 0.75, 0.8)]],
}

# Per wild: [detail kinds by weight, base wind, gustiness, tint]. Details are anchored on real ground
# found by ray, so they sit on authored terrain and stay put as the camera moves.
const SCENERY := {
	"camp": [["tuft", "tuft", "flower", "tuft"], 0.25, 0.5, Color(0.42, 0.55, 0.28)],
	0: [["tuft", "tuft", "flower", "tuft"], 0.35, 0.7, Color(0.36, 0.56, 0.24)],
	1: [["tuft", "dry", "dry", "pebble"], 0.7, 1.0, Color(0.62, 0.52, 0.3)],
	2: [["tuft", "mote", "tuft"], 0.2, 0.4, Color(0.48, 0.38, 0.55)],
	3: [["drip", "spore", "drip"], 0.05, 0.1, Color(0.35, 0.7, 0.62)],
	4: [["drip", "drip", "web"], 0.05, 0.15, Color(0.6, 0.62, 0.66)],
	5: [["spindrift", "spindrift", "drip"], 0.8, 1.0, Color(0.88, 0.92, 1.0)],
	6: [["glint", "tuft", "glint"], 0.5, 0.8, Color(0.55, 0.7, 0.85)],
	7: [["smoulder", "smoulder", "dry"], 0.3, 0.6, Color(0.42, 0.3, 0.22)],
	8: [["reed", "reed", "mote"], 0.35, 0.6, Color(0.36, 0.48, 0.3)],
	9: [["dry", "mote", "spray"], 0.6, 0.9, Color(0.55, 0.68, 0.78)],
	10: [["pebble", "drip", "dry"], 0.55, 0.9, Color(0.5, 0.52, 0.58)],
}
const COL_STEP := 36.0
const RAYS_PER_FRAME := 6

var world
var parts: Array[Dictionary] = []
var _anchors := {}
var _anchor_key = null
var _wind := 0.0
var _t := 0.0
var _acc := {}
var _tex := {}
var _meta := {}
var _rng := RandomNumberGenerator.new()


func setup(w) -> void:
	world = w
	z_index = 30
	z_as_relative = false
	if FileAccess.file_exists(DIR + "ambient.json"):
		_meta = JSON.parse_string(FileAccess.get_file_as_string(DIR + "ambient.json"))


func _texture(kind: String) -> Texture2D:
	if not _tex.has(kind):
		var p := DIR + kind + ".png"
		_tex[kind] = load(p) if ResourceLoader.exists(p) else null
	return _tex[kind]


var _view := Rect2()
var _key = null


func _process(delta: float) -> void:
	if world == null or world.hunter == null or not (world.mode == "field" or world.mode == "camp") \
			or (world.mode == "camp" and world.refuge.room != ""):
		if not parts.is_empty() or _key != null:
			parts.clear()
			_key = null
			queue_redraw()
		return
	if world.menus != null and world.menus.is_open():
		return
	var key = "camp" if world.mode == "camp" else world.region_i
	var view: Rect2 = world.view_rect
	if world.mode == "camp":
		var half: Vector2 = Vector2(480, 270) / world.camera.zoom
		view = Rect2(world.camera.position - half, half * 2.0)
	_key = key
	_view = view
	_t += delta
	var sc: Array = SCENERY.get(key, [[], 0.0, 0.0, Color.WHITE])
	var gust := 0.5 + 0.5 * sin(_t * 0.31) * sin(_t * 0.17 + 1.3)
	_wind = float(sc[1]) + float(sc[2]) * gust * gust * gust
	_survey(key, view)
	for spec in WEATHER.get(key, []):
		var kind: String = spec[0]
		_acc[kind] = float(_acc.get(kind, 0.0)) + float(spec[1]) * delta * view.size.x / 700.0
		while _acc[kind] >= 1.0:
			_acc[kind] -= 1.0
			_spawn(spec, view)
	var i := parts.size() - 1
	while i >= 0:
		var p: Dictionary = parts[i]
		p.age += delta
		var push := 0.0 if p.kind == "ember" or p.kind == "firefly" else _wind * 18.0
		p.pos += (p.vel + Vector2(sin(p.age * p.wob + p.phase) * p.sway * (0.7 + _wind * 0.4) + push, 0)) * delta
		if p.age > p.life or not view.grow(120.0).has_point(p.pos):
			parts.remove_at(i)
		i -= 1
	queue_redraw()


func _spawn(spec: Array, view: Rect2) -> void:
	if parts.size() > 220:
		return
	var kind: String = spec[0]
	var v: Vector2 = spec[2]
	var pos: Vector2
	if v.y > 15.0:
		pos = Vector2(_rng.randf_range(view.position.x - 60.0, view.end.x + 120.0), view.position.y - 10.0)
	elif v.y < -15.0:
		pos = Vector2(_rng.randf_range(view.position.x, view.end.x), view.end.y + 10.0)
	else:
		pos = Vector2(_rng.randf_range(view.position.x, view.end.x), _rng.randf_range(view.position.y + 40.0, view.end.y - 20.0))
	var life := 9.0 if kind != "mist" else 16.0
	parts.append({"kind": kind, "pos": pos, "vel": v * _rng.randf_range(0.7, 1.3), "sway": float(spec[3]), "wob": _rng.randf_range(1.0, 2.4),
		"phase": _rng.randf() * TAU, "age": 0.0, "life": life, "col": spec[4], "frame0": _rng.randi() % 8})


func _survey(key, view: Rect2) -> void:
	var akey := str(world.mode) + ":" + str(key)
	if akey != _anchor_key:
		_anchor_key = akey
		_anchors.clear()
	var budget := RAYS_PER_FRAME
	var c0 := int(floor((view.position.x - COL_STEP) / COL_STEP))
	var c1 := int(ceil((view.end.x + COL_STEP) / COL_STEP))
	var kinds: Array = SCENERY.get(key, [[]])[0]
	if kinds.is_empty():
		return
	for c in range(c0, c1 + 1):
		if budget <= 0:
			return
		if _anchors.has(c):
			continue
		budget -= 1
		var h := absi(hash(c * 7919 + 13))
		var x := c * COL_STEP + float(h % 23) - 11.0
		var hit: Dictionary = world._ray(Vector2(x, view.position.y - 40.0), Vector2(x, view.end.y + 200.0))
		if hit.is_empty() or hit.normal.y > -0.7 or h % 5 == 0:
			_anchors[c] = null
			continue
		var kind: String = kinds[(h / 7) % kinds.size()]
		var a := {"x": hit.position.x, "y": floorf(hit.position.y), "kind": kind, "seed": float(h % 997) / 997.0, "top": 0.0}
		if kind == "drip" or kind == "web":
			var up: Dictionary = world._ray(hit.position + Vector2(0, -6), hit.position + Vector2(0, -420))
			if up.is_empty() or up.normal.y < 0.5:
				a.kind = "pebble"
			else:
				a.top = floorf(up.position.y)
		_anchors[c] = a


func _scenery() -> void:
	var tint: Color = SCENERY.get(_key, [[], 0, 0, Color.WHITE])[3]
	var c0 := int(floor(_view.position.x / COL_STEP)) - 1
	var c1 := int(ceil(_view.end.x / COL_STEP)) + 1
	for c in range(c0, c1 + 1):
		var a = _anchors.get(c)
		if a == null:
			continue
		var s: float = a.seed
		var base := Vector2(a.x, a.y)
		var sway := sin(_t * (1.6 + s) + a.x * 0.013) * (0.4 + _wind * 0.6) + _wind * 1.2
		match a.kind:
			"tuft", "dry":
				var col := tint.darkened(0.15) if a.kind == "tuft" else Color(0.66, 0.56, 0.34)
				for k in 3:
					var bx := base.x + (k - 1) * 3.0
					var hgt := 5.0 + float((k * 3 + int(s * 9.0)) % 4)
					var lean := roundf(sway * (0.8 + k * 0.25) * hgt * 0.35)
					draw_line(Vector2(bx, base.y), Vector2(bx + lean, base.y - hgt), Color(col, 0.85), 1.0)
			"flower":
				var lean := roundf(sway * 2.5)
				draw_line(base, base + Vector2(lean, -7), Color(tint, 0.8), 1.0)
				draw_rect(Rect2(base + Vector2(lean - 1, -9), Vector2(2, 2)), Color(0.9, 0.85, 0.55, 0.8) if s > 0.5 else Color(0.8, 0.55, 0.7, 0.8))
			"reed":
				for k in 2:
					var hgt := 14.0 + k * 5.0 + s * 6.0
					var lean := roundf(sway * (2.0 + k) * 1.4)
					var tip := base + Vector2(k * 4.0 - 2.0 + lean, -hgt)
					draw_line(base + Vector2(k * 4.0 - 2.0, 0), tip, Color(tint, 0.85), 1.0)
					draw_rect(Rect2(tip + Vector2(-1, 0), Vector2(2, 4)), Color(0.4, 0.3, 0.2, 0.85))
			"pebble":
				draw_rect(Rect2(base + Vector2(-1, -2), Vector2(3, 2)), Color(tint.darkened(0.3), 0.7))
			"spray":
				var ph := fmod(_t * 0.4 + s * 5.0, 2.5)
				if ph < 0.8 and _wind > 0.9:
					for k in 3:
						var p := base + Vector2(k * 4.0 - 4.0 + ph * 20.0 * _wind, -ph * 16.0 + ph * ph * 18.0 - k)
						draw_rect(Rect2(p.round(), Vector2(1, 1)), Color(0.85, 0.92, 1.0, 0.5 * (1.0 - ph / 0.8)))
			"drip":
				var fall := maxf(1.0, a.y - a.top)
				var period := 2.2 + s * 2.5
				var ph := fmod(_t + s * 7.0, period)
				var dur := sqrt(fall / 300.0)
				if ph < dur:
					var y: float = a.top + 0.5 * 600.0 * ph * ph
					draw_rect(Rect2(Vector2(a.x, minf(y, a.y - 2.0)).round(), Vector2(1, 2)), Color(tint.lightened(0.2), 0.7))
				elif ph < dur + 0.35:
					var sp := (ph - dur) / 0.35
					draw_rect(Rect2(Vector2(a.x - 1 - sp * 3.0, a.y - 1 - sp * 2.0).round(), Vector2(1, 1)), Color(tint, 0.6 * (1.0 - sp)))
					draw_rect(Rect2(Vector2(a.x + 1 + sp * 3.0, a.y - 1 - sp * 2.0).round(), Vector2(1, 1)), Color(tint, 0.6 * (1.0 - sp)))
				else:
					var bead := clampf((ph - dur - 0.35) / (period - dur - 0.35), 0.0, 1.0)
					draw_rect(Rect2(Vector2(a.x, a.top), Vector2(1, 1 + roundf(bead))), Color(tint.lightened(0.2), 0.3 + 0.4 * bead))
			"web":
				var sag := 3.0 + sway * 0.6
				var top := Vector2(a.x, a.top)
				var col := Color(0.85, 0.85, 0.9, 0.22)
				draw_line(top + Vector2(-8, 0), top + Vector2(0, 6 + sag), col, 1.0)
				draw_line(top + Vector2(8, 0), top + Vector2(0, 6 + sag), col, 1.0)
				draw_line(top + Vector2(0, 6 + sag), top + Vector2(roundf(sway), 14 + sag), col, 1.0)
			"spindrift":
				for k in 4:
					var ph := fmod(_t * (0.8 + _wind * 0.6) + s * 4.0 + k * 0.27, 1.6)
					if ph < 1.1:
						var p := base + Vector2(-ph * (16.0 + 22.0 * _wind) + k * 2.0, -1.0 - sin(ph * 2.8) * (2.0 + _wind * 3.0))
						draw_rect(Rect2(p.round(), Vector2(1, 1)), Color(tint, 0.55 * (1.0 - ph / 1.1)))
			"glint":
				var tw := sin(_t * 0.9 + s * 40.0)
				if tw > 0.92:
					var g := (tw - 0.92) / 0.08
					var col := Color(0.8, 0.95, 1.0, 0.6 * g)
					var p := (base + Vector2(0, -2)).round()
					draw_rect(Rect2(p, Vector2(1, 1)), col)
					if g > 0.5:
						draw_rect(Rect2(p + Vector2(-1, 0), Vector2(3, 1)), Color(col, 0.35 * g))
						draw_rect(Rect2(p + Vector2(0, -1), Vector2(1, 3)), Color(col, 0.35 * g))
			"smoulder":
				var glow := 0.5 + 0.5 * sin(_t * (1.3 + s) + s * 9.0) * sin(_t * 0.7 + s * 3.0)
				draw_rect(Rect2(base + Vector2(-2, -1), Vector2(4, 1)), Color(0.55, 0.2, 0.08, 0.25 + 0.25 * glow))
				var ph := fmod(_t * 0.35 + s * 6.0, 3.0)
				if ph < 2.2:
					var p := base + Vector2(sin(ph * 2.0 + s * 5.0) * 2.0 + ph * _wind * 8.0, -4.0 - ph * 12.0)
					draw_rect(Rect2(p.round(), Vector2(2, 2)), Color(0.35, 0.32, 0.3, 0.18 * (1.0 - ph / 2.2)))
			"mote", "spore":
				var p := base + Vector2(sin(_t * 0.6 + s * 20.0) * 6.0, -6.0 - (0.5 + 0.5 * sin(_t * 0.4 + s * 11.0)) * 14.0)
				draw_rect(Rect2(p.round(), Vector2(1, 1)), Color(tint.lightened(0.35), 0.35 + 0.2 * sin(_t * 2.0 + s * 30.0)))


func _draw() -> void:
	if _key != null:
		_scenery()
	for p in parts:
		var fade := clampf(minf(p.age, p.life - p.age), 0.0, 1.0)
		var kind: String = p.kind
		var tex := _texture(kind)
		var m: Dictionary = _meta.get(kind + ".png", {})
		if tex != null and not m.is_empty():
			var fw := float(m.fw)
			var frames := int(m.frames)
			var f := (int(p.age * float(m.fps)) + int(p.frame0)) % maxi(1, frames)
			var a := fade * (0.55 if kind == "mist" else 1.0)
			if kind == "firefly":
				a *= 0.5 + 0.5 * sin(p.age * 3.0 + p.phase)
			draw_texture_rect_region(tex, Rect2(p.pos - Vector2(fw, float(m.fh)) * 0.5, Vector2(fw, float(m.fh))), Rect2(f * fw, 0, fw, float(m.fh)), Color(1, 1, 1, a))
		else:
			var c: Color = p.col
			if kind == "mist":
				draw_circle(p.pos, 26.0, Color(c, 0.05 * fade))
			elif kind == "firefly" or kind == "ember":
				draw_circle(p.pos, 3.0, Color(c, 0.25 * fade))
				draw_rect(Rect2(p.pos, Vector2(2, 2)), Color(c, fade))
			else:
				draw_rect(Rect2(p.pos, Vector2(2, 2)), Color(c, 0.8 * fade))
