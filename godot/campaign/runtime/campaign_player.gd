extends "res://runtime/player.gd"
const CAMPAIGN_SCALE := 2.0
var step_height := 0.0
const CLIMB_SPEED := 120.0
func _ready() -> void:
	super._ready()
	add_to_group("warrior")
	sprite.scale = Vector2.ONE * CAMPAIGN_SCALE
	var collider := get_child(0) as CollisionShape2D
	collider.shape.size = Vector2(24,36)
	collider.position.y = -18
	if step_height > 0:
		floor_snap_length = step_height + 2

func _physics_process(delta: float) -> void:
	if move_on_ladder(delta):
		return
	climbing = false
	if step_height > 0 and is_on_floor() and not suspended and not dead and not movement_locked():
		var axis := facing if mobility_timer > 0 else Input.get_axis("move_left", "move_right")
		var motion := Vector2(axis * (720 if mobility_timer > 0 else MOVE_SPEED) * delta, 0)
		if axis != 0 and velocity.y >= 0 and drop_timer == 0:
			var ahead := global_position + Vector2(motion.x + axis * 12, 0)
			var query := PhysicsRayQueryParameters2D.create(ahead + Vector2.UP * step_height, ahead + Vector2.DOWN * 2, 2, [get_rid()])
			var contact := get_world_2d().direct_space_state.intersect_ray(query)
			if not contact.is_empty() and contact.normal.y < -0.5:
				var rise: float = global_position.y - contact.position.y
				if rise > 0.5 and rise <= step_height:
					var raised := global_transform
					raised.origin.y -= rise + 0.08
					if not test_move(global_transform, Vector2.UP * (rise + 0.08)) and not test_move(raised, motion):
						global_position.y -= rise + 0.08
		if axis != 0 and velocity.y >= 0 and drop_timer == 0 and test_move(global_transform, motion) and not test_move(global_transform, Vector2.UP * step_height):
			var raised := global_transform
			raised.origin.y -= step_height
			if not test_move(raised, motion):
				var ahead := raised
				ahead.origin += motion
				var landing := KinematicCollision2D.new()
				if test_move(ahead, Vector2.DOWN * (step_height + floor_snap_length), landing) and landing.get_normal().y < -0.5:
					var rise := step_height - landing.get_travel().y
					if rise > 0 and rise <= step_height:
						position.y -= rise + 0.08
						velocity.y = 0
	super._physics_process(delta)

func ladder_direction() -> int:
	return int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))


func move_on_ladder(delta: float) -> bool:
	if suspended or dead or state in ["attack", "hurt"] or mobility_timer > 0 or Input.get_axis("move_left", "move_right") != 0:
		return false
	var direction := ladder_direction()
	if direction == 0 and not climbing:
		return false
	for ladder in get_tree().get_nodes_in_group("campaign_ladders"):
		var top: Vector2 = ladder.global_position
		var bottom: float = top.y + ladder.get_meta("length")
		if absf(global_position.x - top.x) > 13 or global_position.y < top.y - 6 or global_position.y > bottom + 6:
			continue
		if direction > 0 and global_position.y >= bottom - 0.1:
			return false
		if direction < 0 and global_position.y <= top.y - 0.1:
			return false
		climbing = true
		combo_timer = maxf(0, combo_timer - delta)
		secondary_cooldown = maxf(0, secondary_cooldown - delta)
		roll_cooldown = maxf(0, roll_cooldown - delta)
		invulnerable = maxf(0, invulnerable - delta)
		velocity = Vector2.ZERO
		var feet := clampf(global_position.y + direction * CLIMB_SPEED * delta, top.y - 0.2, bottom)
		global_position = Vector2(top.x, feet)
		set_animation("run" if direction != 0 else "idle")
		state_time += delta
		animate(delta)
		return true
	return false

func animate(delta: float) -> void:
	super.animate(delta)
	if sprite != null:
		sprite.position *= CAMPAIGN_SCALE / ActorSheets.VISUAL_SCALE
func _unhandled_input(event: InputEvent) -> void:
	if climbing and event.is_action_pressed("jump"):
		climbing = false
		velocity.y = JUMP_VELOCITY
		return
	if try_drop(event):
		if step_height > 0:
			drop_timer = 0.1
		return
	super._unhandled_input(event)
