extends RefCounted

const Ctx = preload("res://campaign/onslaught/ctx.gd")
const BulletField = preload("res://campaign/onslaught/bullet_field.gd")


class Emitter:
	var owner: Node2D
	var a: Dictionary
	var t := 0.0
	var acc := 0.0
	var angle := 0.0
	var dur := 1.0
	var rate := 0.1
	var shots := 0
	var done := false


static func color_for(arena, a: Dictionary) -> Color:
	var cols: Array = arena.bullet_colors
	if a.has("col"):
		return cols[int(a.col)]
	var kind: String = a.get("kind", "orb")
	return cols[1] if kind == "big" or kind == "star" else cols[0]


static func density(arena, n: int) -> int:
	var crowd: float = clampf(1.0 - (arena.enemy_bullets.bullets.size() - 300) / 300.0, 0.35, 1.0)
	return maxi(1, int(round(n * arena.density * crowd)))


static func fire(arena, a: Dictionary, owner: Node2D) -> float:
	# Fires pattern `a` from `owner`. Returns how long the pattern keeps the owner busy.
	var field: BulletField = arena.enemy_bullets
	var origin: Vector2 = owner.global_position
	var target: Vector2 = arena.player.global_position if arena.player else origin + Vector2(0, 100)
	var aim := (target - origin).angle()
	var kind: String = a.get("kind", "orb")
	var col := color_for(arena, a)
	var spd: float = float(a.get("spd", 160.0))
	var p: String = a.p
	match p:
		"aimed":
			var n := int(a.get("n", 1))
			var spread := deg_to_rad(float(a.get("spread", 0.0)))
			if int(a.get("repeat", 1)) > 1:
				_emit(arena, owner, a, "repeat", float(a.get("time", 1.5)) * 0.7, float(a.get("time", 1.5)) * 0.7 / int(a.repeat))
				return float(a.get("time", 1.5))
			for i in n:
				var off := 0.0 if n == 1 else lerpf(-spread * 0.5, spread * 0.5, float(i) / (n - 1))
				field.spawn(origin, aim + off, spd, kind, col)
			Ctx.audio.sfx("shot_small", -10.0)
			return 0.35
		"ring":
			var n := density(arena, int(a.get("n", 12)))
			var base := randf() * TAU
			for i in n:
				field.spawn(origin, base + TAU * i / n, spd, kind, col)
			if a.get("twin", false):
				for i in n:
					field.spawn(origin, base + TAU * (i + 0.5) / n, spd * 0.7, kind, arena.bullet_colors[1])
			Ctx.audio.sfx("shot_ring", -10.0)
			return 0.4
		"shotgun":
			if int(a.get("repeat", 1)) > 1:
				_emit(arena, owner, a, "repeat", float(a.get("time", 1.5)) * 0.7, float(a.get("time", 1.5)) * 0.7 / int(a.repeat))
				return float(a.get("time", 1.5))
			var n := density(arena, int(a.get("n", 8)))
			var spread := deg_to_rad(float(a.get("spread", 40.0)))
			for i in n:
				field.spawn(origin, aim + randf_range(-spread, spread) * 0.5, spd * randf_range(0.7, 1.15), kind, col)
			Ctx.audio.sfx("shot_big", -10.0)
			return 0.45
		"flower":
			var rings := int(a.get("rings", 3))
			var n := density(arena, int(a.get("n", 16)))
			var base := randf() * TAU
			for r in rings:
				var s := spd * (1.0 - 0.14 * r)
				for i in n:
					field.spawn(origin, base + TAU * (i + 0.5 * (r % 2)) / n, s, kind, arena.bullet_colors[r % 2])
			Ctx.audio.sfx("shot_ring", -8.0, 0.8)
			return 0.6
		"wave_ring":
			if int(a.get("repeat", 1)) > 1:
				_emit(arena, owner, a, "repeat", float(a.get("time", 2.0)) * 0.7, float(a.get("time", 2.0)) * 0.7 / int(a.repeat))
				return float(a.get("time", 2.0))
			var n := density(arena, int(a.get("n", 20)))
			var base := randf() * TAU
			for i in n:
				var b = field.spawn(origin, base + TAU * i / n, spd, kind, col)
				b.script_id = BulletField.WAVE
				b.t1 = 4.0
				b.t2 = 1.6 if i % 2 == 0 else -1.6
			Ctx.audio.sfx("shot_ring", -8.0, 1.2)
			return 0.5
		"petal":
			if int(a.get("repeat", 1)) > 1:
				_emit(arena, owner, a, "repeat", float(a.get("time", 2.0)) * 0.75, float(a.get("time", 2.0)) * 0.75 / int(a.repeat))
				return float(a.get("time", 2.0))
			var n := density(arena, int(a.get("n", 30)))
			var base := randf() * TAU
			for i in n:
				var b = field.spawn(origin, base + TAU * i / n, spd, kind, arena.bullet_colors[i % 2])
				b.turn = 0.9 if i % 2 == 0 else -0.9
			Ctx.audio.sfx("shot_ring", -8.0, 0.9)
			return 0.5
		"stopgo":
			if int(a.get("repeat", 1)) > 1:
				_emit(arena, owner, a, "repeat", float(a.get("time", 2.0)) * 0.6, float(a.get("time", 2.0)) * 0.6 / int(a.repeat))
				return float(a.get("time", 2.0))
			var n := density(arena, int(a.get("n", 16)))
			var base := randf() * TAU
			for i in n:
				var b = field.spawn(origin, base + TAU * i / n, spd * 1.3, kind, col)
				b.script_id = BulletField.STOPGO
				b.t1 = 0.75
				b.t2 = 0.35 + 0.02 * i
				b.s_speed = spd
			Ctx.audio.sfx("shot_ring", -8.0, 1.4)
			return 0.6
		"rain":
			_emit(arena, owner, a, "rain", float(a.get("time", 2.5)) * 0.85, float(a.get("time", 2.5)) * 0.85 / maxf(1.0, density(arena, int(a.get("n", 40)))))
			return float(a.get("time", 2.5))
		"wall":
			if int(a.get("repeat", 1)) > 1:
				_emit(arena, owner, a, "repeat", float(a.get("time", 2.4)) * 0.75, float(a.get("time", 2.4)) * 0.75 / int(a.repeat))
				return float(a.get("time", 2.4))
			_wall(arena, a, col)
			return 0.8
		"line":
			if int(a.get("repeat", 1)) > 1:
				_emit(arena, owner, a, "repeat", float(a.get("time", 1.8)) * 0.8, float(a.get("time", 1.8)) * 0.8 / int(a.repeat))
				return float(a.get("time", 1.8))
			var n := int(a.get("n", 5))
			var gap := float(a.get("gap", 0.07))
			_emit(arena, owner, a, "line", n * gap, gap)
			return n * gap + 0.3
		"spiral", "cross":
			_emit(arena, owner, a, p, float(a.get("dur", 2.0)), float(a.get("rate", 0.08)))
			return float(a.get("time", float(a.get("dur", 2.0)) + 0.4))
		"mine":
			if int(a.get("repeat", 1)) > 1:
				_emit(arena, owner, a, "repeat", float(a.get("time", 2.4)) * 0.7, float(a.get("time", 2.4)) * 0.7 / int(a.repeat))
				return float(a.get("time", 2.4))
			var n := int(a.get("n", 2))
			for i in n:
				var dest := target + Vector2(randf_range(-220, 220), randf_range(-160, 160))
				dest = dest.clamp(Vector2(60, 60), Vector2(1220, 660))
				var dist := origin.distance_to(dest)
				var b = field.spawn(origin, (dest - origin).angle(), dist * 2.3 / field.speed_mult, "cannonball", col)
				b.script_id = BulletField.MINE
				b.t1 = 1.15 + 0.15 * i
				b.s_n = density(arena, int(a.get("ring", 12)))
				b.s_speed = spd
				b.cancel = false
			Ctx.audio.sfx("shot_big", -4.0, 0.7)
			return 0.7
		"beam":
			field.spawn_beam(owner, aim, float(a.get("len", 800.0)), float(a.get("w", 20.0)), float(a.get("warn", 0.8)),
				float(a.get("dur", 0.5)), 0.0, col, 20.0)
			return float(a.get("warn", 0.8)) + float(a.get("dur", 0.5))
		"beam_fan":
			var n := int(a.get("n", 3))
			var spread := deg_to_rad(float(a.get("spread", 60.0)))
			for i in n:
				var off := 0.0 if n == 1 else lerpf(-spread * 0.5, spread * 0.5, float(i) / (n - 1))
				field.spawn_beam(owner, aim + off, float(a.get("len", 900.0)), float(a.get("w", 20.0)), float(a.get("warn", 0.8)),
					float(a.get("dur", 0.5)), 0.0, col, 30.0)
			return float(a.get("time", float(a.get("warn", 0.8)) + float(a.get("dur", 0.5)) + 0.2))
		"beam_spin":
			var n := int(a.get("n", 3))
			var base := aim + PI / n
			var dirn := 1.0 if randf() < 0.5 else -1.0
			for i in n:
				field.spawn_beam(owner, base + TAU * i / n, float(a.get("len", 1000.0)), float(a.get("w", 20.0)),
					float(a.get("warn", 1.0)), float(a.get("dur", 2.5)), float(a.get("turn", 45.0)) * dirn, col, 30.0)
			return float(a.get("time", float(a.get("warn", 1.0)) + float(a.get("dur", 2.5)) + 0.2))
		"summon":
			arena.summon(String(a.what), int(a.get("n", 1)), owner.global_position)
			return float(a.get("time", 0.8))
		"lob":
			if int(a.get("repeat", 1)) > 1:
				_emit(arena, owner, a, "repeat", float(a.get("time", 1.8)) * 0.7, float(a.get("time", 1.8)) * 0.7 / int(a.repeat))
				return float(a.get("time", 1.8))
			var n := int(a.get("n", 1))
			var spread := float(a.get("spread", 70.0))
			var g := float(a.get("grav", 900.0))
			var hand := origin + Vector2(0, -float(a.get("lift", 10.0)))
			for i in n:
				var off := 0.0 if n == 1 else lerpf(-spread * 0.5, spread * 0.5, float(i) / (n - 1))
				lob(field, hand, target + Vector2(off + randf_range(-10.0, 10.0), 0.0), g, spd * randf_range(0.92, 1.08), kind, col)
			Ctx.audio.sfx("dodge", -10.0, randf_range(1.2, 1.45))
			return 0.4
		"splash":
			var n := density(arena, int(a.get("n", 6)))
			var g := float(a.get("grav", 700.0))
			for i in n:
				var ang := -PI * 0.5 + lerpf(-1.1, 1.1, (float(i) + randf_range(0.2, 0.8)) / n)
				var b = field.spawn(origin, ang, 1.0, kind, col)
				b.vel = Vector2.from_angle(ang) * spd * randf_range(0.8, 1.2)
				b.grav = g
				b.life = 3.0
			Ctx.audio.sfx("burst", -10.0, 1.2)
			return 0.3
		"melee":
			return owner.melee(a)
	return 0.3


# Thrown objects fly a real arc: launched so gravity lands them on `dest`.
static func lob(field: BulletField, from: Vector2, dest: Vector2, g: float, spd: float, kind: String, col: Color):
	var dx := dest.x - from.x
	var t := clampf(absf(dx) / maxf(spd, 1.0), 0.55, 1.35)
	var v := Vector2(dx / t, (dest.y - from.y - 0.5 * g * t * t) / t)
	var b = field.spawn(from, v.angle(), 1.0, kind, col)
	b.vel = v
	b.grav = g
	b.life = t * 1.9 + 0.4
	return b


static func _emit(arena, owner: Node2D, a: Dictionary, mode: String, dur: float, rate: float) -> void:
	var e := Emitter.new()
	e.owner = owner
	e.a = a.duplicate()
	e.a["mode"] = mode
	e.dur = dur
	e.rate = maxf(rate, 0.016)
	e.acc = e.rate
	e.angle = randf() * TAU
	if arena.player:
		e.angle = (arena.player.global_position - owner.global_position).angle()
	arena.emitters.append(e)


static func step_emitter(arena, e: Emitter, delta: float) -> void:
	if not is_instance_valid(e.owner) or not e.owner.get("alive"):
		e.done = true
		return
	e.t += delta
	e.acc += delta
	var a := e.a
	var field: BulletField = arena.enemy_bullets
	var origin: Vector2 = e.owner.global_position
	var col := color_for(arena, a)
	var kind: String = a.get("kind", "orb")
	var spd: float = float(a.get("spd", 160.0))
	while e.acc >= e.rate and not e.done:
		e.acc -= e.rate
		match String(a.mode):
			"spiral":
				var arms := int(a.get("arms", 3))
				for k in arms:
					field.spawn(origin, e.angle + TAU * k / arms, spd, kind, col)
				e.angle += deg_to_rad(float(a.get("turn", 90.0))) * e.rate
				if e.shots % 3 == 0:
					Ctx.audio.sfx("shot_small", -16.0, 0.9)
			"cross":
				var arms := int(a.get("arms", a.get("n", 4)))
				for k in arms:
					field.spawn(origin, e.angle + TAU * k / arms, spd, kind, arena.bullet_colors[0])
					field.spawn(origin, -e.angle + TAU * k / arms + PI / arms, spd * 0.85, kind, arena.bullet_colors[1])
				e.angle += deg_to_rad(float(a.get("turn", 60.0))) * e.rate
				if e.shots % 3 == 0:
					Ctx.audio.sfx("shot_small", -16.0, 0.8)
			"line":
				var target: Vector2 = arena.player.global_position
				field.spawn(origin, (target - origin).angle() if e.shots == 0 else e.angle, spd, kind, col)
				if e.shots == 0:
					e.angle = (target - origin).angle()
				Ctx.audio.sfx("bow1" if kind.begins_with("arrow") else "shot_small", -12.0)
			"rain":
				var vr: Rect2 = arena.view_rect
				var x := randf_range(vr.position.x + 10.0, vr.end.x - 10.0)
				var rb = field.spawn(Vector2(x, vr.position.y - 16.0), PI * 0.5 + randf_range(-0.18, 0.18), spd * randf_range(0.8, 1.2), kind, arena.bullet_colors[e.shots % 2])
				rb.grav = float(a.get("grav", 0.0))
			"repeat":
				var single := a.duplicate()
				single.erase("repeat")
				single.erase("mode")
				fire(arena, single, e.owner)
		e.shots += 1
	if e.t >= e.dur:
		e.done = true


static func _wall(arena, a: Dictionary, col: Color) -> void:
	var field: BulletField = arena.enemy_bullets
	var player_pos: Vector2 = arena.player.global_position
	var vr: Rect2 = arena.view_rect
	var side := randi() % 4
	var gap_w := 110.0
	var spacing := 22.0
	var spd: float = float(a.get("spd", 150.0))
	var kind: String = a.get("kind", "rice")
	if side < 2:
		var gap := clampf(player_pos.x + randf_range(-160, 160), vr.position.x + 80, vr.end.x - 80)
		var y := vr.position.y - 10.0 if side == 0 else vr.end.y + 10.0
		var ang := PI * 0.5 if side == 0 else -PI * 0.5
		var x := vr.position.x
		while x <= vr.end.x:
			if absf(x - gap) > gap_w * 0.5:
				field.spawn(Vector2(x, y), ang, spd, kind, col)
			x += spacing
	else:
		var gap := clampf(player_pos.y + randf_range(-80, 80), vr.position.y + 60, vr.end.y - 60)
		var x2 := vr.position.x - 10.0 if side == 2 else vr.end.x + 10.0
		var ang2 := 0.0 if side == 2 else PI
		var y2 := vr.position.y
		while y2 <= vr.end.y:
			if absf(y2 - gap) > gap_w * 0.5:
				field.spawn(Vector2(x2, y2), ang2, spd, kind, col)
			y2 += spacing
	Ctx.audio.sfx("shot_ring", -6.0, 0.6)
