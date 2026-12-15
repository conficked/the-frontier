extends Node2D

const Ctx = preload("res://campaign/onslaught/ctx.gd")
const Monster = preload("res://campaign/onslaught/monster.gd")
const ArtFx = preload("res://campaign/onslaught/art_fx.gd")
const P := ArtFx.P

var arena
var shots: Array[Dictionary] = []
var _glow: Node2D
var _art: Node2D


func _ready() -> void:
	_glow = Node2D.new()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	_glow.show_behind_parent = true
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	_art = Node2D.new()
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_art.draw.connect(_draw_art)
	add_child(_art)


func spawn(pos: Vector2, angle: float, spd: float, dmg: float, kind: String, color: Color, pierce := 0, homing := 0.0, radius := 8.0, cancels := false) -> Dictionary:
	var s := {"pos": pos, "vel": Vector2.from_angle(angle) * spd, "dmg": dmg, "kind": kind, "color": color,
		"pierce": pierce, "homing": homing, "radius": radius, "cancels": cancels, "hits": {}, "age": 0.0, "life": 2.2}
	shots.append(s)
	return s


# Hunter's Art shots keep their kind for damage routing and draw as a bespoke pixel projectile.
func dress(s: Dictionary, look: String) -> Dictionary:
	s.look = look
	s.trail = []
	return s


func clear() -> void:
	shots.clear()


func step(delta: float) -> void:
	var i := shots.size() - 1
	while i >= 0:
		var s: Dictionary = shots[i]
		s.age += delta
		if float(s.homing) > 0.0 and s.age > 0.06:
			var target = s.get("target")
			if not is_instance_valid(target) or not target.alive or not target.targetable:
				target = arena.nearest_monster(s.pos, 520.0)
				# Keep the new lock so the shot doesn't swing between two near-equal foes every frame.
				s.target = target
			if target:
				var want: float = (target.global_position - s.pos).angle()
				var cur: float = s.vel.angle()
				var turn := clampf(angle_difference(cur, want), -s.homing * delta, s.homing * delta)
				s.vel = s.vel.rotated(turn)
		s.pos += s.vel * delta
		if s.has("look"):
			var trail: Array = s.trail
			trail.append(s.pos)
			if trail.size() > 10:
				trail.pop_front()
			if s.has("ground") and not s.get("sunk", false) and s.pos.y >= s.ground.y:
				s.sunk = true # Hidden below the surface; the shot itself flies on unchanged.
				arena.art_fx.pike_embed(s.ground, s.vel.angle())
		var dead: bool = s.age > s.life or not arena.view_rect.grow(60.0).has_point(s.pos)
		# A companion's shot outlives a band change; deal_damage would read the freed shooter.
		if s.has("src") and not is_instance_valid(s.src):
			dead = true
		if not dead and arena.mode == "camp":
			dead = arena.refuge.drill.hit(Rect2(s.pos - Vector2.ONE * s.radius, Vector2.ONE * s.radius * 2), s.dmg)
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
					arena.deal_damage(m, s.dmg, s.pos - s.vel.normalized() * 20.0, float(s.get("knock", 30.0)), s.get("src"), false, Monster.shot_attack(s.kind))
					if s.has("look"):
						arena.art_fx.hit(s)
					else:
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
	_art.queue_redraw()


func _draw() -> void:
	var tex_map: Dictionary = Ctx.assets.bullet_tex
	for s in shots:
		if s.has("look"):
			continue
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
		if s.has("look"):
			continue
		var size := 26.0 if s.kind in ["spear", "arrow"] else 40.0
		if s.kind == "heart_arrow":
			size = 90.0
		_glow.draw_texture_rect(glow, Rect2(s.pos - Vector2(size, size) * 0.5, Vector2(size, size)), false, Color(s.color, 0.55))


func _draw_art() -> void:
	var crowded := shots.size() > 120
	for s in shots:
		if not s.has("look"):
			continue
		var pos: Vector2 = s.pos
		var ang: float = s.vel.angle()
		match String(s.look):
			"pike":
				if s.get("sunk", false):
					# Spectral continuation below the ledge so its piercing hits stay readable.
					var flick := 0.75 + 0.25 * sin(float(s.age) * 40.0)
					var wisps := _walk(s, 8.0, 8)
					for k in wisps.size():
						if wisps[k].y >= s.ground.y and (k + int(s.age * 30.0)) % 2 == 0:
							_cell(wisps[k], Color(1.0, 0.82, 0.3, 0.6 * flick * (1.0 - float(k) / wisps.size())))
					_sprite(ArtFx.tex("pike"), pos, ang, 20.0, Color(1.0, 0.85, 0.35, 0.55 * flick))
					continue
				var motes := _walk(s, 10.0, 6)
				for k in motes.size():
					if (k + int(s.age * 24.0)) % 2 == 0:
						_cell(motes[k], Color(1, 0.9, 0.55, 0.8 * (1.0 - float(k) / motes.size())))
				_sprite(ArtFx.tex("pike"), pos, ang, 20.0)
			"star":
				var trail := _walk(s, P, 26)
				for k in trail.size():
					var t := float(k) / trail.size()
					_cell(trail[k], Color(Color(0.85, 1.0, 0.9).lerp(Color(0.1, 0.6, 0.35), t), 0.9 * (1.0 - t)))
				_sprite(ArtFx.tex("star"), pos, ang, 11.0)
			"comet":
				# Starts as an arcane mote, then catches fire on the way back.
				var fire_k := clampf((float(s.age) - 0.12) / 0.16, 0.0, 1.0)
				var tail := _walk(s, P, 7 if crowded else 14)
				var side := Vector2.from_angle(ang + PI * 0.5) * P
				for k in tail.size():
					var t := float(k) / tail.size()
					var fire := Color(1, 0.85, 0.4).lerp(Color(0.75, 0.15, 0.05), t)
					if t > 0.7:
						fire = fire.lerp(Color(0.3, 0.27, 0.27), (t - 0.7) / 0.3)
					var c := Color(0.85, 0.7, 1.0).lerp(Color(0.4, 0.2, 0.8), t).lerp(fire, fire_k)
					c.a = 1.0 - t
					var wob := side * float((k * 7 + int(s.age * 30.0)) % 3 - 1) if t > 0.3 else Vector2.ZERO
					_cell(tail[k] + wob, c, 2 if t < 0.25 else 1)
				if fire_k < 1.0:
					_cell(pos - Vector2(P, P), Color(0.85, 0.65, 1.0, 1.0 - fire_k), 2)
				if fire_k > 0.0:
					_sprite(ArtFx.tex("comet"), pos, ang, 2.5, Color(1, 1, 1, fire_k))


# Points spaced along the shot's recent path, newest first.
func _walk(s: Dictionary, spacing: float, limit: int) -> Array:
	var out: Array = []
	var pts: Array = s.trail
	var a: Vector2 = s.pos
	var carry := 0.0
	for k in range(pts.size() - 1, -1, -1):
		var b: Vector2 = pts[k]
		var seg := a.distance_to(b)
		var d := spacing - carry
		while d <= seg and out.size() < limit:
			out.append(a.lerp(b, d / seg))
			d += spacing
		carry = seg - (d - spacing)
		a = b
		if out.size() >= limit:
			break
	return out


func _cell(p: Vector2, c: Color, n := 1) -> void:
	_art.draw_rect(Rect2((p / P).floor() * P, Vector2(P * n, P * n)), c)


func _sprite(t: Texture2D, pos: Vector2, ang: float, anchor: float, mod := Color.WHITE) -> void:
	_art.draw_set_transform((pos / P).floor() * P, ang, Vector2(P, P))
	_art.draw_texture(t, Vector2(-anchor, -t.get_height() * 0.5), mod)
	_art.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
