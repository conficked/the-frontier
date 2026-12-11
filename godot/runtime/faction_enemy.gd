extends CharacterBody2D
const ActorSheets = preload("res://runtime/actor_sheets.gd")
const ACTIONS := {"idle": "Idle", "run": "Walk", "walk": "Walk", "attack": "Attack01", "hurt": "Hurt", "death": "Death"}
const COUNTS := {"idle": 4, "run": 8, "walk": 8, "attack": 8, "hurt": 4, "death": 4}
var actor := "Orc"
signal died(enemy)

const GRAVITY := 1100.0
const MAX_HEALTH := 60
const RESPAWN_TIME := 5.0
var suspended := false
var health := MAX_HEALTH
var home := Vector2.ZERO
var state := "idle"
var state_time := 0.0
var attack_cooldown := 0.0
var dead_time := 0.0
var facing := -1.0
var frames := {}
var sprite: Sprite2D

func _ready() -> void:
	home = global_position
	var shape := RectangleShape2D.new()
	shape.size = Vector2(34, 42)
	var collider := CollisionShape2D.new()
	collider.shape = shape
	collider.position.y = -21
	add_child(collider)
	sprite = Sprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(2.5, 2.5)
	add_child(sprite)
	frames = ActorSheets.sequences(actor, ACTIONS, COUNTS)
	animate()

func alive() -> bool:
	return health > 0

func take_damage(amount: int, knockback: float) -> bool:
	if suspended or not alive():
		return false
	health = maxi(0, health - amount)
	velocity.x = knockback
	state_time = 0.0
	if health == 0:
		state = "death"
		dead_time = 0.0
		died.emit(self)
	else:
		state = "hurt"
	return true

func reset_enemy() -> void:
	health = MAX_HEALTH
	global_position = home
	velocity = Vector2.ZERO
	state = "idle"
	state_time = 0.0
	attack_cooldown = 0.0
	dead_time = 0.0
	animate()

func _physics_process(delta: float) -> void:
	if suspended: return
	state_time += delta
	if not alive():
		dead_time += delta
		if dead_time >= RESPAWN_TIME:
			reset_enemy()
		animate()
		return
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	var target := get_tree().get_first_node_in_group("warrior")
	if target != null and not target.dead:
		var dx: float = target.global_position.x - global_position.x
		facing = signf(dx) if dx != 0.0 else facing
		var distance := absf(dx)
		if state != "attack" and state != "hurt":
			if distance < 270.0 and distance > 52.0:
				state = "run"
				velocity.x = move_toward(velocity.x, facing * 72.0, 700.0 * delta)
			elif distance <= 52.0 and attack_cooldown <= 0.0:
				state = "attack"
				state_time = 0.0
				attack_cooldown = 1.25
			else:
				if distance >= 270.0:
					state = "run"
					if absf(global_position.x - home.x) > 65.0:
						facing = signf(home.x - global_position.x)
					velocity.x = facing * 28.0
				else:
					state = "idle"
					velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
		if state == "attack" and state_time > 0.34:
			if distance < 66.0:
				target.take_damage(12, facing)
			state = "idle"
			state_time = 0.0
	if not is_on_floor():
		velocity.y += GRAVITY * delta
	else:
		velocity.y = maxf(velocity.y, 0.0)
	move_and_slide()
	if state == "hurt" and state_time > 0.28:
		state = "idle"
		state_time = 0.0
	animate()

func animate() -> void:
	var sequence: Array = frames.get(state, [])
	if sequence.is_empty():
		return
	var index := mini(sequence.size() - 1, int(state_time / (0.55 if state != "death" else 0.75) * sequence.size()))
	if state in ["idle", "run", "walk"]:
		index = int(Time.get_ticks_msec() / (90 if state != "idle" else 150)) % sequence.size()
	sprite.texture = sequence[index]
	sprite.flip_h = facing < 0.0
	sprite.position = ActorSheets.sprite_offset(actor, sprite.flip_h)
