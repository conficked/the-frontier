extends CharacterBody2D
const ActorSheets = preload("res://runtime/actor_sheets.gd")
# Live browser warrior: zerie_runtime.PLAYER_ACTORS['warrior'] == Knight.
const ACTOR := "Knight"
const ACTIONS := {"idle": "Idle", "run": "Walk", "jump": "Walk", "fall": "Walk", "attack": "Attack01", "attack2": "Attack02", "attack3": "Attack03", "hurt": "Hurt", "death": "Death", "roll": "Walk", "block": "Block", "block_idle": "Block", "wall_slide": "Walk", "ledge_grab": "Idle"}
const COUNTS := {"idle": 8, "run": 10, "jump": 3, "fall": 4, "attack": 6, "attack2": 6, "attack3": 8, "hurt": 3, "death": 10, "roll": 9, "block": 5, "block_idle": 8, "wall_slide": 5, "ledge_grab": 5}
signal strike_opened(area: Rect2, damage: int, knockback: float)
signal died

const MOVE_SPEED := 240.0
const GRAVITY := 3600.0
const JUMP_VELOCITY := -900.0
const MAX_HEALTH := 150
const ATTACK_WINDOW_START := 9.0 / 60
const ATTACK_WINDOW_END := 17.0 / 60
const ATTACK_DURATION := 17.0 / 60
const INVULNERABILITY := 48.0 / 60
const COYOTE_TIME := 0.1
const JUMP_BUFFER := 0.13
const JUMP_CUT := 0.45
const HURT_FRICTION := 900.0
const HURT_ROLL_CANCEL := 0.08

var swing_sizes := [Vector2(82, 76), Vector2(82, 76), Vector2(82, 76)]
var contact_frames := [2, 1, 3]
var combo_stage := 0
var combo_timer := 0.0
var combo_buffer := false
var secondary_cooldown := 0.0
var roll_cooldown := 0.0
var mobility_timer := 0.0
var rushing := false
var attack_serial := 0
var movement_factor := 1.0
var mobile_attacks := false
# Opt-in platforming feel: coyote, buffered/variable jumps, knockback that survives hurt.
var responsive := false
var hurt_time := 0.27
var coyote_t := 0.0
var jump_buffer_t := 0.0
var jump_rising := false
var climbing := false
var drop_timer := 0.0
var facing := 1.0
var suspended := false
var health := MAX_HEALTH
var state := "idle"
var state_time := 0.0
var attack_time := 0.0
var invulnerable := 0.0
var dead := false
var strike_emitted := false
var frames := {}
var sprite: Sprite2D

func _ready() -> void:
	set_collision_mask_value(2,true)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(32, 64)
	var collider := CollisionShape2D.new()
	collider.shape = shape
	collider.position.y = -32
	add_child(collider)
	sprite = Sprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(2.5, 2.5)
	add_child(sprite)
	load_frames()
	set_animation("idle", true)

func load_frames() -> void:
	frames = ActorSheets.sequences(ACTOR, ACTIONS, COUNTS)
	animate(0.0)

func _unhandled_input(event: InputEvent) -> void:
	if suspended: return
	if responsive:
		if event.is_action_pressed("jump"):
			jump_buffer_t = JUMP_BUFFER
			try_jump()
		elif event.is_action_released("jump") and jump_rising and velocity.y < 0.0:
			velocity.y *= JUMP_CUT
			jump_rising = false
	elif event.is_action_pressed("jump") and is_on_floor() and not dead and (state != "attack" or mobile_attacks):
		velocity.y = JUMP_VELOCITY
	if event.is_action_pressed("roll"): roll()
	if event.is_action_pressed("attack"):
		attack()

func try_jump() -> bool:
	if dead or climbing or (state == "attack" and not mobile_attacks) or not (is_on_floor() or coyote_t > 0.0):
		return false
	velocity.y = JUMP_VELOCITY
	coyote_t = 0.0
	jump_buffer_t = 0.0
	jump_rising = true
	return true

func try_drop(event: InputEvent) -> bool:
	# Shared input must not call this. Expedition still jumps at y >= 560.
	if suspended or not event.is_action_pressed("jump") or not Input.is_action_pressed("drop_through"):
		return false
	drop_timer = 18.0/60
	set_collision_mask_value(2,false)
	velocity.y = 90
	return true

func attack() -> bool:
	if state == "attack":
		combo_buffer = true
		return false
	if suspended or dead or state == "hurt" or mobility_timer > 0:
		return false
	combo_stage = combo_stage % 3 + 1 if combo_timer > 0 else 1
	attack_serial += 1
	state = "attack"
	attack_time = 0.0
	state_time = 0.0
	strike_emitted = false
	return true

func take_damage(amount: int, direction: float = 0.0) -> bool:
	if suspended or dead or invulnerable > 0.0:
		return false
	health = maxi(0, health - amount)
	invulnerable = INVULNERABILITY
	combo_buffer = false
	mobility_timer = 0
	rushing = false
	velocity.x = direction * 210.0
	state_time = 0.0
	if health == 0:
		dead = true
		state = "death"
		died.emit()
	else:
		state = "hurt"
	return true

func retry() -> void:
	health = MAX_HEALTH
	dead = false
	invulnerable = 0.0
	velocity = Vector2.ZERO
	coyote_t = 0.0
	jump_buffer_t = 0.0
	jump_rising = false
	combo_buffer = false
	combo_timer = 0
	mobility_timer = 0
	rushing = false
	climbing = false
	secondary_cooldown = 0
	roll_cooldown = 0
	set_animation("idle", true)

func set_animation(next: String, restart: bool = false) -> void:
	if state != next or restart:
		state = next
		state_time = 0.0

func movement_locked() -> bool:
	return state == "hurt" or (state == "attack" and not mobile_attacks)

func _physics_process(delta: float) -> void:
	if suspended: return
	var previous_state := state
	combo_timer = maxf(0,combo_timer-delta)
	secondary_cooldown = maxf(0,secondary_cooldown-delta)
	roll_cooldown = maxf(0,roll_cooldown-delta)
	drop_timer = maxf(0,drop_timer-delta)
	set_collision_mask_value(2,drop_timer == 0)
	if invulnerable > 0.0:
		invulnerable = maxf(0.0, invulnerable - delta)
	if dead:
		velocity.x = move_toward(velocity.x, 0.0, MOVE_SPEED * delta)
		velocity.y = minf(960,velocity.y + GRAVITY * delta)
		move_and_slide()
		state_time += delta
		animate(delta)
		return
	var axis := Input.get_axis("move_left", "move_right")
	if mobility_timer > 0:
		mobility_timer = maxf(0,mobility_timer-delta)
		if mobility_timer < 0.000001: mobility_timer = 0
		velocity.x = facing*720
		if rushing:
			strike_opened.emit(Rect2(-48,-70,96,76),35,0)
		if mobility_timer == 0: rushing = false
	elif responsive and state == "hurt":
		velocity.x = move_toward(velocity.x, 0.0, HURT_FRICTION * delta)
	elif movement_locked():
		velocity.x = 0
	else:
		velocity.x = axis * MOVE_SPEED * movement_factor
		if axis != 0:
			facing = axis
	if climbing:
		velocity.y = 0
	else:
		if responsive:
			if is_on_floor() and velocity.y >= 0.0:
				coyote_t = COYOTE_TIME
				jump_rising = false
			else:
				coyote_t = maxf(0.0, coyote_t - delta)
			jump_buffer_t = maxf(0.0, jump_buffer_t - delta)
			if jump_buffer_t > 0.0 and try_jump() and has_signal("jumped"):
				emit_signal("jumped")
			if velocity.y >= 0.0:
				jump_rising = false
		velocity.y = minf(960,velocity.y + GRAVITY * delta)
	move_and_slide()
	if state == "attack":
		attack_time += delta
		if not strike_emitted and attack_time >= ATTACK_WINDOW_START:
			strike_emitted = true
			var size: Vector2 = swing_sizes[combo_stage - 1]
			var area := Rect2(Vector2(0 if facing > 0 else -size.x, 6 - size.y), size)
			strike_opened.emit(area, [22,30,42][combo_stage-1], 0)
		if attack_time >= ATTACK_DURATION:
			state = "idle"
			combo_timer = 28.0/60
			if combo_buffer:
				combo_buffer = false
				attack()
	elif mobility_timer > 0:
		state = "block" if rushing else "roll"
	elif state == "hurt" and state_time >= hurt_time:
		state = "idle"
	elif state != "hurt":
		if not is_on_floor():
			state = "jump" if velocity.y < 0.0 else "fall"
		else:
			state = "run" if absf(velocity.x) > 10.0 else "idle"
	if state != previous_state: state_time = 0
	state_time += delta
	animate(delta)

func animate(_delta: float) -> void:
	var sequence: Array[Texture2D] = frames.get("attack%d" % combo_stage if state == "attack" and combo_stage > 1 else state, frames["idle"])
	var duration := ATTACK_DURATION if state == "attack" else sequence.size() * 0.09
	var index := mini(sequence.size() - 1, int(state_time / duration * sequence.size()))
	if state == "attack":
		var elapsed := int(round(attack_time*60))
		var strike: int = contact_frames[combo_stage-1]
		index = mini(sequence.size()-1,elapsed*strike/9 if elapsed <= 9 else strike+(elapsed-9)*(sequence.size()-1-strike)/8)
	if state in ["idle", "run", "jump", "fall"]:
		index = int(state_time / 0.09) % sequence.size()
	if state == "death":
		index = mini(sequence.size() - 1, int(state_time / 0.08))
	sprite.texture = sequence[index]
	sprite.flip_h = facing < 0.0
	sprite.position = ActorSheets.sprite_offset(ACTOR, sprite.flip_h)
	sprite.modulate = Color(1.0, 1.0, 1.0, 0.48) if invulnerable > 0.0 and int(Time.get_ticks_msec() / 70) % 2 == 0 else Color.WHITE

func secondary() -> bool:
	if suspended or dead or state in ["attack","hurt"] or mobility_timer > 0 or secondary_cooldown > 0: return false
	secondary_cooldown = 180.0/60
	mobility_timer = 24.0/60
	invulnerable = 30.0/60
	rushing = true
	attack_serial += 1
	set_animation("block",true)
	return true

func roll() -> bool:
	var hurt_locked := state == "hurt" and not (responsive and state_time >= HURT_ROLL_CANCEL)
	if suspended or dead or state == "attack" or hurt_locked or mobility_timer > 0 or roll_cooldown > 0: return false
	roll_cooldown = 90.0/60
	mobility_timer = 14.0/60
	invulnerable = maxf(invulnerable,18.0/60)
	rushing = false
	set_animation("roll",true)
	return true
