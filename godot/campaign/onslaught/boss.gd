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
var taught_winded := false
var title := ""

const GROUND_BOSSES := ["m_werebear", "m_orc_rider", "m_werewolf", "m_knight_templar", "m_minotaur", "m_flame_golem"]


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
	global_position = Vector2(vr.get_center().x, vr.position.y - 80.0)
	if ground:
		global_position = arena.warden_drop_point()
	move_target = Vector2(vr.get_center().x, vr.position.y + vr.size.y * 0.3)


func phase_threshold(i: int) -> float:
	return 1.0 - float(i) / phases.size()


func _process(delta: float) -> void:
	if not alive:
		return
	state_t += delta
	contact_cd = maxf(0.0, contact_cd - delta)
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
	if winded > 0.0:
		_tick_winded(delta)
	elif charges_left > 0 or charge_phase != "":
		_tick_boss_charge(delta, ppos)
	else:
		_tick_spell(delta, ppos)
	var lr: Rect2 = arena.lock_rect.grow(-30.0)
	global_position.x = clampf(global_position.x, lr.position.x, lr.end.x)
	if not ground:
		global_position.y = clampf(global_position.y, lr.position.y + 40.0, lr.end.y - 60.0)
	if state != "attack" and absf(vel.x) > 10.0:
		sprite.set_facing(vel.x < 0.0)
	elif state == "attack":
		sprite.set_facing(ppos.x < global_position.x)
	var player = arena.player
	if player and player.alive and contact_cd <= 0.0 and player.is_vulnerable():
		var d := global_position.distance_to(ppos)
		if charge_phase == "dash" and d < radius + player.hit_radius:
			contact_cd = 1.0
			arena.damage_player(global_position)
		elif d < radius * 0.8 and d > 0.01:
			player.global_position = global_position + (ppos - global_position) / d * radius * 0.8


func _tick_spell(delta: float, ppos: Vector2) -> void:
	spell_t -= delta
	if not spell.is_empty() and spell.has("also"):
		also_t -= delta
		if also_t <= 0.0:
			var sub: Dictionary = spell.also
			also_t = float(sub.get("every", 1.0))
			Patterns.fire(arena, sub, self)
	if state == "reposition":
		var to := move_target - global_position
		vel = vel.lerp(to.normalized() * speed * (1.4 if enraged else 1.0), clampf(delta * 3.0, 0.0, 1.0)) if to.length() > 12.0 else vel.lerp(Vector2.ZERO, clampf(delta * 5.0, 0.0, 1.0))
		_integrate(delta)
		sprite.play("move" if vel.length() > 20.0 else "idle")
		if spell_t <= 0.0:
			_cast()
		return
	vel = vel.lerp(Vector2.ZERO, clampf(delta * 3.0, 0.0, 1.0))
	_integrate(delta)
	if windup > 0.0:
		windup -= delta
		if windup <= 0.0:
			var busy_time := Patterns.fire(arena, spell, self)
			spell_t = maxf(spell_t, busy_time)
		return
	if sprite.is_done() and state == "attack":
		sprite.play("idle")
	if spell_t <= 0.0:
		_next_spell(0.7 if not enraged else 0.4)


func _integrate(delta: float) -> void:
	if ground:
		var vy := vel.y
		vel.y = vy if not on_floor else 0.0
		_move_ground(delta)
	else:
		global_position += vel * delta


func _next_spell(gap: float) -> void:
	var list: Array = phases[phase].spells
	spell = list[spell_i % list.size()]
	spell_i += 1
	state = "reposition"
	spell_t = gap
	also_t = 0.3
	var ppos: Vector2 = arena.player.global_position
	var lr: Rect2 = arena.lock_rect
	var inner := lr.grow_individual(-80.0, -50.0, -80.0, -90.0)
	if spell.p == "charge":
		move_target = global_position
	elif spell.p in ["rain", "wall"]:
		move_target = Vector2(randf_range(inner.position.x, inner.end.x), inner.position.y + 20.0)
	elif not ground and _melee_hunter():
		var ang := randf_range(PI * 1.2, PI * 1.8)
		var reach := randf_range(110.0, 165.0)
		move_target = (ppos + Vector2.from_angle(ang) * reach).clamp(inner.position, inner.end)
	else:
		var ang := randf_range(PI * 1.1, PI * 1.9)
		var reach := randf_range(180.0, 280.0) * minf(1.0, lr.size.x / 900.0)
		move_target = (ppos + Vector2.from_angle(ang) * reach).clamp(inner.position, inner.end)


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
	sprite.play(anim, true, maxf(1.0, sprite.anim_length(anim) / 0.9))
	sprite.flash(0.7, arena.region_color, 1.8)
	windup = 0.5 if not enraged else 0.35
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
			arena.telegraph_line(global_position, charge_dir.angle(), 1400.0, _aim_time(), Color(1, 0.25, 0.2))
			sprite.play("attack1", true)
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
			sprite.play("move")
			trail_t -= delta
			if trail_t <= 0.0 and String(spell.get("trail", "")) != "":
				trail_t = 0.035
				var kind: String = spell.trail
				for side in [-1.0, 1.0]:
					var b = arena.enemy_bullets.spawn(global_position, charge_dir.angle() + PI * 0.5 * side + randf_range(-0.3, 0.3), 60.0, kind, arena.bullet_colors[0 if side < 0 else 1])
					b.accel = 40.0
					b.max_speed = 150.0
			var p := global_position
			var lr: Rect2 = arena.lock_rect.grow(-50.0)
			var walled := p.x < lr.position.x or p.x > lr.end.x or p.y < lr.position.y or p.y > lr.end.y
			if walled or charge_t > 1.6:
				arena.shake(9.0)
				Ctx.audio.sfx("explosion", -6.0, 0.8)
				if spell.get("impact", "") == "rocks":
					_rockfall()
				else:
					var ring := {"p": "ring", "n": 14 + phase * 4, "spd": 150.0, "kind": "big"}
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


# A flier spent from a charge run sinks to the floor and hangs there: the window melee hunters fight for.
func _wind() -> void:
	winded = 2.0 if _melee_hunter() else 1.1
	var feet: float = arena.hunter.position.y
	var hit: Dictionary = _ray(global_position, global_position + Vector2(0, 900.0))
	if absf(arena.hunter.position.x - global_position.x) > 320.0 and not hit.is_empty():
		feet = hit.position.y
	move_target = Vector2(global_position.x, feet - radius * 1.0)
	sprite.play("hurt" if sprite.has_anim("hurt") else "idle", true)
	sprite.set_tint(Color(0.85, 0.85, 1.0))
	Ctx.audio.sfx("block", -2.0, 0.5)
	if not taught_winded:
		taught_winded = true
		arena.hud.callout("WINDED. STRIKE NOW!", Color(1.0, 0.85, 0.4))


func _tick_winded(delta: float) -> void:
	winded -= delta
	var to := move_target - global_position
	vel = vel.lerp(to * 5.0, clampf(delta * 6.0, 0.0, 1.0)).limit_length(speed * 3.0)
	_integrate(delta)
	if int(winded * 10.0) % 3 == 0:
		var orbit := Vector2.from_angle(winded * 7.0) * Vector2(radius * 0.7, radius * 0.25)
		arena.fx.spark(global_position + Vector2(0, -radius * 1.5) + orbit, Color(1.0, 0.92, 0.55), 1)
	if winded <= 0.0:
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
	Ctx.audio.sfx("block", 2.0, 0.6)
	if not taught_daze:
		taught_daze = true
		arena.hud.callout("DAZED. STRIKE NOW!", Color(1.0, 0.85, 0.4))


# The impact shakes loose stones from the ravine wall: they fall near the point of impact, then the dust settles.
func _rockfall() -> void:
	var vr: Rect2 = arena.view_rect
	var near := global_position.x
	for i in 6 + phase * 2:
		var x := clampf(near + randf_range(-340.0, 340.0), vr.position.x + 20.0, vr.end.x - 20.0)
		var b = arena.enemy_bullets.spawn(Vector2(x, vr.position.y - 12.0), PI * 0.5, 40.0, "rock", arena.bullet_colors[0])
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
	dazed = 0.0
	winded = 0.0
	invuln = 1.8
	targetable = false
	emitters_clear()
	arena.phase_break(self)
	if i == phases.size() - 1:
		enraged = true
		sprite.set_tint(Color(1.25, 0.85, 0.85))
		speed *= 1.25
	sprite.flash(1.0, arena.region_color, 0.8)
	phase_changed.emit(i, phases[i].name)
	spell = {}
	state = "move"
	_next_spell(1.8)


func emitters_clear() -> void:
	for e in arena.emitters:
		if e.owner == self:
			e.done = true


func _die() -> void:
	emitters_clear()
	super._die()
