extends Node2D

const Sheets = preload("res://runtime/actor_sheets.gd")
const ATLAS = preload("res://assets/vendor-runtime/frontier-bundle/SSW_VP1_v1.0/_PNG/VP2_Main.png")
const ACTOR := "Lancer"

var destination_x: float
var carrying := true
var clock := 0.0
var figure := Sprite2D.new()
var load_sprite := Sprite2D.new()
var frames: Dictionary

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	frames = {"idle": Sheets.sheet_frames(ACTOR, "Idle"), "walk": Sheets.sheet_frames(ACTOR, "Walk")}
	figure.scale = Vector2.ONE * 2
	add_child(figure)
	load_sprite.texture = ATLAS
	load_sprite.region_enabled = true
	load_sprite.region_rect = Rect2(583, 395, 17, 21)
	add_child(load_sprite)
	load_sprite.visible = carrying

func unload() -> void:
	load_sprite.hide()

func _physics_process(delta: float) -> void:
	clock += delta
	var next_x := move_toward(position.x, destination_x, 42.0 * delta)
	var expected := Vector2(next_x, position.y)
	var ray := PhysicsRayQueryParameters2D.create(expected - Vector2(0, 8), expected + Vector2(0, 12), 3)
	var contact := get_world_2d().direct_space_state.intersect_ray(ray)
	var moved := false
	if not contact.is_empty() and contact.collider is StaticBody2D:
		moved = absf(position.x - next_x) > 0.01
		if moved:
			figure.flip_h = next_x < position.x
		position = contact.position
	load_sprite.position = Vector2(10 if figure.flip_h else -10, -19 + (int(clock * 10) % 2 if moved else 0))
	var animation: Array = frames.walk if moved else frames.idle
	figure.texture = animation[int(clock * (10 if moved else 5)) % animation.size()]
	figure.position = Sheets.sprite_offset(ACTOR, figure.flip_h) * 2 / Sheets.VISUAL_SCALE
