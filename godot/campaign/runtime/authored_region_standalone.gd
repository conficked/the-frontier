extends Node2D

const Region = preload("res://campaign/runtime/authored_region_module.gd")
const Player = preload("res://campaign/runtime/campaign_player.gd")
@export var region := 3
var module: Node2D
var player: CharacterBody2D
var camera: Camera2D
var respawn_time := 0.0

func _ready() -> void:
	module = Region.new()
	module.region = region
	add_child(module)
	if not module.valid:
		return
	player = Player.new()
	player.step_height = 20
	player.position = module.spawn
	add_child(player)
	camera = Camera2D.new()
	var zoom := ceilf(maxf(1.0, maxf(960.0 / module.canvas.x, 540.0 / module.canvas.y)))
	camera.zoom = Vector2.ONE * zoom
	add_child(camera)
	for x in [-8, module.canvas.x + 8]:
		var body := StaticBody2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(16, module.canvas.y + 256)
		var collider := CollisionShape2D.new()
		collider.shape = shape
		collider.position = Vector2(x, module.canvas.y / 2)
		body.add_child(collider)
		add_child(body)
	var layer := CanvasLayer.new()
	add_child(layer)
	var title := Label.new()
	title.text = module.manifest.title
	title.position = Vector2(18, 12)
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_shadow_color", Color.BLACK)
	title.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(title)
	var controls := Label.new()
	var ladder_controls := " · W/S climb" if region in [3, 6] else ""
	controls.text = "A/D move · Space jump · S+Space drop%s · R restart · Esc title" % ladder_controls
	controls.position = Vector2(18, 508)
	controls.add_theme_color_override("font_shadow_color", Color.BLACK)
	controls.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(controls)

func _process(delta: float) -> void:
	if player == null:
		return
	var half_view := Vector2(480, 270) / camera.zoom
	camera.position.x = clampf(player.position.x, half_view.x, module.canvas.x - half_view.x)
	camera.position.y = clampf(player.position.y - 80 / camera.zoom.y, half_view.y, module.canvas.y - half_view.y)
	if player.dead:
		respawn_time += delta
	if player.position.y > module.canvas.y + 48 or respawn_time >= 0.8:
		player.retry()
		player.position = module.spawn
		respawn_time = 0

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			get_tree().change_scene_to_file("res://main.tscn")
		elif event.physical_keycode == KEY_R:
			get_tree().reload_current_scene()
