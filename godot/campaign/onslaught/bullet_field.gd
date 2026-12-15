extends Node2D

signal grazed(pos: Vector2)
signal player_hit(pos: Vector2)

const Ctx = preload("res://campaign/onslaught/ctx.gd")
const Art = preload("res://campaign/onslaught/projectile_art.gd")

const NONE := 0
const STOPGO := 1
const MINE := 2
const WAVE := 3
const UNDERTOW := 4

const HIT_RADIUS := {"slag": 7.0, "tithe_blade": 5.0, "tithe_seal": 7.0, "orb": 6.0, "big": 13.0, "rice": 5.0, "star": 7.0, "fire": 6.0,
	"arrow_soldier": 5.0, "arrow_elf": 5.0, "arrow_bone": 5.0, "arrow_demon": 6.0, "cannonball": 11.0,
	"spear": 6.0, "rock": 7.0, "boulder": 13.0, "axe": 8.0, "bone": 7.0, "spore": 6.0, "glob": 6.0,
	"blood": 6.0, "lava": 6.0, "ice": 5.0, "horn": 7.0, "arrow": 5.0, "arcane": 6.0, "spectral": 6.0}
const DRAW_SIZE := {"orb": 16.0, "big": 32.0, "rice": 20.0, "star": 20.0, "fire": 22.0,
	"arrow_soldier": 32.0, "arrow_elf": 32.0, "arrow_bone": 32.0, "arrow_demon": 32.0, "cannonball": 32.0,
	"spear": 24.0, "rock": 20.0, "boulder": 32.0, "axe": 24.0, "bone": 22.0, "spore": 16.0, "glob": 18.0,
	"blood": 18.0, "lava": 18.0, "ice": 20.0, "arcane": 18.0, "spectral": 20.0}
const ROTATES := {"rice": true, "fire": true, "arrow_soldier": true, "arrow_elf": true, "arrow_bone": true,
	"arrow_demon": true, "star": true, "spear": true, "glob": true, "blood": true, "lava": true, "ice": true}
# Thrown objects tumble end over end instead of facing their flight.
const SPIN := {"rock": 5.0, "boulder": 3.0, "axe": 13.0, "bone": 11.0}
# Solid objects, not magic: they get only a faint halo for readability.
const PHYSICAL := {"arrow_soldier": true, "arrow_elf": true, "arrow_bone": true, "arrow_demon": true, "cannonball": true,
	"spear": true, "rock": true, "boulder": true, "axe": true, "bone": true, "horn": true, "arrow": true}
const HEAVY := {"big": true, "cannonball": true, "boulder": true}


class Bullet:
	var pos: Vector2
	var vel: Vector2
	var accel: float
	var max_speed: float
	var turn: float
	var kind: String
	var color: Color
	var radius: float
	var age: float
	var life: float
	var grazed: bool
	var cancel: bool
	var script_id: int
	var t1: float
	var t2: float
	var s_speed: float
	var s_n: int
	var spin: float
	var delay: float
	var grav: float
	var origin: Vector2
	var shooter


class Beam:
	var origin: Vector2
	var angle: float
	var length: float
	var width: float
	var warn: float
	var dur: float
	var turn: float
	var t: float
	var color: Color
	var owner: Node2D
	var offset: float


var bullets: Array[Bullet] = []
var beams: Array[Beam] = []
var _pool: Array[Bullet] = []
var bounds := Rect2(-80, -80, 1440, 880)
var player: Node2D
# The monster whose pattern is spawning bullets right now; stamped on each bullet as its shooter.
var firing = null
var speed_mult := 1.0
var _glow: Node2D
var _time := 0.0


func _ready() -> void:
	_glow = Node2D.new()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	_glow.show_behind_parent = true
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func spawn(pos: Vector2, angle: float, spd: float, kind: String, color: Color) -> Bullet:
	var b: Bullet = _pool.pop_back() if not _pool.is_empty() else Bullet.new()
	b.pos = pos
	b.vel = Vector2.from_angle(angle) * spd * speed_mult
	b.accel = 0.0
	b.max_speed = 2000.0
	b.turn = 0.0
	b.kind = kind
	b.color = color
	b.radius = HIT_RADIUS.get(kind, 6.0)
	b.age = 0.0
	b.life = 14.0
	b.grazed = false
	b.cancel = not HEAVY.has(kind)
	b.grav = 0.0
	b.script_id = NONE
	b.t1 = 0.0
	b.t2 = 0.0
	b.s_speed = 0.0
	b.s_n = 0
	b.spin = 0.0
	b.delay = 0.0
	b.origin = pos
	b.shooter = firing
	bullets.append(b)
	return b


func spawn_beam(owner: Node2D, angle: float, length: float, width: float, warn: float, dur: float, turn: float, color: Color, offset := 0.0) -> Beam:
	var bm := Beam.new()
	bm.owner = owner
	bm.origin = owner.global_position
	bm.angle = angle
	bm.length = length
	bm.width = width
	bm.warn = warn
	bm.dur = dur
	bm.turn = turn
	bm.t = 0.0
	bm.color = color
	bm.offset = offset
	beams.append(bm)
	Ctx.audio.sfx("laser_charge", -6.0, 1.0, 0.05, 0.2)
	return bm


func clear_all(to_sparks := true) -> int:
	var n := bullets.size()
	if to_sparks and Ctx.game and Ctx.game.arena:
		for b in bullets:
			Ctx.game.arena.fx.spark(b.pos, b.color, 2)
	_pool.append_array(bullets)
	bullets.clear()
	beams.clear()
	return n


func cancel_circle(center: Vector2, r: float, include_heavy := false) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var r2 := r * r
	var i := bullets.size() - 1
	while i >= 0:
		var b := bullets[i]
		if (b.cancel or include_heavy) and b.pos.distance_squared_to(center) <= r2:
			out.append(b.pos)
			_remove(i)
		i -= 1
	return out


func cancel_arc(center: Vector2, dir: float, r: float, arc_deg: float, include_heavy := false, limit := -1) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var r2 := r * r
	var half := deg_to_rad(arc_deg) * 0.5
	var hits: Array[int] = []
	var i := bullets.size() - 1
	while i >= 0:
		var b := bullets[i]
		if b.cancel or include_heavy:
			var d := b.pos - center
			if d.length_squared() <= r2 and absf(angle_difference(dir, d.angle())) <= half:
				if limit < 0:
					out.append(b.pos)
					_remove(i)
				else:
					hits.append(i)
		i -= 1
	if limit < 0 or hits.is_empty():
		return out
	if hits.size() > limit:
		hits.sort_custom(func(a: int, c: int): return bullets[a].pos.distance_squared_to(center) < bullets[c].pos.distance_squared_to(center))
		hits.resize(limit)
		hits.sort()
		hits.reverse()
	# Descending order keeps swap-removal from moving a pending index.
	for j in hits:
		out.append(bullets[j].pos)
		_remove(j)
	return out


func take_in_circle(center: Vector2, r: float) -> Array[Bullet]:
	var out: Array[Bullet] = []
	var r2 := r * r
	var i := bullets.size() - 1
	while i >= 0:
		var b := bullets[i]
		if b.pos.distance_squared_to(center) <= r2:
			out.append(b)
			bullets.remove_at(i)
		i -= 1
	return out


func _remove(i: int) -> void:
	var last := bullets.size() - 1
	var b := bullets[i]
	if i != last:
		bullets[i] = bullets[last]
	bullets.remove_at(last)
	_pool.append(b)


func step(delta: float) -> void:
	_time += delta
	var ppos := Vector2(-9999, -9999)
	var hit_r := 0.0
	var graze_r := 0.0
	var vulnerable := false
	if player and player.alive:
		ppos = player.global_position
		hit_r = player.hit_radius
		graze_r = player.graze_radius
		vulnerable = player.is_vulnerable()
	var hit_at := Vector2.INF
	var grazes: Array[Vector2] = []
	var i := bullets.size() - 1
	while i >= 0:
		var b := bullets[i]
		b.age += delta
		if b.delay > 0.0:
			b.delay -= delta
			i -= 1
			continue
		match b.script_id:
			STOPGO:
				if b.age < b.t1:
					b.vel = b.vel.lerp(Vector2.ZERO, clampf(delta * 3.2, 0.0, 1.0))
				elif b.age < b.t1 + b.t2:
					b.vel = Vector2.ZERO
				elif b.s_speed > 0.0:
					var aim := (ppos - b.pos).angle() if player and player.alive else b.vel.angle()
					b.vel = Vector2.from_angle(aim) * b.s_speed
					b.s_speed = 0.0
					b.accel = 120.0
			MINE:
				b.vel = b.vel.lerp(Vector2.ZERO, clampf(delta * 2.2, 0.0, 1.0))
				if b.age >= b.t1:
					var n := b.s_n
					var base := randf() * TAU
					for k in n:
						spawn(b.pos, base + TAU * k / n, b.s_speed, "fire", b.color).shooter = b.shooter
					if Ctx.game and Ctx.game.arena:
						Ctx.game.arena.fx.burst(b.pos, b.color, 18.0)
					Ctx.audio.sfx("shot_big", -8.0)
					_remove(i)
					i -= 1
					continue
			UNDERTOW:
				if b.age >= b.t1:
					b.vel = -b.vel * 1.35
					b.script_id = NONE
			WAVE:
				b.vel = b.vel.rotated(cos(b.age * b.t1) * b.t2 * delta)
		if b.grav != 0.0:
			b.vel.y += b.grav * delta
		if b.turn != 0.0:
			b.vel = b.vel.rotated(b.turn * delta)
		if b.accel != 0.0:
			var spd := clampf(b.vel.length() + b.accel * delta, 0.0, b.max_speed)
			b.vel = b.vel.normalized() * spd if b.vel.length_squared() > 0.0001 else Vector2.ZERO
		b.pos += b.vel * delta
		if b.spin != 0.0:
			b.t2 += b.spin * delta
		if b.age > b.life or not bounds.has_point(b.pos):
			_remove(i)
			i -= 1
			continue
		var d2 := b.pos.distance_squared_to(ppos)
		if not b.grazed and d2 <= (graze_r + b.radius) * (graze_r + b.radius):
			b.grazed = true
			grazes.append(b.pos)
		if vulnerable and d2 <= (hit_r + b.radius) * (hit_r + b.radius):
			hit_at = b.pos
			_remove(i)
			vulnerable = false
		i -= 1
	for g in grazes:
		grazed.emit(g)
	if hit_at != Vector2.INF:
		player_hit.emit(hit_at)
		vulnerable = false
	_step_beams(delta, ppos, hit_r, vulnerable)
	queue_redraw()
	_glow.queue_redraw()


func _step_beams(delta: float, ppos: Vector2, hit_r: float, vulnerable: bool) -> void:
	var i := beams.size() - 1
	while i >= 0:
		var bm := beams[i]
		bm.t += delta
		if is_instance_valid(bm.owner):
			bm.origin = bm.owner.global_position
		if bm.t > bm.warn:
			bm.angle += deg_to_rad(bm.turn) * delta
			if bm.t - delta <= bm.warn:
				Ctx.audio.sfx("laser_fire", -4.0, 1.0, 0.05, 0.15)
				if Ctx.game and Ctx.game.arena:
					Ctx.game.arena.shake(5.0)
		# A beam ends with its caster, like the caster's emitters; a freed owner can compare equal to null.
		if bm.t > bm.warn + bm.dur or not is_instance_valid(bm.owner) or bm.owner.get("alive") == false:
			beams.remove_at(i)
			i -= 1
			continue
		if bm.t > bm.warn and vulnerable:
			var start := bm.origin + Vector2.from_angle(bm.angle) * bm.offset
			var dir := Vector2.from_angle(bm.angle)
			var rel := ppos - start
			var along := clampf(rel.dot(dir), 0.0, bm.length)
			var closest := start + dir * along
			if closest.distance_to(ppos) <= bm.width * 0.42 + hit_r:
				player_hit.emit(ppos)
				vulnerable = false
		i -= 1


func _bullet_size(b: Bullet) -> float:
	return DRAW_SIZE.get(b.kind, 16.0) * _heavy_scale(b)


# A themed look carrying a bigger balance hitbox (e.g. an ice shard fired as "big") is drawn up to that hitbox.
func _heavy_scale(b: Bullet) -> float:
	return clampf(b.radius / float(HIT_RADIUS.get(b.kind, b.radius)), 1.0, 2.2)


func _draw() -> void:
	var tex_map: Dictionary = Ctx.assets.bullet_tex
	for bm in beams:
		var start := bm.origin + Vector2.from_angle(bm.angle) * bm.offset
		var end := start + Vector2.from_angle(bm.angle) * bm.length
		if bm.t < bm.warn:
			var progress := bm.t / bm.warn
			draw_line(start, end, Color(0.04, 0.02, 0.05, 0.55), bm.width * 0.84)
			draw_line(start, end, Color(bm.color.lerp(Color.WHITE, progress), 0.65 + 0.35 * progress), 2.0)
		else:
			var fade := clampf(minf(bm.t - bm.warn, bm.warn + bm.dur - bm.t) * 10.0, 0.0, 1.0)
			draw_line(start, end, Color(bm.color, 0.65), bm.width * 0.84)
			draw_line(start, end, Color(1, 1, 1, fade), bm.width * 0.35)
	var pulse := 0.5 + 0.5 * sin(_time * 18.0)
	for b in bullets:
		if b.delay > 0.0:
			var tr := b.radius + 2.0 + 3.0 * minf(b.delay, 1.0)
			draw_arc(b.pos, tr, 0, TAU, 12, Color(0.03, 0.02, 0.04, 0.8), 3.0)
			draw_arc(b.pos, tr, 0, TAU, 12, Color(b.color.lerp(Color.WHITE, 0.5 * pulse), 0.95), 1.0)
			draw_rect(Rect2(b.pos - Vector2(1, 1), Vector2(2, 2)), Color(1, 1, 1, 0.9))
		if b.script_id == UNDERTOW and b.age >= b.t1 - 0.28:
			draw_line(b.pos, b.pos - b.vel.normalized() * 26.0, Color("#89eaff"), 2.0)
		if b.script_id == STOPGO and b.s_speed > 0.0 and b.age >= b.t1 and player and player.alive:
			var aim := b.pos.direction_to(player.global_position)
			draw_line(b.pos, b.pos + aim * 22.0, Color(1, 0.78, 0.3, 0.9), 2.0)
	for b in bullets:
		if b.delay > 0.0:
			continue
		if Art.has(b.kind):
			var t: Texture2D = Art.tex(b.kind, b.color)
			var a := 0.0
			var sy := Art.SCALE
			if Art.FACES.has(b.kind):
				a = b.vel.angle()
				if Art.MIRROR.has(b.kind) and b.vel.x < 0.0:
					sy = -sy
			elif SPIN.has(b.kind):
				a = b.age * float(SPIN[b.kind]) * (1.0 if b.vel.x >= 0.0 else -1.0)
			elif Art.SPINS.has(b.kind):
				a = b.age * float(Art.SPINS[b.kind])
			var k := _heavy_scale(b)
			draw_set_transform(b.pos, a, Vector2(Art.SCALE, sy) * k)
			draw_texture(t, -t.get_size() * 0.5)
			continue
		var tex: Texture2D = tex_map.get(b.kind)
		if tex == null:
			tex = Art.tex("orb", b.color)
			draw_set_transform(b.pos, 0.0, Vector2(Art.SCALE, Art.SCALE))
			draw_texture(tex, -tex.get_size() * 0.5)
			continue
		var ang := b.vel.angle() if ROTATES.has(b.kind) else b.age * 6.0
		if SPIN.has(b.kind):
			ang = b.age * float(SPIN[b.kind]) * (1.0 if b.vel.x >= 0.0 else -1.0)
		elif b.kind == "spore":
			ang = sin(b.age * 3.0 + b.pos.x) * 0.4
		if b.kind == "arrow_demon":
			ang += PI
		var sc := 1.6 * _heavy_scale(b)
		draw_set_transform(b.pos, ang, Vector2(sc, sc))
		draw_texture(tex, -tex.get_size() * 0.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_glow() -> void:
	var glow: Texture2D = Ctx.assets.bullet_tex.glow
	for bm in beams:
		var start := bm.origin + Vector2.from_angle(bm.angle) * bm.offset
		var end := start + Vector2.from_angle(bm.angle) * bm.length
		if bm.t >= bm.warn:
			var fade := clampf(minf(bm.t - bm.warn, bm.warn + bm.dur - bm.t) * 10.0, 0.0, 1.0)
			_glow.draw_line(start, end, Color(bm.color, 0.85 * fade), bm.width)
			_glow.draw_line(start, end, Color(bm.color, 0.35 * fade), bm.width * 2.2)
		else:
			var grow := bm.t / maxf(bm.warn, 0.01)
			_glow.draw_line(start, end, Color(bm.color, 0.12 + 0.2 * grow), bm.width * grow)
	for b in bullets:
		if b.delay > 0.0 or PHYSICAL.has(b.kind):
			continue
		var s := _bullet_size(b) * 1.1
		_glow.draw_texture_rect(glow, Rect2(b.pos - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(b.color, 0.3))
