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
var below_t := 0.0
var regroup_cd := 0.0
var settled := false
var drop_cd := 0.0
var hop_kind := ""
var hop_from := Vector2.ZERO
var failed_hops := 0
var hop_block_t := 0.0
var shun = null
var shun_t := 0.0
var reach_t := 0.0
var raising = null
var raise_t := 0.0
var skip_ally = null
var skip_ally_t := 0.0

const ENGAGE := 380.0
# A full hop peaks near 154 px; leave margin so a hop only aims at tiers it can actually land on.
const HOP_RISE := 140.0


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


# What a companion carries into the reserve, so a swap at a watch-fire never heals them or resets their cooldowns.
func snapshot() -> Dictionary:
	return {"hp": hp, "downed": downed, "revive": revive, "attack_cd": attack_cd, "skill_cd": skill_cd, "ward_cd": ward_cd}


func resume(state: Dictionary) -> void:
	if state.is_empty():
		return
	hp = clampf(float(state.get("hp", max_hp)), 0.0, max_hp)
	downed = bool(state.get("downed", false)) or hp <= 0.0
	revive = float(state.get("revive", 0.0)) if downed else 0.0
	attack_cd = float(state.get("attack_cd", attack_cd))
	skill_cd = float(state.get("skill_cd", skill_cd))
	ward_cd = float(state.get("ward_cd", ward_cd))
	if downed:
		hp = 0.0
		sprite.play("death", true)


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
	if is_queued_for_deletion() or world == null or world.mode != "field" or world.hunter == null:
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
		var lost: bool = global_position.y > world._fall_limit(global_position.x) or (world.lock_state != "" and global_position.y > world.view_rect.end.y + 48.0)
		if lost and helped_t <= 0.0 and not world.hunter.dead:
			global_position = _ground_near(world.hunter)
			velocity = Vector2.ZERO
		return
	var h = world.hunter
	if not settled:
		settled = true
		if not h.dead and not world._solid_footing(global_position):
			global_position = _ground_near(h)
			velocity = Vector2.ZERO
	if h.dead:
		velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
		move_and_slide()
		return
	_check_bullets()
	if downed:
		return
	_pick_target(delta, h)
	_track_reach(delta)
	var ally = _ally_to_raise(delta)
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
	shun_t = maxf(0.0, shun_t - delta)
	if shun_t <= 0.0 or not is_instance_valid(shun):
		shun = null
	if target != null and (not is_instance_valid(target) or not target.alive or not target.targetable or target == shun):
		target = null
	if target != null and target_t > 0.0 and target.global_position.distance_to(h.position) < ENGAGE + 80.0:
		return
	var best = null
	var best_score := INF
	for m in world.monsters:
		if not is_instance_valid(m) or not m.alive or not m.targetable or m == shun:
			continue
		var to_hunter: float = m.global_position.distance_to(h.position)
		if to_hunter > ENGAGE:
			continue
		var score: float = m.global_position.distance_to(global_position) + 0.6 * to_hunter
		if _melee():
			score += 3.0 * maxf(0.0, _tier_gap(m) - 80.0)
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


func _melee() -> bool:
	return not def.get("ranged", false) and role != "healer"


func _tier_gap(m) -> float:
	return absf(m.global_position.y + m.foot - global_position.y) if m.ground else 0.0


# A grounded foe on another tier, or behind a wall, can't be closed on: let it go for a while instead of hopping at it.
func _track_reach(delta: float) -> void:
	if target == null or not _melee() or not target.ground:
		reach_t = 0.0
		return
	if _tier_gap(target) > 80.0 or (is_on_wall() and absf(target.global_position.x - global_position.x) > 60.0):
		reach_t += delta
	else:
		reach_t = 0.0
	if reach_t > 2.5:
		shun = target
		shun_t = 4.0
		target = null
		target_t = 0.0
		reach_t = 0.0


func _ally_reachable(c) -> bool:
	var rise: float = global_position.y - c.global_position.y
	if rise > 60.0:
		return _reachable_above(c.global_position.y)
	return rise > -260.0


func _ally_to_raise(delta: float):
	skip_ally_t = maxf(0.0, skip_ally_t - delta)
	if skip_ally_t <= 0.0 or not is_instance_valid(skip_ally):
		skip_ally = null
	if not is_instance_valid(raising):
		raising = null
	var best = null
	var bd := 520.0
	for c in world.party:
		if c == self or not is_instance_valid(c) or not c.downed or c == skip_ally:
			continue
		var claimed: bool = c.raiser != null and c.raiser != self and is_instance_valid(c.raiser) and not c.raiser.downed
		if claimed or not _ally_reachable(c):
			continue
		var d: float = c.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = c
	if best != raising:
		raising = best
		raise_t = 0.0
	elif best != null:
		raise_t = 0.0 if global_position.distance_to(best.global_position) < 36.0 else raise_t + delta
		# No progress toward the body: leave it to the hunter or a mender instead of circling beneath it.
		if raise_t > 4.0:
			skip_ally = best
			skip_ally_t = 5.0
			raising = null
			raise_t = 0.0
			best = null
	# Release an ally claimed earlier but no longer chosen, so another companion can raise them.
	for c in world.party:
		if c != best and is_instance_valid(c) and c.raiser == self:
			c.raiser = null
	if best != null:
		best.raiser = self
	return best


func _move(delta: float, h, ally) -> void:
	if absf(h.position.x - travel_from) > 50.0:
		travel_dir = signf(h.position.x - travel_from)
		travel_from = h.position.x
	dodge_cd = maxf(0.0, dodge_cd - delta)
	regroup_cd = maxf(0.0, regroup_cd - delta)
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
	# Walled off from where it wants to be, away from the hunter: come back beside them.
	var stuck := false
	if stuck_t > 1.5:
		stuck_t = 0.0
		stuck = absf(h.position.x - global_position.x) > 140.0
	far_t = far_t + delta if far else 0.0
	# Stranded on a lower tier the climb hop can't reach: give natural traversal a fair window first, longer mid-fight.
	if global_position.y <= h.position.y + 70.0 or ally != null:
		below_t = 0.0
	elif h.is_on_floor():
		below_t += delta
	var window: float = 7.0 if target != null else 3.5
	if failed_hops >= 2:
		window *= 0.5
	var fell: bool = global_position.y > world._fall_limit(global_position.x)
	if fell or (regroup_cd <= 0.0 and (stuck or far_t >(0.15 if outside_lock else 1.1) or below_t > window)):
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
	return _footed_x(home, h)


# Pull a trailing spot back toward the hunter until it sits on their tier, so a narrow perch doesn't walk the band off its edge.
func _footed_x(x: float, h) -> float:
	if not h.is_on_floor():
		return x
	var dir: float = signf(h.position.x - x)
	for i in 10:
		if dir == 0.0 or signf(h.position.x - x) != dir:
			return h.position.x
		if not world._ray(Vector2(x, h.position.y - 24.0), Vector2(x, h.position.y + 24.0)).is_empty():
			return x
		x += dir * 16.0
	return h.position.x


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


func _climb(delta: float, h, dx: float) -> void:
	hop_block_t = maxf(0.0, hop_block_t - delta)
	drop_cd = maxf(0.0, drop_cd - delta)
	var hunter_above: bool = h.position.y < global_position.y - 60.0 and h.is_on_floor() and target == null
	climb_t = climb_t + delta if hunter_above else 0.0
	if not is_on_floor():
		return
	_land_hop()
	var can_hop: bool = hop_block_t <= 0.0
	if can_hop and is_on_wall() and absf(dx) > 20.0 and _headroom(60.0):
		_hop("wall")
	elif can_hop and climb_t > jump_delay and absf(h.position.x - global_position.x) < 170.0 and _reachable_above(h.position.y):
		_hop("climb")
		climb_t = 0.0
		jump_delay = randf_range(0.3, 0.8)
	elif target != null and _melee() and target.global_position.y < core_position().y - 50.0 and absf(target.global_position.x - global_position.x) < 70.0 and attack_cd < 0.2 and _headroom(110.0):
		velocity.y = JUMP * 0.85
	elif h.position.y > global_position.y + 60.0 and h.is_on_floor() and absf(h.position.x - global_position.x) < 220.0 and drop_t <= 0.0 and drop_cd <= 0.0 and _on_ledge() and _drop_lands(h.position.y):
		drop_t = 0.3
		drop_cd = 1.5
		set_collision_mask_value(2, false)
		velocity.y = 60.0


func _hop(kind: String) -> void:
	velocity.y = JUMP
	hop_kind = kind
	hop_from = global_position


# Two hops that land back where they left (a bridge deck or overhang overhead) pause hopping instead of bouncing in place.
func _land_hop() -> void:
	if hop_kind == "":
		return
	var rose: bool = hop_from.y - global_position.y > 20.0
	var passed: bool = hop_kind == "wall" and absf(global_position.x - hop_from.x) > 24.0
	hop_kind = ""
	if rose or passed:
		failed_hops = 0
		return
	failed_hops += 1
	if failed_hops >= 2:
		hop_block_t = 2.5


# Clear air above the head, ignoring one-way decks a hop passes up through.
func _headroom(rise: float) -> bool:
	var space := get_world_2d().direct_space_state
	var head := global_position + Vector2(0, -34.0)
	for dx in [-6.0, 6.0]:
		var q := PhysicsRayQueryParameters2D.create(head + Vector2(dx, 0), head + Vector2(dx, -rise), 1)
		if not space.intersect_ray(q).is_empty():
			return false
	return true


func _reachable_above(floor_y: float) -> bool:
	var rise: float = global_position.y - floor_y
	return rise < HOP_RISE and _headroom(maxf(rise, 8.0) + 4.0)


# Only drop through a deck when real ground waits between here and the hunter's tier, not a pit or a deeper level.
func _drop_lands(floor_y: float) -> bool:
	var hit: Dictionary = world._ray(global_position + Vector2(0, 10.0), Vector2(global_position.x, floor_y + 48.0))
	return not hit.is_empty() and hit.normal.y < -0.5 and hit.position.y < world._fall_limit(global_position.x) - 24.0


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
		if b.delay > 0.0:
			continue
		var rel: Vector2 = me - b.pos
		if rel.length_squared() > 8100.0:
			continue
		var spd: float = b.vel.length()
		if spd < 40.0:
			continue
		var impact: float = b.vel.dot(rel) / (spd * spd)
		if impact <= 0.0 or impact > 0.32 or (rel - b.vel * impact).length() > b.radius + 10.0:
			continue
		dodge_cd = randf_range(0.7, 1.3)
		if randf() > 0.65:
			return
		invuln = maxf(invuln, impact + 0.06)
		if absf(b.vel.y) < absf(b.vel.x) * 0.6 and randf() < 0.6 and _headroom(96.0):
			velocity.y = JUMP * 0.8
		else:
			dodge_dir = signf(rel.x - b.vel.x * impact) if absf(rel.x - b.vel.x * impact) > 2.0 else -facing
			dodge_t = 0.22
		return


func _regroup(h) -> void:
	global_position = _ground_near(h)
	velocity = Vector2.ZERO
	moving = false
	far_t = 0.0
	below_t = 0.0
	stuck_t = 0.0
	regroup_cd = 1.0
	set_collision_mask_value(2, true)
	drop_t = 0.0
	drop_cd = 0.0
	climb_t = 0.0
	hop_kind = ""
	failed_hops = 0
	hop_block_t = 0.0
	reach_t = 0.0
	raise_t = 0.0
	world.fx.burst(core_position(), def.color, 18.0)


func arrival_point(h) -> Vector2:
	var start := _ground_near(h)
	if not h.is_on_floor():
		return start
	# Use the regular follow AI for the entrance. Stop scouting at the first gap, wall or gate.
	var last: Vector2 = h.position
	for distance in range(12, 229, 12):
		var p := Vector2(h.position.x - travel_dir * distance, last.y)
		if p.x < world.region.span.x + 16.0 or p.x > world.region.span.y - 16.0:
			break
		if world.lock_state != "" and not world.lock_rect.grow(-16.0).has_point(p):
			break
		var hit: Dictionary = world._ray(p + Vector2.UP * 6, p + Vector2.DOWN * 6)
		if hit.is_empty() or hit.normal.y > -0.8:
			break
		p.y = hit.position.y
		if not world._solid_footing(p) or world._in_rock(p + Vector2.UP * 20):
			break
		last = p
		if distance > spread + 24.0:
			start = p
	return start


# Solid footing on the hunter's own tier, behind them first; a mid-air or mid-pit hunter anchors to their last safe stand.
func _ground_near(h) -> Vector2:
	var anchor: Vector2 = h.position if h.is_on_floor() and world._solid_footing(h.position) else world.safe_pos
	if world.lock_state != "" and not world.lock_rect.has_point(anchor):
		anchor = h.position
	var side: float = -travel_dir
	var near: float = 20.0 + 14.0 * float(def.slot)
	for off in [side * near, -side * near, side * (near + 50.0), -side * (near + 50.0), 0.0]:
		var x: float = anchor.x + off
		if world.lock_state != "":
			x = clampf(x, world.lock_rect.position.x + 24.0, world.lock_rect.end.x - 24.0)
		var hit: Dictionary = world._ray(Vector2(x, anchor.y - 24.0), Vector2(x, anchor.y + 48.0))
		if hit.is_empty() or hit.normal.y > -0.5:
			continue
		var p := Vector2(x, hit.position.y)
		if world._solid_footing(p) and not world._in_rock(p + Vector2(0, -20)):
			return p
	if world.lock_state != "":
		anchor.x = clampf(anchor.x, world.lock_rect.position.x + 24.0, world.lock_rect.end.x - 24.0)
	return anchor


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
		elif hp <= max_hp * 0.5:
			skill_cd = 9.0
			hp = minf(max_hp, hp + 2.0)
			_beam(core_position())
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
		for p in world.enemy_bullets.cancel_circle(core_position(), 44.0):
			world.fx.spark(p, Color(1, 0.95, 0.6), 1)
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
	hp = maxf(0.0, hp - amount)
	invuln = 0.9
	sprite.flash(1.0, Color(1, 0.3, 0.3))
	if hp <= 0.0:
		downed = true
		revive = 0.0
		target = null
		hop_kind = ""
		for c in world.party:
			if is_instance_valid(c) and c.raiser == self:
				c.raiser = null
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
