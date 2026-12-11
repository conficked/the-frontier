extends "res://campaign/runtime/campaign_player.gd"

signal dodged_strike
signal rolled
signal wounded
signal jumped
signal landed
var counter_time := 0.0
var dodge_rewarded := false
var airborne := false
var apex_y := 0.0

var finisher_lock := 0.0

func _ready() -> void:
	swing_sizes = [Vector2(44, 51), Vector2(54, 59), Vector2(76, 68)]
	contact_frames = [3, 4, 5]
	super._ready()

func attack() -> bool:
	if finisher_lock > 0 or (state == "attack" and not strike_emitted):
		return false
	if not super.attack():
		return false
	if combo_stage == 3:
		finisher_lock = ATTACK_DURATION + 0.22
	var axis := Input.get_axis("move_left", "move_right")
	if axis != 0:
		facing = signf(axis)
	return true

func roll() -> bool:
	if state == "attack" and strike_emitted and roll_cooldown <= 0 and not dead and not suspended:
		combo_buffer = false
		state = "idle"
	var old_facing := facing
	var axis := Input.get_axis("move_left", "move_right")
	if axis != 0:
		facing = signf(axis)
	if not super.roll():
		facing = old_facing
		return false
	dodge_rewarded = false
	rolled.emit()
	return true

func take_damage(amount: int, direction: float = 0.0) -> bool:
	if mobility_timer > 0 and not rushing and invulnerable > 0 and not dodge_rewarded:
		dodge_rewarded = true
		counter_time = 1.5
		dodged_strike.emit()
		return false
	var received_hit := super.take_damage(amount, direction)
	if received_hit:
		wounded.emit()
	return received_hit

func _unhandled_input(event: InputEvent) -> void:
	var prior_velocity := velocity.y
	super._unhandled_input(event)
	if event.is_action_pressed("jump") and velocity.y == JUMP_VELOCITY and prior_velocity != JUMP_VELOCITY:
		jumped.emit()

func _physics_process(delta: float) -> void:
	finisher_lock = maxf(0, finisher_lock - delta)
	counter_time = maxf(0, counter_time - delta)
	var prior_y := global_position.y
	super._physics_process(delta)
	if suspended or dead or climbing:
		airborne = false
	elif not is_on_floor():
		apex_y = minf(apex_y if airborne else prior_y, global_position.y)
		airborne = true
	else:
		if airborne and global_position.y - apex_y >= maxf(step_height + 4.0, 24.0):
			landed.emit()
		airborne = false

func retry() -> void:
	finisher_lock = 0.0
	counter_time = 0
	airborne = false
	super.retry()
