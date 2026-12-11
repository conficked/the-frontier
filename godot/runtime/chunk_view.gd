extends Node2D
const Stream = preload("res://model/seed_stream.gd")
const FOREST_BG = preload("res://assets/ported/forest/Background.png")
const TREE_BG = preload("res://assets/ported/forest/tree-background.png")
const DARK_TREE = preload("res://assets/ported/forest/Dark-Tree.png")
const ROCKS = preload("res://assets/ported/forest/Props-Rocks.png")
var descriptor: Dictionary
var world_seed: String
var claimed: Array = []

func setup(chunk: Dictionary, seed_text: String) -> void:
	descriptor = chunk
	world_seed = seed_text
	position = Vector2(chunk.origin[0], 0)
	for solid in chunk.collision:
		var r: Array = solid.rect
		var body := StaticBody2D.new()
		var collider := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(r[2], r[3])
		collider.shape = shape
		body.position = Vector2(r[0] + r[2] / 2.0, r[1] + r[3] / 2.0)
		if solid.get("one_way",false):
			collider.one_way_collision = true
			body.set_meta("one_way",true)
			body.collision_layer = 2
		body.add_child(collider)
		add_child(body)
	queue_redraw()

func _draw() -> void:
	var width: float = descriptor.dimensions[0]
	draw_rect(Rect2(0, 0, width, 540), Color("10151b"))
	for x in range(0, int(width), FOREST_BG.get_width()):
		draw_texture_rect(FOREST_BG, Rect2(x, 0, FOREST_BG.get_width(), 540), false, Color(0.72, 0.78, 0.72, 1.0))
	for x in range(-80, int(width) + 160, 220):
		draw_texture_rect(TREE_BG, Rect2(x, 80, 220, 360), false, Color(0.54, 0.68, 0.54, 0.66))
	for i in range(12):
		var value := Stream.integer(world_seed, descriptor.id + "/forest-props", i)
		var x := float(value % int(width))
		var tree_region := Rect2((i % 4) * 112, 0, 112, 384)
		draw_texture_rect_region(DARK_TREE, Rect2(x - 56, 120 + (i % 3) * 35, 112, 384), tree_region, Color(0.62, 0.72, 0.60, 0.93))
	for solid in descriptor.collision:
		var r: Array = solid.rect
		draw_rect(Rect2(r[0], r[1], r[2], r[3]), Color("283126"))
		draw_line(Vector2(r[0], r[1]), Vector2(r[0] + r[2], r[1]), Color("9fa470"), 3)
	for i in range(11):
		var stone_x := float(Stream.integer(world_seed, descriptor.id + "/stones", i) % int(width))
		draw_texture_rect_region(ROCKS, Rect2(stone_x, 462, 40, 32), Rect2((i % 6) * 32, 0, 32, 32), Color(0.76, 0.78, 0.70, 1.0))
	for marker in descriptor.markers:
		var p := Vector2(marker.position[0], 480)
		if marker.kind == "dungeon":
			draw_circle(p - Vector2(0, 30), 46, Color("4b5546"))
			draw_rect(Rect2(p - Vector2(29, 56), Vector2(58, 56)), Color("070b0a"))
			draw_string(ThemeDB.fallback_font, p - Vector2(75, 92), "CRYPT BELOW", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("ddd0a2"))
		elif marker.kind == "landmark":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-24, 0), p + Vector2(-15, -74), p + Vector2(11, -90), p + Vector2(24, 0)]), Color("767467"))
			draw_circle(p + Vector2(0, -50), 7, Color("dcc168") if claimed.has(marker.id) else Color("78c4ae"))
		draw_string(ThemeDB.fallback_font, p + Vector2(-78, 25), marker.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("e4d7ad"))
