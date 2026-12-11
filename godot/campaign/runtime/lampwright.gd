extends Node2D

const IDLE = preload("res://assets/vendor-runtime/zerie/Wizard/Wizard_Idle.png")
const WALK = preload("res://assets/vendor-runtime/zerie/Wizard/Wizard_Walk.png")
var world: Node2D
var figure := Sprite2D.new()
var hand_lamp := Sprite2D.new()
var trail := PackedVector2Array()
var age := 0.0
var feet_offset: Vector2

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var bounds := Rect2i()
	var sheet := IDLE.get_image()
	for x in range(0, sheet.get_width(), 100):
		var cell := sheet.get_region(Rect2i(x,0,100,100)).get_used_rect()
		bounds = cell if bounds.size == Vector2i.ZERO else bounds.merge(cell)
	feet_offset = Vector2(50 - bounds.get_center().x, 50 - bounds.end.y) * 2
	figure.scale = Vector2.ONE * 2
	add_child(figure)
	hand_lamp.texture = preload("res://assets/vendor-runtime/frontier-bundle/SSW_VP1_v1.0/_PNG/Anim/Light1.png")
	hand_lamp.hframes = 4
	hand_lamp.vframes = 2
	hand_lamp.scale = Vector2.ONE * 0.75
	add_child(hand_lamp)
	animate(0, false)
	regroup()

func regroup() -> void:
	trail.clear()
	visible = world.in_camp if world.camp != null and world.camp.reported_signal else world.lantern.lit or not world.in_camp
	if world.in_camp and world.camp != null and world.camp.reported_signal:
		position = Vector2(1470, 480)
	elif world.lantern.lit:
		position = world.player.position
	else:
		position = world.extension.final_site
	figure.flip_h = true
	animate(0, false)

func _physics_process(delta: float) -> void:
	visible = world.in_camp if world.camp != null and world.camp.reported_signal else world.lantern.lit or not world.in_camp
	if not visible:
		return
	var before := position
	if world.in_camp and world.camp.reported_signal:
		position = position.move_toward(Vector2(1470, 480), delta * 67)
	elif world.lantern.lit and not world.player.dead:
		var feet: Vector2 = world.player.position
		if trail.is_empty() or trail[-1].distance_to(feet) >= 4:
			trail.append(feet)
		if trail.size() > 9:
			position = trail[0]
			trail.remove_at(0)
	if absf(position.x - before.x) > 0.1:
		figure.flip_h = position.x < before.x
	animate(delta, before.distance_to(position) > 0.1)

func animate(delta: float, walking: bool) -> void:
	var sheet: Texture2D = WALK if walking else IDLE
	if figure.texture != sheet:
		figure.frame = 0
		figure.texture = sheet
		figure.hframes = sheet.get_width() / 100
		age = 0
	age += delta
	figure.frame = int(age * (10 if walking else 5)) % figure.hframes
	figure.position = Vector2(-feet_offset.x if figure.flip_h else feet_offset.x, feet_offset.y)
	hand_lamp.visible = world.lantern.lit and not (world.camp != null and world.camp.reported_signal)
	hand_lamp.frame = int(age * 8) % 4
	hand_lamp.position = Vector2(-13 if figure.flip_h else 13, -16 + (figure.frame % 2 if walking else 0))
	queue_redraw()

func _draw() -> void:
	if hand_lamp.visible:
		var wick := hand_lamp.position + Vector2.UP * 7
		draw_circle(wick, 14, Color("#ffb95813"))
		draw_circle(wick, 8, Color("#ffd67a1e"))
