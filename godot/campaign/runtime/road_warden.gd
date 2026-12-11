extends "res://campaign/runtime/campaign_enemy.gd"

const Cinder = preload("res://campaign/runtime/relay_cinder.gd")
const BOLT_ANGLES := [0.0]
const VOLLEY_ANGLES := [-0.20, 0.0, 0.20]
const SWEEP_ANGLES := [-0.42, 0.0, 0.42]

var yielded_to_lamp := false
var last_keeper := false
var ridge_guard := false
var landing_guard := false
var guard_flash := 0.0
var promised_aim := Vector2.RIGHT
var promised_sweep := false
var promised_lunge := false
var lunge_ticks := 0
var lunge_touched := false
var strike_connected := false
var punish_claimed := false

func recognize_lamp(lit: bool) -> void:
	yielded_to_lamp = lit and actor.contains("Skeleton")
	if yielded_to_lamp:
		tracking_ticks = 0
		windup = 0
		sources.clear()
		telegraph = Rect2()
		if alive():
			set_motion_state("idle")

func choose_action(target: CharacterBody2D) -> void:
	if yielded_to_lamp:
		if is_instance_valid(target) and absf(target.position.x - position.x) < 180:
			if absf(target.position.x - position.x) > 1:
				facing = signf(target.position.x - position.x)
			set_motion_state("idle")
		else:
			patrol()
	else:
		super.choose_action(target)

func armored() -> bool:
	return ridge_guard or landing_guard or last_keeper

func punish_open() -> bool:
	return recovery > 0 and not strike_connected and not punish_claimed and windup == 0 and sources.is_empty() and lunge_ticks == 0

func take_damage(amount: int, knockback: float) -> bool:
	var attacker := get_tree().get_first_node_in_group("warrior") as Node2D
	var frontal := attacker != null and (attacker.position.x - position.x) * facing >= 0
	var exposed := punish_open()
	if alive() and not suspended and armored() and frontal and not exposed:
		yielded_to_lamp = false
		guard_flash = 0.18
		return false
	var committed := armored() and (windup > 0 or lunge_ticks > 0)
	var swing_time := state_time
	var struck := super.take_damage(amount, knockback)
	if struck:
		if armored() and exposed:
			punish_claimed = true
		if alive() and committed:
			state = "attack"
			state_time = swing_time
			hit_stun = 0
		yielded_to_lamp = false
	return struck

func _ready() -> void:
	match actor:
		"Skeleton":
			max_health = 40
			chase_speed = 145
			attack_interval = 68
		"Elite Orc":
			max_health = 170 if last_keeper else 68
			base_damage = 37 if last_keeper else 15
			windup_ticks = 40
			if last_keeper:
				attack_reach = 80
				attack_interval = 95
				chase_speed = 151
		"Armored Skeleton":
			max_health = 74
			ranged = true
			preferred_gap = 164.0
			attack_reach = 220
			windup_ticks = 48
			attack_interval = 120
		"Greatsword Skeleton":
			max_health = 110
			base_damage = 18
			ranged = true
			preferred_gap = 155.0
			attack_reach = 215
			windup_ticks = 55
			attack_interval = 135
		"Skeleton Archer":
			max_health = 44
			ranged = true
			preferred_gap = 245.0
			attack_reach = 220
			windup_ticks = 36
			attack_interval = 105
	if ridge_guard:
		max_health = 96
		base_damage = 32
		attack_reach = 66
		attack_interval = 91
	if landing_guard:
		max_health = 64
		base_damage = 24
		ranged = false
		preferred_gap = 42
		attack_reach = 60
		windup_ticks = 37
		attack_interval = 94
	super._ready()
	attack_warned.connect(lock_aim)

func lock_aim() -> void:
	strike_connected = false
	punish_claimed = false
	promised_sweep = last_keeper and health <= max_health / 2 and attack_count % 2 == 0
	promised_lunge = last_keeper and not promised_sweep and attack_count % 3 == 2
	var target = get_tree().get_first_node_in_group("warrior")
	if target != null:
		promised_aim = (position + Vector2(facing * 16,-23)).direction_to(target.position + Vector2(0,-18))
	if promised_sweep:
		windup += 14
	elif promised_lunge:
		windup += 9

func reset_enemy() -> void:
	super.reset_enemy()
	lunge_ticks = 0
	promised_lunge = false
	promised_sweep = false
	strike_connected = false
	punish_claimed = false

func live_tick() -> void:
	if not armored():
		super.live_tick()
		return
	var target := get_tree().get_first_node_in_group("warrior") as CharacterBody2D
	var before: int = target.health if is_instance_valid(target) else 0
	if alive() and lunge_ticks > 0:
		advance_lunge(target)
	super.live_tick()
	if is_instance_valid(target) and target.health < before:
		strike_connected = true

func advance_lunge(target: CharacterBody2D) -> void:
	lunge_ticks -= 1
	if not is_on_floor() or not walk(facing, 240):
		lunge_ticks = 0
	else:
		move_and_slide()
	set_motion_state("attack")
	if is_instance_valid(target) and not lunge_touched:
		var blade := Rect2(position + Vector2(-36 if facing < 0 else 0, -38), Vector2(36, 38))
		var body := Rect2(target.position - Vector2(12, 36), Vector2(24, 36))
		if blade.intersects(body) and terrain_clear(target):
			target.take_damage(base_damage, facing)
			lunge_touched = true
	if lunge_ticks == 0:
		telegraph = Rect2(position + Vector2(0 if facing > 0 else -76, -54), Vector2(76, 54))
		super.release_attack()
		recovery = 47

func stagger() -> void:
	windup = 0
	lunge_ticks = 0
	promised_lunge = false
	promised_sweep = false
	strike_connected = false
	punish_claimed = false
	recovery = 32
	telegraph = Rect2()
	sources.clear()

func release_attack() -> void:
	if promised_lunge:
		promised_lunge = false
		lunge_ticks = 15
		lunge_touched = false
		recovery = 60
		telegraph = Rect2()
		return
	var sweep := promised_sweep
	promised_sweep = false
	if not sweep and not ranged:
		super.release_attack()
		if armored():
			recovery = 45
		return
	var target = get_tree().get_first_node_in_group("warrior")
	if target == null:
		return
	var origin := position + Vector2(facing * 16, -23)
	for direction in shot_directions(sweep):
		var bolt: Node2D = Cinder.new()
		bolt.position = origin
		bolt.motion = direction * (165 if sweep else 205)
		bolt.shooter = self
		bolt.target = target
		bolt.arrow = actor == "Skeleton Archer"
		get_parent().add_child(bolt)
	recovery = 50 if sweep else 35
	telegraph = Rect2()

func shot_directions(sweep: bool) -> Array[Vector2]:
	var aim := Vector2(facing, 0) if sweep else promised_aim
	var angles := SWEEP_ANGLES if sweep else (VOLLEY_ANGLES if actor == "Greatsword Skeleton" else BOLT_ANGLES)
	var directions: Array[Vector2] = []
	for angle: float in angles:
		directions.append(aim.rotated(angle))
	return directions

func _draw() -> void:
	super._draw()
	if windup > 0 and (ranged or promised_sweep):
		var hand := Vector2(facing * 16, -23)
		for direction in shot_directions(promised_sweep):
			draw_line(hand, hand + direction * 28, Color("#ffc680"), 2)
	if windup > 0 and promised_lunge:
		var left: float = clampf(position.x + facing * 136, patrol_bounds.x - 76, patrol_bounds.y + 76) - position.x
		draw_dashed_line(Vector2(facing * 12, -8), Vector2(left, -8), Color("#f1ab70"), 2, 7)
	if alive() and armored() and punish_open():
		draw_line(Vector2(-10, -42), Vector2(10, -42), Color("#baf1e9"), 2)
	if alive() and health < max_health:
		draw_rect(Rect2(-15, -48, 30, 3), Color("#301b27"))
		draw_rect(Rect2(-15, -48, 30.0 * health / max_health, 2), Color("#efba82"))
	if guard_flash > 0 and alive():
		var shield := Vector2(facing * 19, -26)
		draw_line(shield - Vector2(0, 7), shield + Vector2(0, 7), Color("#ffe8b1"), 2)

func _physics_process(delta: float) -> void:
	guard_flash = maxf(0, guard_flash - delta)
	super._physics_process(delta)
