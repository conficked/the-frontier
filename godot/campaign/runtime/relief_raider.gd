extends "res://campaign/runtime/road_warden.gd"

const APPROACH := Vector2(1638, 254)
const BOUNDS := Vector2(1306, 1656)
const BEAT := Vector2(1348, 1640)
const TROT_SPEED := 82.0
const HOOF := preload("res://assets/ported/audio/dirt_step_2.ogg")

signal attack_released(hit: Rect2)

var courier: Node2D
var camp_suspended := false
var alerted := false
var charge_windup := 0
var beat_direction := -1.0
var charge_end := 0.0
var charging := false
var charge_hit := false
var cargo_hit := false
var hoof := AudioStreamPlayer2D.new()

func _ready() -> void:
	name = "CausewayMountedScout"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	actor = "Orc rider"
	position = APPROACH
	facing = 1
	patrol_bounds = BOUNDS
	max_health = 52
	chase_speed = 168
	base_damage = 14
	windup_ticks = 34
	hoof.stream = HOOF
	hoof.volume_db = -7
	hoof.pitch_scale = 0.69
	hoof.max_distance = 410
	visible = not camp_suspended
	collision_layer = 0 if camp_suspended else 1
	super._ready()
	add_child(hoof)

func choose_action(target: CharacterBody2D) -> void:
	if charging:
		ride_through(target)
		return
	var sees_knight: bool = is_instance_valid(target) and target.position.x >= BOUNDS.x - 32 and target.position.x <= BOUNDS.y + 58 and not target.dead and not target.suspended and absf(target.position.y - position.y) < 36 and absf(target.position.x - position.x) < (205.0 if alerted else 148.0) and terrain_clear(target)
	var quarry: Node2D = target if sees_knight else courier
	if not is_instance_valid(quarry) or absf(quarry.position.x - position.x) > 148 and not sees_knight:
		alerted = false
		charge_windup = 0
		if position.x <= BEAT.x + 2:
			beat_direction = 1
		elif position.x >= BEAT.y - 2:
			beat_direction = -1
		walk(beat_direction, TROT_SPEED)
		return
	var gap := quarry.position.x - position.x
	if not alerted:
		alerted = true
		charge_windup = 32
		facing = signf(gap) if absf(gap) > 1 else facing
		charge_end = clampf(quarry.position.x + facing * 72, BOUNDS.x + 3, BOUNDS.y - 3)
		hoof.play()
	if charge_windup > 0:
		charge_windup -= 1
		if charge_windup == 0:
			charging = true
			charge_hit = false
			cargo_hit = false
		if charge_windup == 18:
			hoof.play()
		set_motion_state("idle")
		return
	if quarry == target:
		engage(target)
	elif attack_timer == 0 and absf(gap) <= attack_reach:
		facing = signf(gap) if absf(gap) > 1 else facing
		windup = windup_ticks
		attack_timer = attack_interval
		attack_count += 1
		set_motion_state("attack")
		telegraph = Rect2(position + Vector2(0 if facing > 0 else -attack_reach, -46), Vector2(attack_reach, 46))
		attack_warned.emit()
	elif absf(gap) > preferred_gap:
		walk(signf(gap), chase_speed)
	else:
		set_motion_state("idle")

func ride_through(target: CharacterBody2D) -> void:
	if (charge_end - position.x) * facing <= 2 or not walk(facing, 290):
		charging = false
		recovery = 32
		set_motion_state("idle")
		return
	var contact := Rect2(position + Vector2(-30 if facing < 0 else 0, -29), Vector2(30, 29))
	if not charge_hit and is_instance_valid(target) and not target.dead and contact.intersects(Rect2(target.position - Vector2(12, 36), Vector2(24, 36))) and terrain_clear(target):
		charge_hit = true
		target.take_damage(23, facing)
	if not cargo_hit and is_instance_valid(courier) and contact.intersects(Rect2(courier.position - Vector2(12, 32), Vector2(24, 32))):
		cargo_hit = true
		attack_released.emit(contact)

func release_attack() -> void:
	attack_released.emit(telegraph)
	super.release_attack()

func suspend_at_camp(at_camp: bool) -> void:
	if at_camp == camp_suspended:
		return
	camp_suspended = at_camp
	suspended = at_camp
	visible = not at_camp and alive()
	collision_layer = 1 if not at_camp and alive() else 0
	if at_camp:
		hoof.stop()

func restore_scout(x: float, defeated: bool, direction := -1) -> void:
	reset_enemy()
	position = Vector2(x, APPROACH.y)
	alerted = false
	beat_direction = direction
	facing = beat_direction
	charge_windup = 0
	charging = false
	courier = null
	if defeated:
		health = 0
		state = "death"
		state_time = 1.0
	visible = alive() and not camp_suspended
	collision_layer = 1 if visible else 0
