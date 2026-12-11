extends Node2D

const Ctx = preload("res://campaign/onslaught/ctx.gd")

var arena
var shots: Array[Dictionary] = []
var _glow: Node2D


func _ready() -> void:
	_glow = Node2D.new()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	_glow.show_behind_parent = true
	_glow.draw.connect(_draw_glow)
	add_child(_glow)


func spawn(pos: Vector2, angle: float, spd: float, dmg: float, kind: String, color: Color, pierce := 0, homing := 0.0, radius := 8.0, cancels := false) -> Dictionary:
	var s := {"pos": pos, "vel": Vector2.from_angle(angle) * spd, "dmg": dmg, "kind": kind, "color": color,
		"pierce": pierce, "homing": homing, "radius": radius, "cancels": cancels, "hits": {}, "age": 0.0, "life": 2.2}
	shots.append(s)
	return s


func clear() -> void:
	shots.clear()


func step(delta: float) -> void:
	var i := shots.size() - 1
	while i >= 0:
		var s: Dictionary = shots[i]
		s.age += delta
		if float(s.homing) > 0.0 and s.age > 0.06:
			var target = arena.nearest_monster(s.pos, 520.0)
			if target:
				var want: float = (target.global_position - s.pos).angle()
				var cur: float = s.vel.angle()
				var turn := clampf(angle_difference(cur, want), -s.homing * delta, s.homing * delta)
				s.vel = s.vel.rotated(turn)
		s.pos += s.vel * delta
		var dead: bool = s.age > s.life or not arena.view_rect.grow(60.0).has_point(s.pos)
		if not dead and s.cancels:
			var gone: Array = arena.enemy_bullets.cancel_circle(s.pos, float(s.radius) + 10.0)
			for p in gone:
				arena.fx.spark(p, s.color, 1)
			if not gone.is_empty():
				arena.player.gain_meter(0.4 * gone.size())
		if not dead:
			for m in arena.monsters:
				if not m.alive or not m.targetable or s.hits.has(m.get_instance_id()):
					continue
				if s.pos.distance_to(m.global_position) <= m.radius + float(s.radius):
					s.hits[m.get_instance_id()] = true
					arena.deal_damage(m, s.dmg, s.pos - s.vel.normalized() * 20.0, 30.0, s.get("src"))
					arena.fx.impact(s.pos, s.color, s.kind)
					if int(s.pierce) <= 0:
						dead = true
						break
					s.pierce = int(s.pierce) - 1
		if dead:
			shots.remove_at(i)
		i -= 1
	queue_redraw()
	_glow.queue_redraw()


func _draw() -> void:
	var tex_map: Dictionary = Ctx.assets.bullet_tex
	for s in shots:
		var kind: String = s.kind
		var ang: float = s.vel.angle()
		match kind:
			"spear":
				draw_set_transform(s.pos, ang, Vector2(2, 2))
				var t: Texture2D = tex_map.spear
				draw_texture(t, -t.get_size() * 0.5)
			"arrow":
				draw_set_transform(s.pos, ang, Vector2.ONE)
				draw_line(Vector2(-16, 0), Vector2(10, 0), Color(0.85, 0.7, 0.45), 2.0)
				draw_colored_polygon(PackedVector2Array([Vector2(14, 0), Vector2(7, -4), Vector2(7, 4)]), Color(0.9, 0.95, 1.0))
				draw_line(Vector2(-16, 0), Vector2(-11, -4), Color(0.4, 0.9, 0.5), 2.0)
				draw_line(Vector2(-16, 0), Vector2(-11, 4), Color(0.4, 0.9, 0.5), 2.0)
			"heart_arrow":
				draw_set_transform(s.pos, ang, Vector2.ONE)
				draw_line(Vector2(-30, 0), Vector2(22, 0), Color(0.75, 1.0, 0.8), 4.0)
				draw_colored_polygon(PackedVector2Array([Vector2(30, 0), Vector2(16, -9), Vector2(16, 9)]), Color.WHITE)
			_:
				draw_set_transform(s.pos, ang, Vector2.ONE)
				var tex: Texture2D = tex_map.get(kind, tex_map.orb)
				draw_texture(tex, -tex.get_size() * 0.5, Color(s.color).lerp(Color.WHITE, 0.5))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_glow() -> void:
	var glow: Texture2D = Ctx.assets.bullet_tex.glow
	for s in shots:
		var size := 26.0 if s.kind in ["spear", "arrow"] else 40.0
		if s.kind == "heart_arrow":
			size = 90.0
		_glow.draw_texture_rect(glow, Rect2(s.pos - Vector2(size, size) * 0.5, Vector2(size, size)), false, Color(s.color, 0.55))
