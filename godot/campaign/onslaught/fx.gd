extends Node2D

const Ctx = preload("res://campaign/onslaught/ctx.gd")

var particles: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var slashes: Array[Dictionary] = []
var numbers: Array[Dictionary] = []
var lines: Array[Dictionary] = []
var _glow: Node2D
var _top: Node2D


func _ready() -> void:
	_glow = Node2D.new()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	_top = Node2D.new()
	_top.z_index = 50
	_top.draw.connect(_draw_top)
	add_child(_top)


func spark(pos: Vector2, color: Color, n := 3) -> void:
	if particles.size() > 900:
		return
	for i in n:
		var ang := randf() * TAU
		particles.append({"pos": pos, "vel": Vector2.from_angle(ang) * randf_range(60, 240), "life": randf_range(0.18, 0.4),
			"age": 0.0, "color": color, "size": randf_range(1.5, 3.5)})


func burst(pos: Vector2, color: Color, size := 30.0) -> void:
	spark(pos, color, int(size * 0.6))
	rings.append({"pos": pos, "r0": size * 0.3, "r1": size * 2.2, "age": 0.0, "life": 0.35, "color": color, "w": 4.0})


func impact(pos: Vector2, color: Color, _kind := "") -> void:
	spark(pos, color, 4)
	rings.append({"pos": pos, "r0": 4.0, "r1": 22.0, "age": 0.0, "life": 0.16, "color": color, "w": 2.0})


func shockwave(pos: Vector2, radius: float, color: Color) -> void:
	rings.append({"pos": pos, "r0": 10.0, "r1": radius, "age": 0.0, "life": 0.45, "color": color, "w": 10.0})
	rings.append({"pos": pos, "r0": 5.0, "r1": radius * 0.7, "age": 0.0, "life": 0.35, "color": Color.WHITE, "w": 4.0})
	spark(pos, color, 30)


func damage_number(pos: Vector2, dmg: float, big := false) -> void:
	if numbers.size() > 60:
		numbers.pop_front()
	numbers.append({"pos": pos, "text": str(int(round(dmg))), "age": 0.0, "life": 0.6, "big": big})


func text_pop(pos: Vector2, text: String, color: Color, life := 1.0) -> void:
	numbers.append({"pos": pos, "text": text, "age": 0.0, "life": life, "big": true, "color": color})


func slash(origin: Vector2, angle: float, rng: float, arc_deg: float, color: Color, big := false) -> void:
	slashes.append({"origin": origin, "angle": angle, "range": rng, "arc": deg_to_rad(arc_deg), "age": 0.0,
		"life": 0.16 if not big else 0.22, "color": color, "big": big})


func slash_line(a: Vector2, b: Vector2, color: Color) -> void:
	lines.append({"a": a, "b": b, "age": 0.0, "life": 0.3, "color": color, "w": 14.0})


func telegraph(a: Vector2, b: Vector2, life: float, color: Color, owner: Object = null) -> void:
	lines.append({"a": a, "b": b, "age": 0.0, "life": life, "color": color, "w": 3.0, "warn": true, "owner": owner})


func clear_telegraphs(owner: Object) -> void:
	for i in range(lines.size() - 1, -1, -1):
		if lines[i].get("owner") == owner:
			lines.remove_at(i)


func anim_fx(pos: Vector2, id: String, scale_f := 2.0, flip := false) -> void:
	var d: Dictionary = Ctx.assets.fx(id)
	var s := Sprite2D.new()
	s.texture = Ctx.assets.tex(d.path)
	s.hframes = int(d.frames)
	s.position = pos
	s.scale = Vector2(-scale_f if flip else scale_f, scale_f)
	s.z_index = 30
	add_child(s)
	var tw := s.create_tween()
	tw.tween_property(s, "frame", int(d.frames) - 1, maxf(0.15, int(d.frames) * 0.06)).from(0)
	tw.tween_callback(s.queue_free)


func ghost(src, color: Color, at = null) -> void:
	var inner: Sprite2D = src._sprite
	var pivot: Node2D = src._pivot
	var g := Sprite2D.new()
	g.texture = inner.texture
	g.hframes = inner.hframes
	g.frame = inner.frame
	g.centered = false
	g.position = inner.position
	var holder := Node2D.new()
	holder.global_position = at if at != null else src.global_position
	holder.scale = pivot.scale
	holder.modulate = Color(color.r, color.g, color.b, 0.55)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	g.material = mat
	holder.add_child(g)
	add_child(holder)
	var tw := holder.create_tween()
	tw.tween_property(holder, "modulate:a", 0.0, 0.25)
	tw.tween_callback(holder.queue_free)


func screen_flash(color: Color) -> void:
	Ctx.game.arena.hud.flash(color)


func clear() -> void:
	particles.clear()
	rings.clear()
	slashes.clear()
	numbers.clear()
	lines.clear()


func step(delta: float) -> void:
	for arr in [particles, rings, slashes, numbers, lines]:
		var i: int = arr.size() - 1
		while i >= 0:
			var p: Dictionary = arr[i]
			p.age += delta
			if p.age >= p.life:
				arr.remove_at(i)
			i -= 1
	for p in particles:
		p.pos += p.vel * delta
		p.vel *= 1.0 - minf(1.0, delta * 4.0)
	for n in numbers:
		n.pos.y -= 40.0 * delta
	queue_redraw()
	_glow.queue_redraw()
	_top.queue_redraw()


func _draw() -> void:
	for l in lines:
		if l.get("warn", false):
			var t: float = l.age / l.life
			var a := 0.35 + 0.45 * (0.5 + 0.5 * sin(l.age * 50.0))
			draw_line(l.a, l.b, Color(l.color, a * (1.0 - t * 0.3)), 2.0 + 6.0 * t)


func _draw_glow() -> void:
	var glow: Texture2D = Ctx.assets.bullet_tex.glow
	for p in particles:
		var t: float = 1.0 - p.age / p.life
		var s: float = p.size * 4.0
		_glow.draw_texture_rect(glow, Rect2(p.pos - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(p.color, t))
	for r in rings:
		var t2: float = r.age / r.life
		var rad: float = lerpf(r.r0, r.r1, 1.0 - pow(1.0 - t2, 3.0))
		_glow.draw_arc(r.pos, rad, 0, TAU, 48, Color(r.color, 1.0 - t2), r.w * (1.0 - t2) + 1.0)
	for s2 in slashes:
		var t3: float = s2.age / s2.life
		var pts := PackedVector2Array()
		var steps := 18
		var half: float = s2.arc * 0.5
		var r_out: float = s2.range
		var r_in: float = s2.range * lerpf(0.35, 0.85, t3)
		var sweep := lerpf(0.55, 1.0, minf(1.0, t3 * 3.0))
		for k in steps + 1:
			var a: float = s2.angle - half + s2.arc * sweep * k / steps
			pts.append(s2.origin + Vector2.from_angle(a) * r_out)
		for k in range(steps, -1, -1):
			var a2: float = s2.angle - half + s2.arc * sweep * k / steps
			pts.append(s2.origin + Vector2.from_angle(a2) * r_in)
		_glow.draw_colored_polygon(pts, Color(s2.color, 0.75 * (1.0 - t3)))
	for l in lines:
		if not l.get("warn", false):
			var t4: float = l.age / l.life
			_glow.draw_line(l.a, l.b, Color(l.color, 1.0 - t4), l.w * (1.0 - t4) + 1.0)
			_glow.draw_line(l.a, l.b, Color(1, 1, 1, 1.0 - t4), 3.0)


func _draw_top() -> void:
	var font: Font = Ctx.assets.ui_bold
	for n in numbers:
		var t: float = n.age / n.life
		var col: Color = n.get("color", Color(1, 0.95, 0.6) if n.big else Color(1, 1, 1))
		var size := 16 if n.big else 8
		var a := 1.0 - maxf(0.0, t - 0.6) / 0.4
		var w := font.get_string_size(n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		_top.draw_string_outline(font, n.pos - Vector2(w * 0.5, 0), n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, a))
		_top.draw_string(font, n.pos - Vector2(w * 0.5, 0), n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(col, a))
