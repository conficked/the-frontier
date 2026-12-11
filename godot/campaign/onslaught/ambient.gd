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
}

var world
var parts: Array[Dictionary] = []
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


func _process(delta: float) -> void:
	if world == null or world.hunter == null or not (world.mode == "field" or world.mode == "camp"):
		if not parts.is_empty():
			parts.clear()
			queue_redraw()
		return
	var key = "camp" if world.mode == "camp" else world.region_i
	var view: Rect2 = world.view_rect
	if world.mode == "camp":
		var half: Vector2 = Vector2(480, 270) / world.camera.zoom
		view = Rect2(world.camera.position - half, half * 2.0)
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
		p.pos += (p.vel + Vector2(sin(p.age * p.wob + p.phase) * p.sway, 0)) * delta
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


func _draw() -> void:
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
