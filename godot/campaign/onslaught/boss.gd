extends "res://campaign/onslaught/monster.gd"

signal phase_changed(index: int, name: String)

var phases: Array = []
var phase := 0
var spell_i := 0
var spell_t := 0.0
var spell: Dictionary = {}
var also_t := 0.0
var move_target := Vector2(640, 200)
var invuln := 0.0
var enraged := false
var charges_left := 0
var charge_phase := ""
var charge_t := 0.0
var final_boss := false
var dazed := 0.0
var taught_daze := false
var winded := 0.0
var casts_since_rest := 0
var taught_winded := false
var title := ""
var leap_cd := 0.0
var leap_x := 0.0
var chase_t := 0.0
var reeling := 0.0
var fly: Dictionary = {}
var floor_y := 0.0
var pass_phase := ""
var pass_t := 0.0
var pass_dir := 1.0
var pass_end := 0.0
var pass_y := 0.0
var since_pass := 0
var drift_dir := 1.0
var tracking := false
var track_off := 0.0

const LEAP_RISE := 140.0

const GROUND_BOSSES := ["m_werebear", "m_gorrak", "m_werewolf", "m_knight_templar", "m_minotaur", "m_flame_golem"]
# Flying wardens never keep a perch. Between spells they glide to a cast spot beside the hunter, "hover" px
# above the hunter's footing, and every "every" spells they sweep through the hunter's swing height on a lane
# drawn along the floor. "cross" wardens swing over to the hunter's other side each spell; the rest keep
# their side and fall back behind what they summon. "glide", "pass" and "drift" scale walking speed.
const FLY_STYLE := {
	"drowned_apex": {"hover": 125.0, "glide": 2.4, "pass": 2.7, "every": 2, "bob": 26.0, "drift": 0.45, "tell": 0.55, "cross": true},
	"ossuary_apex": {"hover": 90.0, "glide": 2.1, "pass": 2.5, "every": 2, "bob": 10.0, "drift": 0.5, "tell": 0.45, "cross": false},
	"hell_apex": {"hover": 140.0, "glide": 2.2, "pass": 3.0, "every": 2, "bob": 18.0, "drift": 0.4, "tell": 0.4, "cross": true},
}
const FLY_DEFAULT := {"hover": 120.0, "glide": 2.0, "pass": 2.5, "every": 3, "bob": 16.0, "drift": 0.4, "tell": 0.5, "cross": true}
const CAST_ANIMS := {
	"river_apex": {"barbs": 2, "lob": 3, "rain": 3},
	"fen_apex": {"petal": 1, "aimed": 1, "summon": 2, "stopgo": 2, "spiral": 3, "reedfire": 3},
	"quay_apex": {"cross": 1, "beam_fan": 1, "undertow": 2, "summon": 2, "beam_spin": 3},
	"keep_apex": {"aimed": 1, "summon": 2, "levy": 3, "rain": 2, "cross": 3},
}
const STILL_CASTS := ["beam", "beam_fan", "beam_spin", "summon", "charge"]


func setup_boss(a, apex_id: String) -> void:
	var apex: Dictionary = Db.APEX[apex_id]
	var d := {"actor": apex.actor, "name": apex.name, "hp": apex.hp, "speed": apex.speed, "arch": "boss",
		"scale": apex.scale, "atk": []}
	setup(a, apex_id, d, true)
	sprite.set_outline(Color(a.region_color, 0.3))
	is_boss = true
	title = apex.name
	final_boss = apex.get("final", false)
	guard_front = apex.get("guard_front", false)
	max_hp = float(apex.hp)
	hp = max_hp
	speed = float(apex.speed)
	phases = apex.phases
	radius = sprite.body_radius * 0.7
	spawn_time = 2.2
	ground = apex.actor in GROUND_BOSSES
	sprite.shadow = ground
	var vr: Rect2 = arena.lock_rect
	global_position = Vector2(vr.get_center().x, vr.position.y + maxf(40.0, radius))
	if ground:
		global_position = arena.warden_drop_point()
	move_target = Vector2(vr.get_center().x, vr.position.y + vr.size.y * 0.3)
	if not ground:
		fly = FLY_STYLE.get(apex_id, FLY_DEFAULT)
		floor_y = arena.safe_pos.y
		_track_floor()
		move_target = Vector2(vr.get_center().x, clampf(_hover_y(), vr.position.y + 70.0, vr.end.y - 60.0))


func phase_threshold(i: int) -> float:
	return 1.0 - float(i) / phases.size()


func _process(delta: float) -> void:
	if not alive:
		return
	state_t += delta
	contact_cd = maxf(0.0, contact_cd - delta)
	if not ground:
		_track_floor()
	if ground and (global_position.y > arena.lock_rect.end.y + 120.0 or global_position.y < arena.lock_rect.position.y - 300.0):
		global_position = arena.warden_drop_point()
		vel = Vector2.ZERO
		arena.fx.shockwave(global_position + Vector2(0, 200), 120.0, arena.region_color)
	if state == "spawn":
		sprite.modulate.a = 1.0
		if ground:
			global_position.x = lerpf(global_position.x, move_target.x, clampf(delta * 2.2, 0.0, 1.0))
			_move_ground(delta)
		else:
			global_position = global_position.lerp(move_target, clampf(delta * 2.2, 0.0, 1.0))
		sprite.play("move")
		if state_t >= spawn_time:
			state = "move"
			targetable = true
			sprite.flash(1.0, arena.region_color, 1.2)
			arena.shake(10.0)
			Ctx.audio.sfx("phase", 0.0)
			phase_changed.emit(0, phases[0].name)
			_next_spell(1.0)
		return
	if invuln > 0.0:
		invuln -= delta
		targetable = invuln <= 0.0
	var ppos: Vector2 = arena.player.global_position
	# While pacing, a walker may step down off a ledge toward a hunter below; charges and casts keep their footing.
	goal_pos = ppos if state == "reposition" else global_position
	if reeling > 0.0:
		_tick_reel(delta)
	elif winded > 0.0:
		_tick_winded(delta)
	elif charges_left > 0 or charge_phase != "":
		_tick_boss_charge(delta, ppos)
	else:
		_tick_spell(delta, ppos)
	var lr: Rect2 = arena.lock_rect.grow(-30.0)
	global_position.x = clampf(global_position.x, lr.position.x, lr.end.x)
	if not ground:
		# The floor never sits under the clamp: the low pass and the winded landing must reach swing height.
		global_position.y = clampf(global_position.y, lr.position.y + 40.0, maxf(lr.end.y - 60.0, _lane_y()))
	if pass_phase == "tell":
		sprite.set_facing(pass_dir < 0.0)
	elif state != "attack" and absf(vel.x) > 10.0:
		sprite.set_facing(vel.x < 0.0)
	elif state == "attack":
		sprite.set_facing(ppos.x < global_position.x)
	var player = arena.player
	if player and player.alive and contact_cd <= 0.0 and player.is_vulnerable():
		var d := global_position.distance_to(ppos)
		if charge_phase == "dash" and d < radius + player.hit_radius:
			contact_cd = 1.0
			arena.damage_player(global_position)
		elif d < radius * 0.8 and d > 0.01 and pass_phase == "":
			player.global_position = global_position + (ppos - global_position) / d * radius * 0.8


func _play_travel() -> void:
	if sprite.anim != "phase" or sprite.is_done():
		sprite.play("move" if vel.length() > 20.0 else "idle")


func _tick_spell(delta: float, ppos: Vector2) -> void:
	spell_t -= delta
	# No side volley fires from swing height: a low pass is an opening, not point-blank fire.
	if not spell.is_empty() and spell.has("also") and pass_phase == "":
		also_t -= delta
		if also_t <= 0.0:
			var sub: Dictionary = spell.also
			also_t = float(sub.get("every", 1.0))
			Patterns.fire(arena, sub, self)
	if state == "reposition":
		_follow_spot(ppos)
	if state == "reposition" and not ground:
		_fly_reposition(delta)
		return
	if state == "reposition":
		var chasing := chase_t < 3.0 and _hunter_up_step(ppos)
		if chasing:
			chase_t += delta
			move_target.x = ppos.x
		var to := move_target - global_position
		# A walking warden paces on x only: its target height is unreachable and would otherwise slow it
		# and keep it hunting back and forth. Easing in on arrival stops the overshoot jitter.
		if ground:
			to.y = 0.0
		var want := Vector2.ZERO
		if to.length() > 12.0:
			want = to.normalized() * minf(speed * (1.4 if enraged else 1.0), to.length() * 4.0)
		# A walker that just met a wall or drop stands instead of walking in place against it.
		if ground and wall_t > 0.0 and signf(to.x) == wall_dir:
			want = Vector2.ZERO
		var k := clampf(delta * (3.0 if want != Vector2.ZERO else 5.0), 0.0, 1.0)
		if ground:
			vel.x = lerpf(vel.x, want.x, k)
		else:
			vel = vel.lerp(want, k)
		_integrate(delta)
		_play_travel()
		var settled: bool = spell.get("p") != "labyrinth" or absf(to.x) < 40.0 or spell_t < -2.0
		if spell_t <= 0.0 and not chasing and settled:
			_cast()
		return
	if ground:
		vel = vel.lerp(Vector2.ZERO, clampf(delta * 3.0, 0.0, 1.0))
		_integrate(delta)
	else:
		_cast_drift(delta)
	if windup > 0.0:
		windup -= delta
		if windup <= 0.0:
			var busy_time := Patterns.fire(arena, spell, self)
			spell_t = maxf(spell_t, busy_time)
		return
	if sprite.is_done() and state == "attack":
		sprite.play("idle")
	if spell_t <= 0.0:
		if not ground and _melee_hunter():
			casts_since_rest += 1
			if casts_since_rest >= 2:
				_wind()
				return
		_next_spell(0.7 if not enraged else 0.4)


func _integrate(delta: float) -> void:
	if ground:
		leap_cd = maxf(0.0, leap_cd - delta)
		if on_floor:
			leap_x = 0.0
			vel.y = 0.0
			if state == "reposition":
				_try_leap()
		elif leap_x != 0.0:
			vel.x = leap_x
		_move_ground(delta)
	else:
		global_position += vel * delta


func _track_floor() -> void:
	var h = arena.hunter
	if h != null and h.is_on_floor():
		floor_y = h.position.y


# The height where the hunter's grounded swing meets the warden's body; the winded landing uses the same.
func _lane_y() -> float:
	return floor_y - minf(radius, 44.0)


func _hover_y() -> float:
	return floor_y - float(fly.hover) - radius * 0.4


func _fly_reposition(delta: float) -> void:
	if pass_phase != "":
		_tick_pass(delta)
		return
	var bob := sin(state_t * 2.2 + float(get_instance_id() % 7)) * float(fly.bob)
	var to := move_target + Vector2(0.0, bob) - global_position
	var want := Vector2.ZERO
	if to.length() > 10.0:
		want = to.normalized() * minf(speed * float(fly.glide), to.length() * 3.0)
	vel = vel.lerp(want, clampf(delta * 3.5, 0.0, 1.0))
	global_position += vel * delta
	_play_travel()
	if spell_t <= 0.0 and (to.length() < 40.0 or spell_t < -1.0):
		_cast()


# A short rear-back over the drawn lane, then one sweep at swing height through and past the hunter.
func _begin_pass(dir: float, end_x: float) -> void:
	since_pass = 0
	pass_phase = "tell"
	pass_t = float(fly.tell) * (0.8 if enraged else 1.0)
	pass_dir = dir
	pass_end = end_x
	pass_y = _lane_y()
	arena.fx.telegraph(Vector2(global_position.x, pass_y), Vector2(end_x, pass_y), pass_t, Color(1.0, 0.85, 0.4), self)
	sprite.flash(0.6, arena.region_color, 1.6)


func _tick_pass(delta: float) -> void:
	pass_t -= delta
	if pass_phase == "tell":
		vel = vel.lerp(Vector2(-pass_dir * 40.0, -25.0), clampf(delta * 6.0, 0.0, 1.0))
		global_position += vel * delta
		sprite.play("idle")
		if pass_t <= 0.0:
			pass_phase = "sweep"
			pass_t = absf(pass_end - global_position.x) / (speed * float(fly.pass)) + 0.8
			Ctx.audio.sfx("dodge", -6.0, 0.7)
		return
	var lane := pass_y
	var lip := minf(radius, 44.0)
	# Follow shallow steps without snapping up to overhead platforms.
	var step := _ray(Vector2(global_position.x, lane + lip - 56.0), Vector2(global_position.x, lane + lip))
	if not step.is_empty():
		lane = minf(lane, step.position.y - lip)
	var left := pass_end - global_position.x
	var fast := speed * float(fly.pass)
	vel.x = signf(left) * minf(fast, absf(left) * 5.0 + 40.0)
	vel.y = clampf((lane - global_position.y) * 5.0, -fast, fast)
	global_position += vel * delta
	sprite.play("move")
	if absf(left) < 10.0 or pass_t <= 0.0:
		pass_phase = ""
		vel.x *= 0.4
		move_target = Vector2(global_position.x, _hover_y())
		# The next spell waits for the climb back to hover height; nothing is cast from swing height.
		spell_t = maxf(spell_t, 0.0)


# Volleys keep coming from a warden that slides along its line; beams, summons and charges stay planted.
func _cast_drift(delta: float) -> void:
	var want := Vector2.ZERO
	if windup <= 0.0 and not (String(spell.get("p", "")) in STILL_CASTS):
		var inner: Rect2 = arena.lock_rect.grow_individual(-90.0, 0.0, -90.0, 0.0)
		if (global_position.x < inner.position.x and drift_dir < 0.0) or (global_position.x > inner.end.x and drift_dir > 0.0):
			drift_dir = -drift_dir
		want = Vector2(drift_dir * speed * float(fly.drift), (_hover_y() - global_position.y) * 2.0)
	vel = vel.lerp(want, clampf(delta * 3.0, 0.0, 1.0))
	global_position += vel * delta


# Picks the next flight: a low pass when one is due and the lane is long enough, otherwise a cast spot
# at hover height beside the hunter on the side with room, so the warden never settles against a wall.
func _plan_flight(ppos: Vector2) -> void:
	var lr: Rect2 = arena.lock_rect
	var inner := lr.grow_individual(-80.0, 0.0, -80.0, 0.0)
	var hx := ppos.x
	var room_l := hx - inner.position.x
	var room_r := inner.end.x - hx
	since_pass += 1
	var every := int(fly.every) + (0 if _melee_hunter() else 1)
	if since_pass >= every and spell.p != "charge" and invuln <= 0.0:
		var dir := signf(hx - global_position.x)
		if absf(hx - global_position.x) < 40.0:
			dir = 1.0 if room_r > room_l else -1.0
		var lane: Rect2 = lr.grow(-40.0)
		var end_x := clampf(hx + dir * randf_range(200.0, 260.0), lane.position.x, lane.end.x)
		if absf(end_x - global_position.x) >= 160.0:
			_begin_pass(dir, end_x)
			return
	var side := signf(global_position.x - hx)
	if side == 0.0:
		side = 1.0 if room_r > room_l else -1.0
	if fly.cross and spell.p != "summon":
		side = -side
	var reach := randf_range(150.0, 240.0) * minf(1.0, lr.size.x / 900.0)
	if not fly.cross and spell.p == "summon":
		reach *= 1.4
	if (side > 0.0 and room_r < reach * 0.8) or (side < 0.0 and room_l < reach * 0.8):
		side = -side
	move_target = Vector2(clampf(hx + side * reach, inner.position.x, inner.end.x), _hover_y())
	tracking = true
	track_off = move_target.x - hx
	drift_dir = 1.0 if room_r > room_l else -1.0


# The cast spot follows the hunter at the planned side and spacing. Where following would crowd the hunter
# against a wall, the spot holds instead of flipping, so the warden never swings across mid-glide.
func _follow_spot(ppos: Vector2) -> void:
	if not tracking or absf(track_off) < 1.0:
		return
	var inner: Rect2 = arena.lock_rect.grow_individual(-80.0, 0.0, -80.0, 0.0)
	var x := clampf(ppos.x + track_off, inner.position.x, inner.end.x)
	if signf(x - ppos.x) == signf(track_off) and absf(x - ppos.x) >= absf(track_off) * 0.6:
		move_target.x = x


func _hunter_up_step(ppos: Vector2) -> bool:
	return kind_id == "winter_apex" and ground and ppos.y < global_position.y + foot - 40.0 and absf(ppos.x - global_position.x) > radius + 40.0


# Halvard, walled by a step he can stand on with the hunter up there, jumps it instead of pacing below.
func _try_leap() -> void:
	var sx := signf(move_target.x - global_position.x)
	if kind_id != "winter_apex" or leap_cd > 0.0 or absf(move_target.x - global_position.x) < 24.0:
		return
	var feet := global_position.y + foot
	if arena.player.global_position.y > feet - 40.0:
		return
	var chest := global_position.y
	var x := global_position.x + sx * (radius * 0.6 + 32.0)
	var top := _ray(Vector2(x, feet - LEAP_RISE - 20.0), Vector2(x, feet - 24.0))
	if top.is_empty():
		return
	var rise: float = feet - top.position.y
	if rise > LEAP_RISE:
		return
	if not _ray(Vector2(global_position.x, chest), Vector2(global_position.x, chest - rise - 30.0)).is_empty():
		return
	leap_cd = 0.9
	leap_x = sx * maxf(speed, 150.0)
	vel = Vector2(leap_x, -sqrt(2.0 * GRAVITY * (rise + 34.0)))
	on_floor = false
	sprite.play("move")


func _next_spell(gap: float) -> void:
	var list: Array = phases[phase].spells
	spell = list[spell_i % list.size()]
	spell_i += 1
	state = "reposition"
	chase_t = 0.0
	tracking = false
	spell_t = gap
	also_t = 0.3
	var ppos: Vector2 = arena.player.global_position
	var lr: Rect2 = arena.lock_rect
	var inner := lr.grow_individual(-80.0, -50.0, -80.0, -90.0)
	if not ground:
		_plan_flight(ppos)
	elif spell.p == "charge":
		move_target = global_position
	elif spell.p == "labyrinth":
		# Asterion backs to the far wall so the maze's corridors stay clear of his body.
		move_target = Vector2(inner.end.x if ppos.x < lr.get_center().x else inner.position.x, global_position.y)
	elif spell.p in ["rain", "wall"]:
		move_target = Vector2(randf_range(inner.position.x, inner.end.x), inner.position.y + 20.0)
	else:
		# A walker keeps its side of the hunter unless that side is too short, so it never paces into a barrier.
		var reach := randf_range(180.0, 280.0) * minf(1.0, lr.size.x / 900.0)
		var side := signf(global_position.x - ppos.x)
		if side == 0.0:
			side = orbit_dir
		var room: float = inner.end.x - ppos.x if side > 0.0 else ppos.x - inner.position.x
		if room < reach * 0.7:
			side = -side
		move_target = Vector2(clampf(ppos.x + side * reach, inner.position.x, inner.end.x), global_position.y)
		tracking = true
		track_off = move_target.x - ppos.x


func _cast() -> void:
	state = "attack"
	if spell.p == "charge":
		charges_left = int(spell.get("count", 1))
		charge_phase = ""
		spell_t = 99.0
		return
	var anim: String = ["attack1", "attack2", "attack3"][spell_i % 3]
	if spell.p == "summon" and sprite.has_anim("summon"):
		anim = "summon"
	if not sprite.has_anim(anim):
		anim = "attack1"
	windup = 0.5 if not enraged else 0.35
	if CAST_ANIMS.get(kind_id, {}).has(spell.p):
		anim = "attack%d" % CAST_ANIMS[kind_id][spell.p]
		# The release pose starts halfway through these clips.
		sprite.play(anim, true, sprite.anim_length(anim) / (2.0 * windup))
	else:
		sprite.play(anim, true, maxf(1.0, sprite.anim_length(anim) / 0.9))
	sprite.flash(0.7, arena.region_color, 1.8)
	spell_t = float(spell.get("time", 1.5)) + windup


func _tick_boss_charge(delta: float, ppos: Vector2) -> void:
	charge_t += delta
	match charge_phase:
		"":
			charge_phase = "aim"
			charge_t = 0.0
			charge_dir = (ppos - global_position).normalized()
			if ground:
				charge_dir = Vector2(signf(ppos.x - global_position.x), 0.0)
			arena.fx.telegraph(global_position, global_position + charge_dir * 1400.0, _aim_time(), Color(1, 0.25, 0.2), self)
			sprite.play("attack1", true, sprite.anim_length("attack1") / _aim_time() if kind_id in CAST_ANIMS else 1.0)
			sprite.flash(0.9, Color(1, 0.3, 0.2), 2.0)
			sprite.set_facing(charge_dir.x < 0.0)
			Ctx.audio.sfx("charge", -4.0)
		"aim":
			vel = Vector2.ZERO
			if charge_t >= _aim_time():
				charge_phase = "dash"
				charge_t = 0.0
				Ctx.audio.sfx("dodge", 0.0, 0.6)
		"dash":
			vel = charge_dir * float(spell.get("speed", 1000.0)) * 0.8
			_integrate(delta)
			sprite.play("charge" if sprite.has_anim("charge") else "move")
			trail_t -= delta
			if trail_t <= 0.0 and String(spell.get("trail", "")) != "":
				trail_t = 0.035
				var kind: String = spell.trail
				for side in [-1.0, 1.0]:
					var b = arena.enemy_bullets.spawn(global_position, charge_dir.angle() + PI * 0.5 * side + randf_range(-0.3, 0.3), 60.0, String(spell.get("trail_look", kind)), arena.bullet_colors[0 if side < 0 else 1])
					b.shooter = self
					b.radius = Patterns.BulletField.HIT_RADIUS.get(kind, 6.0)
					b.cancel = not Patterns.BulletField.HEAVY.has(kind)
					b.accel = 40.0
					b.max_speed = 150.0
			var p := global_position
			var lr: Rect2 = arena.lock_rect.grow(-50.0)
			var walled := p.x < lr.position.x or p.x > lr.end.x or p.y < lr.position.y or p.y > lr.end.y
			# Asterion's horns bury in any forge masonry he rams, not only the arena edge.
			if kind_id == "pyro_apex" and charge_t > 0.1 and vel.x * charge_dir.x < float(spell.get("speed", 1000.0)) * 0.25:
				walled = true
			if walled or charge_t > 1.6:
				arena.shake(9.0)
				Ctx.audio.sfx("explosion", -6.0, 0.8)
				if spell.get("impact", "") == "rocks":
					_rockfall()
				else:
					var ring := {"p": "ring", "n": 14 + phase * 4, "spd": 150.0, "kind": "big"}
					if spell.has("trail_look"):
						ring.look = spell.trail_look
					Patterns.fire(arena, ring, self)
				if walled and spell.has("daze"):
					_daze(float(spell.daze))
				charge_phase = "recover"
				charge_t = 0.0
				vel = Vector2.ZERO
		"recover":
			if dazed > 0.0:
				dazed -= delta
				vel = Vector2.ZERO
				if int(charge_t * 10.0) % 2 == 0:
					var orbit := Vector2.from_angle(charge_t * 7.0) * Vector2(radius * 0.7, radius * 0.25)
					arena.fx.spark(global_position + Vector2(0, -radius * 1.5) + orbit, Color(1.0, 0.92, 0.55), 1)
				if dazed <= 0.0:
					sprite.set_tint(Color(1.25, 0.85, 0.85) if enraged else Color.WHITE)
					sprite.play("idle")
					charge_t = 0.0
				return
			if charge_t >= (0.35 if enraged else 0.55):
				charges_left -= 1
				charge_phase = ""
				if charges_left <= 0:
					charge_phase = ""
					spell_t = 0.0
					state = "move"
					if ground:
						_next_spell(0.6)
					else:
						_wind()


func _melee_hunter() -> bool:
	var h = arena.hunter
	return h != null and String(h.cdef.primary.kind) == "melee"


func _wind() -> void:
	casts_since_rest = 0
	pass_phase = ""
	var h = arena.hunter
	var feet: Vector2 = h.position if h.is_on_floor() else arena.safe_pos
	if _melee_hunter():
		var side := 1.0 if global_position.x >= feet.x else -1.0
		var x := clampf(feet.x + side * 42.0, arena.lock_rect.position.x + 32.0, arena.lock_rect.end.x - 32.0)
		var floor_hit := _ray(Vector2(x, feet.y - 36.0), Vector2(x, feet.y + 36.0))
		if not floor_hit.is_empty():
			feet = floor_hit.position
		move_target = feet - Vector2(0, minf(radius, 44.0))
		winded = 2.0 + global_position.distance_to(move_target) / (speed * 3.0)
	else:
		var hit := _ray(global_position, global_position + Vector2(0, 900.0))
		var y: float = hit.position.y if not hit.is_empty() and absf(h.position.x - global_position.x) > 320.0 else h.position.y
		move_target = Vector2(global_position.x, y - radius)
		winded = 1.1
	vel = Vector2.ZERO
	sprite.play("hurt" if sprite.has_anim("hurt") else "idle", true)
	sprite.set_tint(Color(0.85, 0.85, 1.0))
	Ctx.audio.sfx("warden_fall", -5.0, 1.0, 0.02)
	arena.fx.shockwave(move_target, radius, Color(1.0, 0.85, 0.4))


func _tick_winded(delta: float) -> void:
	winded -= delta
	global_position = global_position.move_toward(move_target, speed * 3.0 * delta)
	if global_position == move_target and not taught_winded:
		taught_winded = true
		arena.hud.callout("WINDED. STRIKE NOW!", Color(1.0, 0.85, 0.4))
	if int(winded * 10.0) % 3 == 0:
		var orbit := Vector2.from_angle(winded * 7.0) * Vector2(radius * 0.7, radius * 0.25)
		arena.fx.spark(global_position + Vector2(0, -radius * 1.5) + orbit, Color(1.0, 0.92, 0.55), 1)
	if winded <= 0.0:
		sprite.set_tint(Color(1.25, 0.85, 0.85) if enraged else Color.WHITE)
		sprite.play("idle")
		_next_spell(0.4)


# A ground-shaking blow costs the warden its footing and whatever it was winding up or charging.
func reel(t: float) -> void:
	if not alive or state == "spawn" or invuln > 0.0 or winded > 0.0 or dazed > 0.0:
		return
	reeling = maxf(reeling, t)
	windup = 0.0
	pass_phase = ""
	charges_left = 0
	charge_phase = ""
	spell_t = 0.0
	state = "move"
	vel.x = 0.0
	arena.fx.clear_telegraphs(self)
	sprite.play("hurt" if sprite.has_anim("hurt") else "idle", true)
	sprite.set_tint(Color(0.9, 0.85, 0.8))
	sprite.flash(0.8, Color(1.0, 0.85, 0.6), 1.5)
	arena.fx.text_pop(global_position + Vector2(0, -radius * 2.0), "REELING", Color(1.0, 0.85, 0.6), 1.0)


func _tick_reel(delta: float) -> void:
	reeling -= delta
	vel = vel.lerp(Vector2(0.0, vel.y if ground else 0.0), clampf(delta * 6.0, 0.0, 1.0))
	_integrate(delta)
	if int(reeling * 10.0) % 3 == 0:
		var orbit := Vector2.from_angle(reeling * 9.0) * Vector2(radius * 0.7, radius * 0.25)
		arena.fx.spark(global_position + Vector2(0, -radius * 1.5) + orbit, Color(1.0, 0.85, 0.6), 1)
	if reeling <= 0.0:
		sprite.set_tint(Color(1.25, 0.85, 0.85) if enraged else Color.WHITE)
		sprite.play("idle")
		_next_spell(0.4)


func _aim_time() -> float:
	return float(spell.get("aim", 0.6)) * (0.8 if enraged else 1.0)


# A warden that charges into the arena wall staggers: the opening the fight is built around.
func _daze(t: float) -> void:
	dazed = t
	vel = Vector2.ZERO
	sprite.play("hurt" if sprite.has_anim("hurt") else "idle", true)
	sprite.set_tint(Color(0.8, 0.8, 1.0))
	sprite.flash(1.0, Color(1.0, 0.95, 0.7), 2.0)
	arena.fx.shockwave(global_position, radius * 1.6, Color(1.0, 0.9, 0.6))
	Ctx.audio.sfx("warden_fall", -4.0, 0.84, 0.02)
	if not taught_daze:
		taught_daze = true
		arena.hud.callout("DAZED. STRIKE NOW!", Color(1.0, 0.85, 0.4))


# The impact shakes loose stones from the ravine wall: they fall near the point of impact, then the dust settles.
func _rockfall() -> void:
	var vr: Rect2 = arena.view_rect
	var near := global_position.x
	for i in 6 + phase * 2:
		var x := clampf(near + randf_range(-340.0, 340.0), vr.position.x + 20.0, vr.end.x - 20.0)
		var b = arena.enemy_bullets.spawn(Vector2(x, vr.position.y - 12.0), PI * 0.5, 40.0, spell.get("impact_look", "rock"), arena.bullet_colors[0])
		b.shooter = self
		b.delay = randf_range(0.15, 0.9)
		b.grav = 520.0
		b.life = 4.0


func hit(dmg: float, from: Vector2, knock := 0.0) -> bool:
	if not alive or not targetable or invuln > 0.0:
		return false
	if dazed > 0.0:
		dmg *= 1.6
	elif winded > 0.0:
		dmg *= 1.3
	var killed := super.hit(dmg, from, 0.0)
	if alive and phase < phases.size() - 1 and hp / max_hp <= phase_threshold(phase + 1):
		_enter_phase(phase + 1)
	return killed


func _enter_phase(i: int) -> void:
	phase = i
	spell_i = 0
	charges_left = 0
	charge_phase = ""
	var staggered := dazed > 0.0 or winded > 0.0 or reeling > 0.0
	dazed = 0.0
	winded = 0.0
	reeling = 0.0
	casts_since_rest = 0
	pass_phase = ""
	invuln = 1.8
	targetable = false
	emitters_clear()
	arena.phase_break(self)
	if i == phases.size() - 1:
		enraged = true
		sprite.set_tint(Color(1.25, 0.85, 0.85))
		speed *= 1.25
	elif staggered:
		# The phase break cuts a daze, wind or reel short; drop its tint with it.
		sprite.set_tint(Color.WHITE)
	sprite.flash(1.0, arena.region_color, 0.8)
	if sprite.has_anim("phase"):
		sprite.play("phase", true)
	phase_changed.emit(i, phases[i].name)
	spell = {}
	state = "move"
	_next_spell(1.8)


func emitters_clear() -> void:
	for e in arena.emitters:
		if e.owner == self:
			e.done = true
	arena.fx.clear_telegraphs(self)


func _die() -> void:
	emitters_clear()
	if kind_id == "winter_apex":
		alive = false
		targetable = false
		sprite.kneel_at_oath()
		died.emit(self)
		queue_free()
		return
	super._die()
