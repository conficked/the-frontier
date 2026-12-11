extends CharacterBody2D

const Ctx = preload("res://campaign/onslaught/ctx.gd")
const Db = preload("res://campaign/onslaught/db.gd")
const ActorSprite = preload("res://campaign/onslaught/actor_sprite.gd")

const GRAVITY := 2400.0
const JUMP := -860.0
const SCALE := 2.0

var world
var id := ""
var def: Dictionary
var role := ""
var sprite: ActorSprite
var overlay: Node2D
var hp := 1.0
var max_hp := 1.0
var downed := false
var revive := 0.0
var invuln := 0.0
var facing := 1.0
var attack_cd := 1.0
var skill_cd := 4.0
var ward_cd := 14.0
var ward_t := 0.0
var taunt_t := 0.0
var bark_text := ""
var bark_t := 0.0
var bark_cd := 0.0
var far_t := 0.0
var stuck_t := 0.0
var _last_x := 0.0
var lunge_t := 0.0
var beam_to := Vector2.INF
var beam_t := 0.0
var core_offset := Vector2(0, -16)
var _anim := ""
var target = null
var target_t := 0.0
var moving := true
var react_t := 0.0
var react_delay := 0.3
var leash := 90.0
var spread := 60.0
var idle_t := 1.0
var shuffle_x := 0.0
var travel_dir := 1.0
var travel_from := 0.0
var climb_t := 0.0
var jump_delay := 0.5
var drop_t := 0.0
var dodge_cd := 0.0
var dodge_t := 0.0
var dodge_dir := 1.0
var retreat_t := 0.0
var guard_t := 0.0
var raiser = null
var helped_t := 0.0

const ENGAGE := 380.0


func setup(w, companion_id: String) -> void:
	world = w
	id = companion_id
	def = Db.COMPANIONS[id]
	role = def.role
	max_hp = float(def.hp)
	hp = max_hp
	collision_layer = 0
	collision_mask = 3
	floor_snap_length = 12.0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(14, 34)
	shape.shape = rect
	shape.position = Vector2(0, -17)
	add_child(shape)
	sprite = ActorSprite.new()
	add_child(sprite)
	sprite.setup(def.actor, SCALE)
	sprite.position = Vector2(0, -sprite._shadow_y)
	sprite.set_outline(Color(def.color, 0.55))
	sprite.play("idle")
	core_offset = Vector2(0, -sprite._shadow_y)
	overlay = Node2D.new()
	overlay.z_index = 5
	add_child(overlay)
	overlay.draw.connect(_draw_overlay)
	attack_cd = randf_range(0.4, 1.0)
	spread = 45.0 + 32.0 * float(world.party.size()) + (40.0 if role == "healer" else 0.0)
	leash = randf_range(70.0, 120.0)


func core_position() -> Vector2:
	return global_position + core_offset


func restore() -> void:
	hp = max_hp
	downed = false
	revive = 0.0
	raiser = null
	helped_t = 0.0
	invuln = 1.0
	sprite.play("idle", true)
	sprite.modulate = Color.WHITE


func bark(key: String, force := false) -> void:
	if downed or (bark_cd > 0.0 and not force):
		return
	var lines: Array = def.barks.get(key, [])
	if lines.is_empty():
		return
	bark_text = lines.pick_random()
	bark_t = 3.2
	bark_cd = 7.0


func _physics_process(delta: float) -> void:
	if world == null or world.mode != "field" or world.hunter == null:
		return
	bark_t = maxf(0.0, bark_t - delta)
	bark_cd = maxf(0.0, bark_cd - delta)
	invuln = maxf(0.0, invuln - delta)
	beam_t = maxf(0.0, beam_t - delta)
	guard_t = maxf(0.0, guard_t - delta)
	overlay.queue_redraw()
	velocity.y = minf(velocity.y + GRAVITY * delta, 1400.0)
	if drop_t > 0.0:
		drop_t -= delta
		if drop_t <= 0.0:
			set_collision_mask_value(2, true)
	if downed:
		velocity.x = 0.0
		move_and_slide()
		return
	var h = world.hunter
	if h.dead:
		velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
		move_and_slide()
		return
	_check_bullets()
	_pick_target(delta, h)
	var ally = _ally_to_raise()
	_move(delta, h, ally)
	if ally != null and global_position.distance_to(ally.global_position) < 36.0:
		ally.helped_t = 0.15
		facing = signf(ally.global_position.x - global_position.x) if absf(ally.global_position.x - global_position.x) > 2.0 else facing
		if role == "healer":
			_fight(delta, h, null)
	else:
		_fight(delta, h, target)
	_animate()


# Each companion holds its own target for a beat instead of all snapping to whatever is nearest.
func _pick_target(delta: float, h) -> void:
	target_t -= delta
	if target != null and (not is_instance_valid(target) or not target.alive or not target.targetable):
		target = null
	if target != null and target_t > 0.0 and target.global_position.distance_to(h.position) < ENGAGE + 80.0:
		return
	var best = null
	var best_score := INF
	for m in world.monsters:
		if not is_instance_valid(m) or not m.alive or not m.targetable:
			continue
		var to_hunter: float = m.global_position.distance_to(h.position)
		if to_hunter > ENGAGE:
			continue
		var score: float = m.global_position.distance_to(global_position) + 0.6 * to_hunter
		if role == "tank" and m.get("aggro") == null:
			score -= 160.0
		elif role == "dps" and (m.elite or m.is_boss):
			score -= 90.0
		if m == target:
			score -= 60.0
		if score < best_score:
			best_score = score
			best = m
	target = best
	target_t = randf_range(1.4, 2.8)


func _ally_to_raise():
	var best = null
	var bd := 520.0
	for c in world.party:
		if c == self or not is_instance_valid(c) or not c.downed:
			continue
		var claimed: bool = c.raiser != null and c.raiser != self and is_instance_valid(c.raiser) and not c.raiser.downed
		if claimed:
			continue
		var d: float = c.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = c
	if best != null:
		best.raiser = self
	return best


func _move(delta: float, h, ally) -> void:
	if absf(h.position.x - travel_from) > 50.0:
		travel_dir = signf(h.position.x - travel_from)
		travel_from = h.position.x
	dodge_cd = maxf(0.0, dodge_cd - delta)
	retreat_t = maxf(0.0, retreat_t - delta)
	var want_x: float = global_position.x
	var pace := 1.0
	if dodge_t > 0.0:
		dodge_t -= delta
		want_x = global_position.x + dodge_dir * 120.0
		pace = 1.5
	elif ally != null:
		want_x = ally.global_position.x
		moving = false
	elif lunge_t > 0.0:
		lunge_t -= delta
		want_x = global_position.x + facing * 200.0
		pace = 1.6
	elif target != null:
		want_x = _combat_x(h)
		moving = false
	else:
		want_x = _follow_x(delta, h)
		if not moving:
			pace = 0.35
	if world.lock_state != "":
		want_x = clampf(want_x, world.lock_rect.position.x + 24.0, world.lock_rect.end.x - 24.0)
	var dx: float = want_x - global_position.x
	var speed: float = float(def.speed) * pace
	if absf(h.position.x - global_position.x) > 300.0:
		speed *= 1.35
	velocity.x = move_toward(velocity.x, clampf(dx * 4.0, -speed, speed), 1700.0 * delta)
	if absf(dx) < 8.0:
		velocity.x = move_toward(velocity.x, 0.0, 2400.0 * delta)
	if dodge_t <= 0.0:
		if target != null and absf(target.global_position.x - global_position.x) > 4.0 and ally == null:
			facing = signf(target.global_position.x - global_position.x)
		elif absf(velocity.x) > 25.0:
			facing = signf(velocity.x)
	_dodge()
	_climb(delta, h, dx)
	move_and_slide()
	var view: Rect2 = world.view_rect.grow(60.0)
	var outside_lock: bool = world.lock_state != "" and (global_position.x < world.lock_rect.position.x or global_position.x > world.lock_rect.end.x)
	var far: bool = global_position.distance_to(h.position) > 520.0 or not view.has_point(global_position) or outside_lock
	if absf(dx) > 40.0 and absf(global_position.x - _last_x) < 1.0:
		stuck_t += delta
	else:
		stuck_t = 0.0
	_last_x = global_position.x
	if stuck_t > 1.5:
		stuck_t = 0.0
		far_t = 99.0
	far_t = far_t + delta if far else 0.0
	if far_t > (0.15 if outside_lock else 1.1) or global_position.y > world._fall_limit(global_position.x):
		far_t = 0.0
		_regroup(h)


# Out of combat: trail behind the hunter's direction of travel on a loose leash, with a human beat of hesitation.
func _follow_x(delta: float, h) -> float:
	var home: float = h.position.x - travel_dir * spread
	if not moving:
		var gap: float = absf(h.position.x - global_position.x)
		if gap > leash or absf(home - global_position.x) > leash * 1.6 or absf(h.position.y - global_position.y) > 60.0:
			react_t += delta
			if react_t > react_delay:
				moving = true
				react_t = 0.0
		else:
			react_t = 0.0
			idle_t -= delta
			if idle_t <= 0.0:
				idle_t = randf_range(2.5, 5.5)
				shuffle_x = global_position.x + randf_range(-26.0, 26.0) if randf() < 0.6 else global_position.x
				if randf() < 0.5:
					facing = signf(h.position.x - global_position.x) if absf(h.position.x - global_position.x) > 4.0 else facing
			return shuffle_x
	if absf(home - global_position.x) < 14.0:
		moving = false
		react_delay = randf_range(0.15, 0.55)
		leash = randf_range(70.0, 120.0) + 18.0 * float(def.slot % 3)
		spread = randf_range(40.0, 70.0) + 32.0 * float(maxi(0, world.party.find(self))) + (40.0 if role == "healer" else 0.0)
		shuffle_x = global_position.x
		idle_t = randf_range(0.8, 2.5)
	return home


func _combat_x(h) -> float:
	var tx: float = target.global_position.x
	var my_side: float = signf(global_position.x - tx) if absf(global_position.x - tx) > 4.0 else -travel_dir
	var hunter_side: float = signf(h.position.x - tx) if absf(h.position.x - tx) > 4.0 else my_side
	var want: float
	match role:
		"tank":
			want = tx + hunter_side * 34.0
		"healer":
			want = h.position.x + hunter_side * 120.0
		_:
			if def.ranged:
				want = tx + hunter_side * (230.0 + 26.0 * float(def.slot % 3))
				if absf(global_position.x - tx) < 110.0:
					want = tx + my_side * 260.0
			else:
				want = tx + my_side * (130.0 if retreat_t > 0.0 else 46.0)
	return clampf(want, h.position.x - ENGAGE, h.position.x + ENGAGE)


func _climb(_delta: float, h, dx: float) -> void:
	var hunter_above: bool = h.position.y < global_position.y - 60.0 and h.is_on_floor() and target == null
	climb_t = climb_t + get_physics_process_delta_time() if hunter_above else 0.0
	if not is_on_floor():
		return
	if is_on_wall() and absf(dx) > 20.0:
		velocity.y = JUMP
	elif climb_t > jump_delay and absf(h.position.x - global_position.x) < 170.0:
		velocity.y = JUMP
		climb_t = 0.0
		jump_delay = randf_range(0.3, 0.8)
	elif target != null and not def.ranged and role != "healer" and target.global_position.y < core_position().y - 50.0 and absf(target.global_position.x - global_position.x) < 70.0 and attack_cd < 0.2:
		velocity.y = JUMP * 0.85
	elif h.position.y > global_position.y + 60.0 and h.is_on_floor() and absf(h.position.x - global_position.x) < 220.0 and drop_t <= 0.0 and _on_ledge():
		drop_t = 0.3
		set_collision_mask_value(2, false)
		velocity.y = 60.0


func _on_ledge() -> bool:
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var body = hit.get_collider()
		if hit.get_normal().y < -0.5 and body is CollisionObject2D and body.collision_layer == 2:
			return true
	return false


# Sidestep or hop shots that are about to land, if they read it in time.
func _dodge() -> void:
	if dodge_cd > 0.0 or not is_on_floor():
		return
	var me := core_position()
	for b in world.enemy_bullets.bullets:
		var rel: Vector2 = me - b.pos
		if rel.length_squared() > 8100.0:
			continue
		var spd: float = b.vel.length()
		if spd < 40.0 or b.vel.dot(rel) < 0.85 * spd * rel.length():
			continue
		dodge_cd = randf_range(0.7, 1.3)
		if randf() > 0.65:
			return
		if absf(b.vel.y) < absf(b.vel.x) * 0.6 and randf() < 0.6:
			velocity.y = JUMP * 0.8
		else:
			dodge_dir = signf(rel.x) if absf(rel.x) > 2.0 else -facing
			dodge_t = 0.22
		return


func _regroup(h) -> void:
	var side: float = -travel_dir
	global_position = h.position + Vector2(side * (20.0 + 14.0 * float(def.slot)), -6.0)
	velocity = Vector2.ZERO
	moving = false
	world.fx.burst(core_position(), def.color, 18.0)


func _fight(delta: float, h, foe) -> void:
	attack_cd -= delta
	skill_cd -= delta
	ward_cd -= delta
	taunt_t = maxf(0.0, taunt_t - delta)
	ward_t = maxf(0.0, ward_t - delta)
	match role:
		"tank":
			_tank(delta, foe)
		"healer":
			_healer(delta, h, foe)
		_:
			_dps(foe)


func _tank(delta: float, foe) -> void:
	var center := core_position() + Vector2(facing * 12.0, 0.0)
	var gone: Array = world.enemy_bullets.cancel_arc(center, 0.0 if facing > 0 else PI, 56.0, 150.0)
	if not gone.is_empty():
		guard_t = 0.35
		for p in gone:
			world.fx.spark(p, Color(0.75, 0.85, 1.0), 1)
		Ctx.audio.sfx("deflect", -16.0, randf_range(0.85, 1.05), 0.05, 0.08)
	if skill_cd <= 0.0 and foe != null:
		skill_cd = 9.0
		taunt_t = 3.0
		if world.taunt(self, 360.0) == 0:
			skill_cd = 2.0
		world.fx.shockwave(core_position(), 140.0, Color(1.0, 0.75, 0.35))
		Ctx.audio.sfx("boss_warn", -12.0, 1.6)
		bark("taunt", true)
	if foe != null and attack_cd <= 0.0 and absf(foe.global_position.x - global_position.x) < 80.0 and absf(foe.global_position.y - core_position().y) < 60.0:
		attack_cd = 0.9
		sprite.play("attack%d" % randi_range(1, 3), true)
		world.deal_damage(foe, float(def.damage) * world.party_power(), core_position(), 120.0, self)
		world.fx.slash_line(core_position() + Vector2(facing * 10, -10), core_position() + Vector2(facing * 60, 12), def.color)
		Ctx.audio.sfx("slash2", -12.0, 0.9)


func _dps(foe) -> void:
	if foe == null or attack_cd > 0.0:
		return
	var to: Vector2 = foe.global_position - core_position()
	if def.ranged:
		if to.length() > 600.0:
			return
		attack_cd = float(def.rate)
		sprite.play("attack%d" % randi_range(1, 2), true)
		var shot := String(def.get("shot", "arrow"))
		var fire := shot == "fire"
		var homing := float(def.get("homing", 0.0))
		world.player_shots.spawn(core_position() + Vector2(facing * 14.0, -2.0), to.angle(), float(def.get("shot_speed", 760.0)), float(def.damage) * world.party_power(), shot, def.color, 0 if fire else 1, homing)["src"] = self
		if fire:
			Ctx.audio.sfx("fireball1", -18.0, randf_range(1.05, 1.25), 0.05, 0.06)
		else:
			Ctx.audio.sfx("bow1", -16.0, randf_range(1.0, 1.15), 0.05, 0.06)
		if skill_cd <= 0.0:
			skill_cd = 7.0
			if def.get("volley", "fan") == "ring":
				for p in world.enemy_bullets.cancel_circle(core_position(), 110.0):
					world.fx.spark(p, def.color, 1)
				world.fx.shockwave(core_position(), 110.0, def.color)
				for k in 10:
					world.player_shots.spawn(core_position(), TAU * k / 10.0, 420.0, float(def.damage) * 1.2 * world.party_power(), "fire", def.color, 0, 2.5)["src"] = self
				Ctx.audio.sfx("fireball2", -12.0, 1.1)
			else:
				for k in 5:
					world.player_shots.spawn(core_position(), to.angle() + (k - 2) * 0.12, 820.0, float(def.damage) * 1.4 * world.party_power(), "arrow", Color(1, 0.9, 0.5), 2)["src"] = self
			bark("skill")
	else:
		if absf(to.x) > 90.0 or absf(to.y) > 70.0:
			if skill_cd <= 0.0 and absf(to.x) < 260.0 and is_on_floor():
				skill_cd = float(def.get("lunge_cd", 6.0))
				lunge_t = 0.25
				bark("skill")
			return
		attack_cd = float(def.rate)
		sprite.play("attack%d" % randi_range(1, 3), true)
		var reach := Rect2(core_position() + Vector2(-10.0 if facing > 0 else -100.0, -46.0), Vector2(110.0, 86.0))
		for m in world.monsters.duplicate():
			if is_instance_valid(m) and m.alive and reach.has_point(m.global_position):
				world.deal_damage(m, float(def.damage) * world.party_power(), core_position(), 200.0, self)
		world.fx.slash_line(core_position() + Vector2(facing * 4, -30), core_position() + Vector2(facing * 90, 20), def.color)
		Ctx.audio.sfx("slash3", -10.0, 0.75 if float(def.rate) >= 0.8 else 1.15)
		if randf() < 0.4:
			retreat_t = randf_range(0.3, 0.55)


func _healer(_delta: float, h, foe) -> void:
	var low: bool = h.hearts <= 2
	if skill_cd <= 0.0:
		var downed_ally = null
		var tank_low = null
		var hurt_ally = null
		for c in world.party:
			if c == self or not is_instance_valid(c):
				continue
			if c.downed and downed_ally == null:
				downed_ally = c
			elif not c.downed and c.role == "tank" and c.hp < c.max_hp * 0.5:
				tank_low = c
			elif not c.downed and c.hp < c.max_hp and hurt_ally == null:
				hurt_ally = c
		if low and h.hearts < h.max_hearts:
			skill_cd = 8.0
			world.heal(1, "MEND")
			_beam(h.core_position())
			bark("save", true)
		elif tank_low != null:
			skill_cd = 6.0
			tank_low.hp = minf(tank_low.max_hp, tank_low.hp + 3.0)
			_beam(tank_low.core_position())
		elif downed_ally != null and downed_ally.global_position.distance_to(global_position) < 260.0:
			skill_cd = 9.0
			downed_ally.restore()
			downed_ally.hp = maxf(1.0, downed_ally.max_hp * 0.4)
			_beam(downed_ally.core_position())
			bark("revive", true)
		elif h.hearts < h.max_hearts:
			skill_cd = 14.0
			world.heal(1, "MEND")
			_beam(h.core_position())
		elif hurt_ally != null:
			skill_cd = 6.0
			hurt_ally.hp = minf(hurt_ally.max_hp, hurt_ally.hp + 2.0)
			_beam(hurt_ally.core_position())
		if skill_cd > 0.0:
			world.heal_threat(self, 18.0)
	if ward_cd <= 0.0 and world.enemy_bullets.bullets.size() > 90:
		ward_cd = 20.0
		ward_t = 2.6
		Ctx.audio.sfx("power_up", -8.0, 0.8)
		bark("ward", true)
	if ward_t > 0.0:
		for p in world.enemy_bullets.cancel_circle(h.core_position(), 78.0):
			world.fx.spark(p, Color(1, 0.95, 0.6), 1)
	if foe != null and attack_cd <= 0.0 and core_position().distance_to(foe.global_position) < 520.0:
		attack_cd = float(def.rate)
		world.player_shots.spawn(core_position(), (foe.global_position - core_position()).angle(), 360.0, float(def.damage) * world.party_power(), "big", def.color, 0, 1.0, 9.0, true)["src"] = self


func _beam(to: Vector2) -> void:
	beam_to = to
	beam_t = 0.45
	sprite.play("heal" if sprite.has_anim("heal") else "attack1", true)
	Ctx.audio.sfx("heal", -8.0, 1.2)
	world.fx.burst(to, Color(1, 0.95, 0.6), 20.0)


func _check_bullets() -> void:
	if invuln > 0.0:
		return
	var hits: Array = world.enemy_bullets.cancel_circle(core_position(), 9.0)
	if not hits.is_empty():
		take_hit()


func take_contact(from: Vector2) -> void:
	var frontal: bool = role == "tank" and signf(from.x - global_position.x) == facing
	take_hit(0.5 if frontal else 1.0)


func take_hit(amount := 1.0) -> void:
	if downed or invuln > 0.0:
		return
	if world.relic("silver_pin"):
		amount *= 0.7
	hp -= amount
	invuln = 0.9
	sprite.flash(1.0, Color(1, 0.3, 0.3))
	if hp <= 0.0:
		downed = true
		revive = 0.0
		sprite.play("death", true)
		Ctx.audio.sfx("player_hit", -6.0, 0.8)
		world.fx.text_pop(core_position() + Vector2(0, -40), "%s IS DOWN" % String(def.short).to_upper(), Color(1, 0.4, 0.4), 1.2)
		for c in world.party:
			if c != self and is_instance_valid(c):
				c.bark("ally_down")
	else:
		sprite.play("hurt", true)


func tick_revive(delta: float, by: Vector2) -> bool:
	if not downed:
		return false
	helped_t = maxf(0.0, helped_t - delta)
	var near := by.distance_to(global_position) < 46.0
	if near or helped_t > 0.0:
		revive += delta * ((1.0 if near else 0.0) + (0.7 if helped_t > 0.0 else 0.0))
		if revive >= 1.6:
			restore()
			hp = maxf(1.0, max_hp * 0.5)
			world.fx.burst(core_position(), def.color, 30.0)
			Ctx.audio.sfx("heal", -4.0)
			bark("revived", true)
		return true
	revive = maxf(0.0, revive - delta * 0.5)
	return false


func _animate() -> void:
	sprite.set_facing(facing < 0.0)
	if sprite.is_done() or _anim in ["idle", "move"]:
		var want := "move" if absf(velocity.x) > 30.0 else "idle"
		if want != _anim or sprite.is_done():
			sprite.play(want)
			_anim = want
	if invuln > 0.0:
		sprite.modulate = Color(1.25, 1.25, 1.35, 0.85)
	else:
		sprite.modulate = Color.WHITE


func _draw_overlay() -> void:
	var c := core_offset
	if role == "tank" and not downed and (guard_t > 0.0 or taunt_t > 0.0):
		var base := 0.0 if facing > 0 else PI
		var glow := maxf(guard_t / 0.35, 0.6 if taunt_t > 0.0 else 0.0)
		overlay.draw_arc(c + Vector2(facing * 12.0, 0), 56.0, base - 1.3, base + 1.3, 18, Color(0.7, 0.85, 1.0, 0.7 * glow), 2.0)
	if ward_t > 0.0 and world.hunter != null:
		var hc: Vector2 = world.hunter.core_position() - global_position
		overlay.draw_circle(hc, 78.0, Color(1, 0.95, 0.6, 0.08))
		overlay.draw_arc(hc, 78.0, 0, TAU, 40, Color(1, 0.95, 0.6, 0.7), 2.0)
	if beam_t > 0.0 and beam_to != Vector2.INF:
		var a: float = beam_t / 0.45
		overlay.draw_line(c, beam_to - global_position, Color(1, 0.95, 0.6, 0.8 * a), 3.0)
		overlay.draw_line(c, beam_to - global_position, Color(1, 1, 1, a), 1.0)
	if downed:
		overlay.draw_arc(c + Vector2(0, -30), 12.0, -PI * 0.5, -PI * 0.5 + TAU * revive / 1.6, 24, Color(1, 0.9, 0.5, 0.95), 3.0)
		if revive <= 0.0:
			_text(c + Vector2(-40, -50), "STAND NEAR TO RAISE", Color(1, 0.85, 0.6, 0.6 + 0.4 * sin(Time.get_ticks_msec() / 200.0)))
	if bark_t > 0.0 and bark_text != "":
		_text(c + Vector2(-110, -58), bark_text, Color(def.color.lerp(Color.WHITE, 0.6), minf(1.0, bark_t)))


func _text(pos: Vector2, text: String, color: Color) -> void:
	var font: Font = Ctx.assets.ui_font
	overlay.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 220, 8, 4, Color(0, 0, 0, color.a))
	overlay.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 220, 8, color)
