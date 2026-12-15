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


# "look" picks what the shot is drawn as; "kind" stays the balance key for hitbox, cancel and colour.
static func look(a: Dictionary, fallback := "orb") -> String:
	return String(a.get("look", a.get("kind", fallback)))


static func _hit(a: Dictionary, b, fallback := "orb"):
	if b != null and a.has("look"):
		var kind := String(a.get("kind", fallback))
		b.radius = BulletField.HIT_RADIUS.get(kind, 6.0)
		b.cancel = not BulletField.HEAVY.has(kind)
	return b


static func density(arena, n: int) -> int:
	var crowd: float = clampf(1.0 - (arena.enemy_bullets.bullets.size() - 160) / 240.0, 0.35, 1.0)
	return maxi(1, int(round(n * arena.density * crowd)))


static func fire(arena, a: Dictionary, owner: Node2D) -> float:
	# Fires pattern `a` from `owner`. Returns how long the pattern keeps the owner busy.
	var field: BulletField = arena.enemy_bullets
	var prev = field.firing
	field.firing = owner
	var busy := _fire(arena, a, owner)
	field.firing = prev
	return busy


static func _fire(arena, a: Dictionary, owner: Node2D) -> float:
	var field: BulletField = arena.enemy_bullets
	var origin: Vector2 = owner.global_position
	var target: Vector2 = arena.player.global_position if arena.player else origin + Vector2(0, 100)
	var aim := (target - origin).angle()
	var kind := look(a)
	var col := color_for(arena, a)
	var spd: float = float(a.get("spd", 160.0))
	var p: String = a.p
	match p:
		"aimed", "barbs":
			var n := int(a.get("n", 1))
			var spread := deg_to_rad(float(a.get("spread", 0.0)))
			if int(a.get("repeat", 1)) > 1:
				_emit(arena, owner, a, "repeat", float(a.get("time", 1.5)) * 0.7, float(a.get("time", 1.5)) * 0.7 / int(a.repeat))
				return float(a.get("time", 1.5))
			for i in n:
				var off := 0.0 if n == 1 else lerpf(-spread * 0.5, spread * 0.5, float(i) / (n - 1))
				var b = _hit(a, field.spawn(origin, aim + off, spd, kind, col))
				if p == "barbs":
					b.delay = i * 0.12
					b.accel = 240.0 * field.speed_mult
					b.max_speed = 610.0 * field.speed_mult
			Ctx.audio.sfx("shot_small", -10.0)
			return 0.35
		"ring":
			var n := density(arena, int(a.get("n", 12)))
			var base := randf() * TAU
			for i in n:
				_hit(a, field.spawn(origin, base + TAU * i / n, spd, kind, col))
			if a.get("twin", false):
				for i in n:
					_hit(a, field.spawn(origin, base + TAU * (i + 0.5) / n, spd * 0.7, kind, arena.bullet_colors[1]))
			Ctx.audio.sfx("shot_ring", -10.0)
			return 0.4
		"shotgun":
			if int(a.get("repeat", 1)) > 1:
				_emit(arena, owner, a, "repeat", float(a.get("time", 1.5)) * 0.7, float(a.get("time", 1.5)) * 0.7 / int(a.repeat))
				return float(a.get("time", 1.5))
			var n := density(arena, int(a.get("n", 8)))
			var spread := deg_to_rad(float(a.get("spread", 40.0)))
			for i in n:
				_hit(a, field.spawn(origin, aim + randf_range(-spread, spread) * 0.5, spd * randf_range(0.7, 1.15), kind, col))
			Ctx.audio.sfx("shot_big", -10.0)
			return 0.45
		"flower":
			var rings := int(a.get("rings", 3))
			var n := density(arena, int(a.get("n", 16)))
			var base := randf() * TAU
			for r in rings:
				var s := spd * (1.0 - 0.14 * r)
				for i in n:
					_hit(a, field.spawn(origin, base + TAU * (i + 0.5 * (r % 2)) / n, s, kind, arena.bullet_colors[r % 2]))
			Ctx.audio.sfx("shot_ring", -8.0, 0.8)
			return 0.6
		"wave_ring":
			if int(a.get("repeat", 1)) > 1:
				_emit(arena, owner, a, "repeat", float(a.get("time", 2.0)) * 0.7, float(a.get("time", 2.0)) * 0.7 / int(a.repeat))
				return float(a.get("time", 2.0))
			var n := density(arena, int(a.get("n", 20)))
			var base := randf() * TAU
			for i in n:
				var b = _hit(a, field.spawn(origin, base + TAU * i / n, spd, kind, col))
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
				var b = _hit(a, field.spawn(origin, base + TAU * i / n, spd, kind, arena.bullet_colors[i % 2]))
				b.turn = 0.9 if i % 2 == 0 else -0.9
			Ctx.audio.sfx("shot_ring", -8.0, 0.9)
			return 0.5
		"undertow":
			# The second tide cuts through the gaps left by the first.
			var n := density(arena, int(a.n))
			for wave in int(a.repeat):
				for i in n:
					var angle := aim + TAU * (i + float(wave) / int(a.repeat)) / n
					var b = _hit(a, field.spawn(origin, angle, spd, kind, col))
					b.delay = wave * 0.58
					b.script_id = BulletField.UNDERTOW
					b.t1 = b.delay + 0.95 + 0.06 * (i % 3)
			Ctx.audio.sfx("shot_ring", -6.0, 0.65)
			return float(a.time)
		"reedfire":
			var lamps := a.duplicate()
			lamps.center = target.x
			_emit(arena, owner, lamps, "reedfire", 0.9, 0.66)
			return float(a.time)
		"levy":
			# Jump the first sweep, then land in the second sweep's missing middle row.
			for side in [-1.0, 1.0]:
				for i in int(a.n):
					var row := i - int(a.n) / 2
					if side > 0 and row == 0:
						continue
					var lane := row - 4 if side < 0 and row < 0 else row
					var start := target + Vector2(side * 244.0, lane * 42.0)
					var end := target + Vector2(-side * 244.0, lane * 24.0)
					var lead := 0.55 + absf(row) * 0.045 + (0.46 if side > 0 else 0.0)
					arena.fx.telegraph(start, end, lead, Color("#ff5040"), owner)
					for k in 3:
						var b = _hit(a, field.spawn(start, (end - start).angle(), spd, kind, col))
						b.delay = lead + k * 0.09
						b.life = b.delay + start.distance_to(end) / b.vel.length()
			Ctx.audio.sfx("shot_big", -5.0, 0.8)
			return float(a.time)
		"stopgo":
			if int(a.get("repeat", 1)) > 1:
				_emit(arena, owner, a, "repeat", float(a.get("time", 2.0)) * 0.6, float(a.get("time", 2.0)) * 0.6 / int(a.repeat))
				return float(a.get("time", 2.0))
			var n := density(arena, int(a.get("n", 16)))
			var base := randf() * TAU
			for i in n:
				var b = _hit(a, field.spawn(origin, base + TAU * i / n, spd * 1.3, kind, col))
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
			# Keep whole volleys and a traversable gap along each rotating arm.
			var lanes := int(a.get("arms", a.get("n", 3))) * (2 if p == "cross" else 1)
			var spacing := 24.0 / (spd * field.speed_mult)
			var interval := maxf(float(a.get("rate", 0.08)), maxf(spacing, lanes / 72.0))
			_emit(arena, owner, a, p, float(a.get("dur", 2.0)), interval)
			return float(a.get("time", float(a.get("dur", 2.0)) + 0.4))
		"mine":
			if int(a.get("repeat", 1)) > 1:
				_emit(arena, owner, a, "repeat", float(a.get("time", 2.4)) * 0.7, float(a.get("time", 2.4)) * 0.7 / int(a.repeat))
				return float(a.get("time", 2.4))
			var n := int(a.get("n", 2))
			# The world scrolls far past one screen; keep the mines inside the current view, not screen space.
			var room: Rect2 = arena.view_rect.grow(-60.0)
			for i in n:
				var dest := target + Vector2(randf_range(-220, 220), randf_range(-160, 160))
				dest = dest.clamp(room.position, room.end)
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
				var warn := float(a.get("warn", 0.8)) + (i % 2) * float(a.get("echo", 0.0))
				field.spawn_beam(owner, aim + off, float(a.get("len", 900.0)), float(a.get("w", 20.0)), warn,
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
		"quake":
			var waves := int(a.get("waves", 1))
			for w in waves:
				_quake(arena, owner, a, float(a.get("warn", 0.55)) + w * float(a.get("echo", 0.75)))
			arena.shake(8.0)
			Ctx.audio.sfx("explosion", -8.0, 0.7)
			return float(a.get("time", 2.0))
		"gore":
			_gore(arena, owner, a)
			return float(a.get("time", 1.8))
		"labyrinth":
			var waves := int(a.get("waves", 3))
			var every := float(a.get("every", 1.2))
			_emit(arena, owner, a, "labyrinth", every * (waves - 0.5), every)
			return float(a.get("time", every * waves + 1.0))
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
			target = a.get("landing", target)
			for i in n:
				var off := 0.0 if n == 1 else lerpf(-spread * 0.5, spread * 0.5, float(i) / (n - 1))
				_hit(a, lob(field, hand, target + Vector2(off + randf_range(-10.0, 10.0), 0.0), g, spd * randf_range(0.92, 1.08), kind, col))
			Ctx.audio.sfx("dodge", -10.0, randf_range(1.2, 1.45))
			return 0.4
		"splash":
			var n := density(arena, int(a.get("n", 6)))
			var g := float(a.get("grav", 700.0))
			for i in n:
				var ang := -PI * 0.5 + lerpf(-1.1, 1.1, (float(i) + randf_range(0.2, 0.8)) / n)
				var b = _hit(a, field.spawn(origin, ang, 1.0, kind, col))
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
	var kind := look(a)
	var spd: float = float(a.get("spd", 160.0))
	var prev = field.firing
	field.firing = e.owner
	while e.acc >= e.rate and not e.done:
		e.acc -= e.rate
		match String(a.mode):
			"reedfire":
				var vr: Rect2 = arena.view_rect
				var room: Rect2 = vr.intersection(arena.lock_rect) if arena.lock_rect.has_area() else vr
				var n := int(a.n)
				for i in n - e.shots:
					var x := float(a.center) + (i - n / 2 + 0.5 * e.shots) * 52.0
					if x < room.position.x or x > room.end.x:
						continue
					var start := Vector2(x, vr.end.y - 8.0)
					var lead := 0.6 + absf(x - float(a.center)) / 580.0
					arena.fx.telegraph(start, Vector2(x, vr.position.y), lead, Color("#38ffbf"), e.owner)
					for k in 3:
						var b = _hit(a, field.spawn(start, -PI * 0.5, spd, kind, col))
						b.delay = lead + k * 0.1
				Ctx.audio.sfx("shot_ring", -6.0, 1.45)
			"spiral":
				var arms := int(a.get("arms", 3))
				for k in arms:
					_hit(a, field.spawn(origin, e.angle + TAU * k / arms, spd, kind, col))
				e.angle += deg_to_rad(float(a.get("turn", 90.0))) * e.rate
				if e.shots % 3 == 0:
					Ctx.audio.sfx("shot_small", -16.0, 0.9)
			"cross":
				var arms := int(a.get("arms", a.get("n", 4)))
				for k in arms:
					_hit(a, field.spawn(origin, e.angle + TAU * k / arms, spd, kind, arena.bullet_colors[0]))
					_hit(a, field.spawn(origin, -e.angle + TAU * k / arms + PI / arms, spd * 0.85, kind, arena.bullet_colors[1]))
				e.angle += deg_to_rad(float(a.get("turn", 60.0))) * e.rate
				if e.shots % 3 == 0:
					Ctx.audio.sfx("shot_small", -16.0, 0.8)
			"line":
				var target: Vector2 = arena.player.global_position
				_hit(a, field.spawn(origin, (target - origin).angle() if e.shots == 0 else e.angle, spd, kind, col))
				if e.shots == 0:
					e.angle = (target - origin).angle()
				Ctx.audio.sfx("bow1" if kind.begins_with("arrow") else "shot_small", -12.0)
			"rain":
				var vr: Rect2 = arena.view_rect
				var x := randf_range(vr.position.x + 10.0, vr.end.x - 10.0)
				var rb = _hit(a, field.spawn(Vector2(x, vr.position.y - 16.0), PI * 0.5 + randf_range(-0.18, 0.18), spd * randf_range(0.8, 1.2), kind, arena.bullet_colors[e.shots % 2]))
				rb.grav = float(a.get("grav", 0.0))
			"repeat":
				var single := a.duplicate()
				single.erase("repeat")
				single.erase("mode")
				fire(arena, single, e.owner)
			"labyrinth":
				e.angle = _labyrinth_wave(arena, a, e.shots, e.angle, e.owner)
		e.shots += 1
	field.firing = prev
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
	var kind := look(a, "rice")
	if side < 2:
		var gap := clampf(player_pos.x + randf_range(-160, 160), vr.position.x + 80, vr.end.x - 80)
		var y := vr.position.y - 10.0 if side == 0 else vr.end.y + 10.0
		var ang := PI * 0.5 if side == 0 else -PI * 0.5
		var x := vr.position.x
		while x <= vr.end.x:
			if absf(x - gap) > gap_w * 0.5:
				_hit(a, field.spawn(Vector2(x, y), ang, spd, kind, col), "rice")
			x += spacing
	else:
		var gap := clampf(player_pos.y + randf_range(-80, 80), vr.position.y + 60, vr.end.y - 60)
		var x2 := vr.position.x - 10.0 if side == 2 else vr.end.x + 10.0
		var ang2 := 0.0 if side == 2 else PI
		var y2 := vr.position.y
		while y2 <= vr.end.y:
			if absf(y2 - gap) > gap_w * 0.5:
				_hit(a, field.spawn(Vector2(x2, y2), ang2, spd, kind, col), "rice")
			y2 += spacing
	Ctx.audio.sfx("shot_ring", -6.0, 0.6)


# Asterion's hoof-stomp: a shock runs out along the floor both ways, kicking rock up a hand's height in
# sequence. Each spot is only dangerous for a moment, so a jump timed to the front clears it.
static func _quake(arena, owner: Node2D, a: Dictionary, lead: float) -> void:
	var field: BulletField = arena.enemy_bullets
	var feet: Vector2 = owner.global_position + Vector2(0, float(owner.get("foot")))
	var lr: Rect2 = arena.lock_rect
	var step := float(a.get("step", 20.0))
	var run := float(a.get("wave", 460.0))
	# Rocks crest just above a standing hunter's core: standing is always hit, any timed jump clears.
	var hop := sqrt(2.0 * 1800.0 * (8.0 - float(arena.hunter.core_offset.y)))
	var start: float = float(owner.get("radius")) * 0.8
	var col: Color = arena.bullet_colors[0]
	var warn_col := Color(1.0, 0.55, 0.2)
	for side in [-1.0, 1.0]:
		var d := start
		# The guide traces the floor the shock actually runs along, broken at drops and ledges.
		var run_a := Vector2.INF
		var run_b := Vector2.INF
		while d <= float(a.get("reach", 620.0)):
			var x: float = feet.x + side * d
			if x < lr.position.x + 8.0 or x > lr.end.x - 8.0:
				break
			var hit: Dictionary = arena._ray(Vector2(x, feet.y - 60.0), Vector2(x, feet.y + 140.0))
			if hit.is_empty() or (run_b != Vector2.INF and absf(hit.position.y - 3.0 - run_b.y) > 6.0):
				if run_a != Vector2.INF and run_a != run_b:
					arena.fx.telegraph(run_a, run_b, lead, warn_col, owner)
				run_a = Vector2.INF
				run_b = Vector2.INF
			if not hit.is_empty():
				var b = field.spawn(hit.position - Vector2(0, 2), -PI * 0.5, 1.0, String(a.get("kind", "rock")), col)
				b.vel = Vector2(0, -hop)
				b.grav = 1800.0
				b.delay = lead + (d - start) / run
				b.life = b.delay + 2.0 * hop / 1800.0
				run_b = hit.position - Vector2(0, 3)
				if run_a == Vector2.INF:
					run_a = run_b
			d += step
		if run_a != Vector2.INF and run_a != run_b:
			arena.fx.telegraph(run_a, run_b, lead, warn_col, owner)


# The Labyrinth: the forge ceiling drops in lanes with one two-lane corridor left open. Each wave the corridor
# turns two lanes left or right, so the hunter walks the maze instead of threading a wall.
static func _labyrinth_wave(arena, a: Dictionary, shot: int, prev: float, owner: Node2D = null) -> float:
	var field: BulletField = arena.enemy_bullets
	var vr: Rect2 = arena.view_rect
	var lr: Rect2 = arena.lock_rect
	var x0 := maxf(vr.position.x, lr.position.x)
	var lane := float(a.get("lane", 80.0))
	var n := int((minf(vr.end.x, lr.end.x) - x0) / lane)
	var want: int
	var order := []
	if shot == 0:
		want = clampi(int((arena.player.global_position.x - x0) / lane) - randi() % 2, 0, n - 2)
		order = [want]
	else:
		want = int(prev)
		var turn := 2 if randf() < 0.5 else -2
		order = [want + turn, want - turn, want + 2 * turn, want - 2 * turn]
	var rest := range(n - 1)
	rest.sort_custom(func(p, q): return absi(p - want) < absi(q - want))
	order.append_array(rest)
	# The corridor never opens under Asterion: his body would shove the hunter into the falling lanes.
	var g := -1
	for c in order:
		if c >= 0 and c <= n - 2 and (g < 0 or _corridor_clear(owner, x0 + lane * c, lane * 2.0)):
			g = c
			if _corridor_clear(owner, x0 + lane * c, lane * 2.0):
				break
	var warn := float(a.get("warn", 0.8))
	var per := int(a.get("per", 2))
	for i in n:
		if i == g or i == g + 1:
			continue
		for k in per:
			var b = field.spawn(Vector2(x0 + lane * (i + (k + 0.5) / per), vr.position.y - 12.0), PI * 0.5, 40.0,
				String(a.get("kind", "rock")), arena.bullet_colors[k % 2])
			b.delay = warn
			b.grav = 900.0
			b.life = warn + 2.4
	var gold := Color(1.0, 0.85, 0.4)
	# Lines live only until this wave drops, so the screen never mixes one wave's corridor with the next.
	for edge in [g, g + 2]:
		var x: float = x0 + lane * edge
		arena.fx.telegraph(Vector2(x, vr.position.y), Vector2(x, vr.end.y), warn, gold, owner)
	arena.shake(5.0)
	Ctx.audio.sfx("explosion", -12.0, 0.6)
	return float(g)


static func _corridor_clear(owner: Node2D, lo: float, w: float) -> bool:
	if owner == null:
		return true
	var bx: float = owner.global_position.x
	var r: float = float(owner.get("radius")) + 16.0
	return lo + w <= bx - r or lo >= bx + r


const GORE_MIN := 260.0


# Horn gore: Asterion tosses his head low then high. Each row of horn shards flies flat at a set height,
# telegraphed, so the read is jump the first, stay down for the next. Shards always start a fair run away.
static func _gore(arena, owner: Node2D, a: Dictionary) -> void:
	var field: BulletField = arena.enemy_bullets
	var origin: Vector2 = owner.global_position
	var target: Vector2 = arena.player.global_position
	var dir := 1.0 if target.x >= origin.x else -1.0
	var x := origin.x + dir * float(owner.get("radius")) * 0.6
	if dir * (target.x - x) < GORE_MIN:
		x = target.x - dir * GORE_MIN
	var warn := float(a.get("warn", 0.6))
	var beat := float(a.get("beat", 0.55))
	var high := float(a.get("high", 85.0))
	var spd := float(a.get("spd", 430.0))
	for r in int(a.get("rows", 2)):
		var y := target.y - (high if r % 2 == 1 else 0.0)
		var at := warn + r * beat
		for k in int(a.get("n", 3)):
			var b = field.spawn(Vector2(x, y), 0.0 if dir > 0.0 else PI, spd, String(a.get("kind", "horn")), arena.bullet_colors[r % 2])
			b.delay = at + k * 0.07
			b.life = b.delay + 3.0
		var gc := Color(1.0, 0.75, 0.35) if r % 2 == 0 else Color(1.0, 0.92, 0.6)
		var tip := Vector2(target.x + dir * 120.0, y)
		arena.fx.telegraph(Vector2(x, y), tip, at, gc, owner)
		for s in [-1.0, 1.0]:
			arena.fx.telegraph(tip, tip + Vector2(-dir * 16.0, s * 10.0), at, gc, owner)
	Ctx.audio.sfx("charge", -6.0, 1.2)
