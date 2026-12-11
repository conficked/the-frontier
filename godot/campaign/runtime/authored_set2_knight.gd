extends "res://runtime/player.gd"

func _ready() -> void:
	super._ready()
	z_index = 80
	sprite.scale = Vector2.ONE
	var collider := get_child(0) as CollisionShape2D
	collider.shape.size = Vector2(12,24)
	collider.position.y = -12
	animate(0)

func animate(delta: float) -> void:
	super.animate(delta)
	if sprite != null:
		sprite.position /= ActorSheets.VISUAL_SCALE
