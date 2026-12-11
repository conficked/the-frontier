extends "res://runtime/live_monster.gd"

const CAMPAIGN_SCALE := 2.0
const SIGHT_MEMORY := 42
const GROUND_LOOKAHEAD := 14.0
const MAX_SAFE_DROP := 30.0
const STEP_HEIGHT := 15.0
const PATROL_SPEED := 58.0

var patrol_bounds := Vector2(0, 2200)
var ranged := false
var preferred_gap := 38.0
var patrol_direction := -1.0
var last_seen_x := 0.0
var tracking_ticks := 0
var patrolling := false
var collision_partner: CharacterBody2D
var patrol_rest := 0
var patrol_blocked := 0
var airborne_walk := 0.0
var hop_delay_ticks := 0

func _ready() -> void:
	if actor == "Armored Orc":
		chase_speed = 96.0
		preferred_gap = 47.0
		windup_ticks = 39
		attack_interval = 105
	super._ready()
	for peer in get_tree().get_nodes_in_group("ground_patrols"):
		add_collision_exception_with(peer)
		peer.add_collision_exception_with(self)
	add_to_group("ground_patrols")
	sprite.scale = Vector2.ONE * CAMPAIGN_SCALE
	var collider := get_child(0) as CollisionShape2D
	collider.shape.size = Vector2(28, 36)
	collider.position.y = -18
	floor_snap_length = STEP_HEIGHT + 2.0

func animate() -> void:
	super.animate()
	if sprite != null:
		sprite.position *= CAMPAIGN_SCALE / ActorSheets.VISUAL_SCALE

func reset_enemy() -> void:
	super.reset_enemy()
	velocity = Vector2.ZERO
	tracking_ticks = 0
	patrol_direction = -1.0
	patrol_rest = 0
	patrol_blocked = 0
	airborne_walk = 0.0
	hop_delay_ticks = 0
	telegraph = Rect2()

func live_tick() -> void:
	age += 1
	state_time += 1.0 / 60.0
	if not alive():
		return
	var target = get_tree().get_first_node_in_group("warrior")
	if target != collision_partner and target is CharacterBody2D:
		add_collision_exception_with(target)
		target.add_collision_exception_with(self)
		collision_partner = target
	attack_timer = maxi(0, attack_timer - 1)
	hit_stun = maxi(0, hit_stun - 1)
	velocity.x = 0.0
	patrolling = false
	if windup > 0:
		windup -= 1
		if windup == 0:
			release_attack()
	elif recovery > 0:
		recovery -= 1
		if recovery == 0:
			set_motion_state("idle")
	elif hit_stun == 0 and is_on_floor():
		airborne_walk = 0.0
		hop_delay_ticks = 0
		choose_action(target)
	elif hit_stun == 0:
		if hop_delay_ticks > 0:
			hop_delay_ticks -= 1
		else:
			velocity.x = airborne_walk
	velocity.y = minf(960, velocity.y + 60)
	var previous_x := position.x
	var walking := velocity.x != 0.0
	move_and_slide()
	if walking and not is_on_floor():
		airborne_walk = velocity.x
	if walking and absf(position.x - previous_x) < 0.1:
		airborne_walk = 0.0
		set_motion_state("idle")
	update_melee_sources(target)

func choose_action(target: CharacterBody2D) -> void:
	var sees_target := false
	if is_instance_valid(target) and not target.dead and not target.suspended:
		var delta := target.global_position - global_position
		var margin := attack_reach if ranged else 72.0
		sees_target = absf(delta.x) < (330.0 if ranged else 245.0) \
			and absf(delta.y) < (160.0 if ranged else 70.0) \
			and target.position.x >= patrol_bounds.x - margin \
			and target.position.x <= patrol_bounds.y + margin \
			and terrain_clear(target)
	if sees_target:
		last_seen_x = target.position.x
		tracking_ticks = SIGHT_MEMORY
		engage(target)
	elif tracking_ticks > 0:
		tracking_ticks -= 1
		var direction := signf(last_seen_x - position.x)
		walk(direction, chase_speed * 0.75)
	else:
		patrol()

func engage(target: CharacterBody2D) -> void:
	var gap := target.position - position
	var direction := signf(gap.x)
	if direction != 0.0:
		facing = direction
	var distance := absf(gap.x)
	if attack_timer == 0 and distance <= attack_reach and absf(gap.y) <= (125.0 if ranged else 44.0):
		windup = windup_ticks
		attack_timer = attack_interval
		attack_count += 1
		state = "attack"
		state_time = 0.0
		telegraph = Rect2(position + Vector2(0 if facing > 0 else -attack_reach, -46), Vector2(attack_reach, 46))
		attack_warned.emit()
	elif ranged and distance < preferred_gap - 34.0:
		walk(-direction, chase_speed * 0.75, false)
	elif distance > preferred_gap:
		walk(direction, chase_speed)
	else:
		set_motion_state("idle")

func patrol() -> void:
	patrolling = true
	if patrol_rest > 0:
		patrol_rest -= 1
		set_motion_state("idle")
		return
	var destination := patrol_bounds.x if patrol_direction < 0 else patrol_bounds.y
	if (destination - position.x) * patrol_direction < 3:
		turn_patrol()
	elif walk(patrol_direction, PATROL_SPEED):
		patrol_blocked = 0
	elif try_patrol_hop(destination):
		patrol_blocked = 0
	else:
		patrol_blocked += 1
		if patrol_blocked >= 12:
			turn_patrol()

func turn_patrol() -> void:
	patrol_blocked = 0
	patrol_rest = 32 if actor in ["Armored Orc", "Elite Orc", "Armored Skeleton"] else 17
	if patrol_direction != 0.0:
		patrol_direction *= -1.0
	facing = patrol_direction
	set_motion_state("idle")

func try_patrol_hop(destination: float) -> bool:
	var remaining := absf(destination - position.x)
	for reach in [28.0, 42.0, 58.0, 73.0, 91.0]:
		if reach > remaining + 1.0:
			break
		var future_x: float = position.x + reach * patrol_direction
		var ahead := Vector2(future_x, position.y)
		var landing := terrain_ray(ahead - Vector2(0, 38), ahead + Vector2(0, 48))
		if landing.is_empty() or landing.normal.y > -0.5:
			continue
		var duration := clampf(reach / 165.0, 0.31, 0.47)
		var motion_y: float = (landing.position.y - position.y - 5.0) / duration - 1800.0 * duration
		for launch_delay: int in [0, 4]:
			var delay := float(launch_delay + int(launch_delay > 0)) / 60.0
			var motion_x: float = reach * patrol_direction / (duration - delay)
			if not clear_hop(Vector2(motion_x, motion_y), duration, delay):
				continue
			velocity = Vector2(motion_x if launch_delay == 0 else 0.0, motion_y - 30.0)
			airborne_walk = motion_x
			hop_delay_ticks = launch_delay
			facing = patrol_direction
			set_motion_state("run")
			return true
	return false

func clear_hop(speed: Vector2, duration: float, delay: float) -> bool:
	var previous := Vector2.ZERO
	for sample in range(1, 9):
		var elapsed := duration * sample / 8.0
		var next := Vector2(speed.x * maxf(0.0, elapsed - delay), speed.y * elapsed + 1800.0 * elapsed * elapsed)
		if test_move(global_transform.translated(previous), next - previous):
			return false
		previous = next
	return true

func walk(direction: float, speed: float, turn := true) -> bool:
	var motion := Vector2(direction * speed / 60.0, 0.0)
	var next_x := position.x + motion.x
	var can_walk := direction != 0.0 and next_x >= patrol_bounds.x and next_x <= patrol_bounds.y and ground_ahead(direction)
	if can_walk and test_move(global_transform, motion):
		can_walk = step_up(motion)
	if can_walk:
		velocity.x = direction * speed
		if turn:
			facing = direction
	set_motion_state("run" if can_walk else "idle")
	return can_walk

func step_up(motion: Vector2) -> bool:
	var raised := global_transform.translated(Vector2.UP * STEP_HEIGHT)
	if test_move(global_transform, Vector2.UP * STEP_HEIGHT) or test_move(raised, motion):
		return false
	var landing := KinematicCollision2D.new()
	var ahead := raised.translated(motion)
	if not test_move(ahead, Vector2.DOWN * (STEP_HEIGHT + 2.0), landing) or landing.get_normal().y > -0.5:
		return false
	var rise := STEP_HEIGHT - landing.get_travel().y
	if rise <= 0.0:
		return false
	global_position.y -= rise + 0.08
	return true

func set_motion_state(next: String) -> void:
	if state != next:
		state = next
		state_time = 0.0

func ground_ahead(direction: float) -> bool:
	var foot := global_position + Vector2(direction * GROUND_LOOKAHEAD, 0)
	var support := terrain_ray(foot - Vector2(0, STEP_HEIGHT + 3.0), foot + Vector2(0, MAX_SAFE_DROP))
	return not support.is_empty() and support.normal.y < -0.5

func terrain_clear(target: CharacterBody2D) -> bool:
	return terrain_ray(
		global_position - Vector2(0, 21),
		target.global_position - Vector2(0, 20)
	).is_empty()

func terrain_ray(from: Vector2, to: Vector2) -> Dictionary:
	var excluded: Array[RID] = [get_rid()]
	var ray := PhysicsRayQueryParameters2D.create(from, to, 3, excluded)
	var space := get_world_2d().direct_space_state
	var contact := space.intersect_ray(ray)
	while not contact.is_empty() and contact.collider is CharacterBody2D:
		excluded.append(contact.rid)
		ray.exclude = excluded
		contact = space.intersect_ray(ray)
	return contact

func update_melee_sources(target: CharacterBody2D) -> void:
	if sources.is_empty():
		return
	for source in sources:
		source.ticks -= 1
		if is_instance_valid(target) and not source.hit and source.rect.intersects(Rect2(target.position - Vector2(12, 36), Vector2(24, 36))) and terrain_clear(target):
			target.take_damage(source.damage, facing)
			source.hit = true
	sources = sources.filter(func(source): return source.ticks > 0)
