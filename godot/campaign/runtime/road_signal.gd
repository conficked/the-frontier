extends Node2D

const SHEET = preload("res://assets/vendor-runtime/frontier-bundle/SSW_VP1_v1.0/_PNG/Anim/Light1.png")
var lit := false
var answering := false
var lamp := Sprite2D.new()
var elapsed := 0.0

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	z_index = 5
	lamp.texture = SHEET
	lamp.hframes = 4
	lamp.vframes = 2
	lamp.position.y = -16
	add_child(lamp)
	lamp.modulate = Color("#837a88")

func _process(delta: float) -> void:
	if lit or answering:
		elapsed += delta
		lamp.frame = int(elapsed * 8) % 4
		var phase := fmod(elapsed, 2.4)
		lamp.modulate = Color.WHITE if lit or phase < 0.25 or (phase > 0.5 and phase < 0.75) else Color("#837a88")
		queue_redraw()

func reset() -> void:
	lit = false
	answering = false
	elapsed = 0
	lamp.frame = 0
	lamp.modulate = Color("#837a88")
	queue_redraw()

func kindle() -> void:
	lit = true
	lamp.modulate = Color.WHITE
	queue_redraw()

func _draw() -> void:
	if lit or (answering and lamp.modulate == Color.WHITE):
		var flame := Vector2(0,-24)
		for ring in range(4,0,-1):
			draw_circle(flame, ring * 6 + sin(elapsed * 5), Color(1,0.71,0.25,0.055))
