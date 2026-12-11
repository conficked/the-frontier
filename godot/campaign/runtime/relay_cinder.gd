extends Node2D

var motion: Vector2
var shooter: CharacterBody2D
var target: CharacterBody2D
var lifetime := 2.2
var arrow := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("relay_cinders")
	add_to_group("expedition_projectiles")
	z_index = 8
	rotation = motion.angle()

func _physics_process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0 or not is_instance_valid(target) or target.dead or not is_instance_valid(shooter) or not shooter.is_inside_tree():
		queue_free()
		return
	var next := position + motion * delta
	var ray := PhysicsRayQueryParameters2D.create(global_position, global_position + motion * delta, 3, [shooter.get_rid(), target.get_rid()])
	if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
		queue_free()
		return
	position = next
	if Rect2(target.position - Vector2(12, 36), Vector2(24, 36)).grow(3).has_point(position):
		target.take_damage(12, signf(motion.x))
		queue_free()

func _draw() -> void:
	if arrow:
		draw_line(Vector2(-10, 0), Vector2(7, 0), Color("#d5b583"), 2)
		draw_colored_polygon(PackedVector2Array([Vector2(3, -3), Vector2(8, 0), Vector2(3, 3)]), Color("#deebea"))
		return
	draw_colored_polygon(PackedVector2Array([Vector2(-11,0),Vector2(0,-4),Vector2(5,0),Vector2(0,4)]), Color("#b84c58"))
	draw_line(Vector2(-5,0), Vector2(3,0), Color("#fff1aa"), 3)
