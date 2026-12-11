extends Node2D

var world: Node2D
var direction: float
var distance := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("expedition_projectiles")
	z_index = 7

func _physics_process(delta: float) -> void:
	if world.in_camp or world.player.dead or distance >= 330:
		queue_free()
		return
	var travel := Vector2(direction * 380 * delta, 0)
	var bodies: Array[RID] = [world.player.get_rid()]
	for enemy in world.combat_targets():
		bodies.append(enemy.get_rid())
	var ray := PhysicsRayQueryParameters2D.create(position, position + travel, 3, bodies)
	var contact := get_world_2d().direct_space_state.intersect_ray(ray)
	var end: Vector2 = position + travel if contact.is_empty() else contact.position
	var impact: Node2D
	var nearest := INF
	for enemy in world.combat_targets():
		if not enemy.alive():
			continue
		var bounds := Rect2(enemy.position - Vector2(14,36),Vector2(28,36)).grow(2)
		var gap := impact_distance(bounds, end)
		if gap < nearest:
			impact = enemy
			nearest = gap
	if impact_distance(world.hunt.vulnerable_rect(), end) < nearest:
		if world.hunt.damage(18):
			world.sound.cue("bolt_impact")
			queue_free()
			return
	if impact != null:
		impact.take_damage(18,0)
		world.sound.cue("bolt_impact")
		queue_free()
		return
	position = end
	distance += travel.length()
	if not contact.is_empty():
		world.sound.cue("bolt_impact")
		queue_free()

func impact_distance(bounds: Rect2, end: Vector2) -> float:
	if not bounds.has_area() or position.y < bounds.position.y or position.y > bounds.end.y:
		return INF
	var entry := bounds.position.x if direction > 0 else bounds.end.x
	var exit_x := bounds.end.x if direction > 0 else bounds.position.x
	if (exit_x - position.x) * direction < 0 or (entry - end.x) * direction > 0:
		return INF
	return maxf(0, (entry - position.x) * direction)

func _draw() -> void:
	draw_line(Vector2(-direction*16,0), Vector2.ZERO, Color("#cb6942"),4)
	draw_line(Vector2(-direction*8,0), Vector2(direction*2,0), Color("#fff2bb"),2)
