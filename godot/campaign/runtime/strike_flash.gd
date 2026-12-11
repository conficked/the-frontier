extends Node2D

var remaining := 0.15
var direction := 1.0
var counter := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 12

func _process(delta: float) -> void:
	remaining -= delta
	if remaining <= 0:
		queue_free()
	else:
		queue_redraw()

func _draw() -> void:
	var progress := 1.0 - remaining / 0.15
	var tint := Color("#b4f5ed") if counter else Color("#ffd18d")
	tint.a = 1.0 - progress
	for ray in [Vector2(0.85,-0.52),Vector2(1,0.1),Vector2(0.35,-0.94),Vector2(-0.5,0.86)]:
		var aim: Vector2 = ray * Vector2(direction,1)
		draw_line((aim * (2 + 12 * progress)).round(), (aim * (11 + 13 * progress)).round(), tint, 2.0)
