extends Node2D
const Sheets = preload("res://runtime/actor_sheets.gd")
const COURTYARD := preload("res://assets/ported/camp/castle_refuge_courtyard.png")
const WIDTH := 2200.0
const FLOOR_Y := 480.0
# Live camp.py::POSITIONS[0] is the quartermaster's supply-store station.
const SERVICE := Vector2(160, FLOOR_Y)
# The left supply cart is the quick route back to the bound Mourning Stone.
const DEPARTURE := Vector2(54, FLOOR_Y)
# The clear refuge lane immediately east of the four canonical expedition gates.
const HEARTH := Vector2(1250, FLOOR_Y)
const HEARTH_APPROACH := Vector2(1294, FLOOR_Y)
var npc: Sprite2D
var frames: Array[Texture2D]

func _ready() -> void:
	var background := Sprite2D.new()
	background.texture = COURTYARD
	background.centered = false
	background.texture_filter = TEXTURE_FILTER_NEAREST
	# camp.py draws the walking lane at source y=560; align it with collision y=480.
	background.position = Vector2(0, FLOOR_Y - 560.0)
	add_child(background)
	for rect in [Rect2(0, FLOOR_Y, WIDTH, 60), Rect2(-20, 0, 20, 540), Rect2(WIDTH, 0, 20, 540)]:
		var body := StaticBody2D.new()
		var collider := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		collider.shape = shape
		body.position = rect.get_center()
		body.add_child(collider)
		add_child(body)
	frames = Sheets.sheet_frames("Swordsman", "Idle")
	npc = Sprite2D.new()
	npc.scale = Vector2(2.5, 2.5)
	npc.texture_filter = TEXTURE_FILTER_NEAREST
	npc.position = SERVICE + Sheets.sprite_offset("Swordsman", false)
	add_child(npc)
	build_hearth_marker()

func _process(_delta: float) -> void:
	npc.texture = frames[int(Time.get_ticks_msec() / 140) % frames.size()]

func disc(center: Vector2, radius: float, color: Color, parent: Node2D) -> void:
	var shape := Polygon2D.new()
	var points := PackedVector2Array()
	for i in range(12):
		points.append(center + Vector2.from_angle(TAU * float(i) / 12.0) * radius)
	shape.polygon = points
	shape.color = color
	parent.add_child(shape)

func build_hearth_marker() -> void:
	# The hearth is the only new camp object. It occupies an open canonical lane
	# without covering the authored storehouse, forge, watch, gates, hospice, annex,
	# archive, or training yard.
	var overlay := Node2D.new()
	overlay.z_index = 1
	add_child(overlay)
	disc(HEARTH + Vector2(0, -5), 22.0, Color("433a34"), overlay)
	disc(HEARTH + Vector2(0, -5), 15.0, Color("6f5540"), overlay)
	disc(HEARTH + Vector2(0, -6), 9.0, Color("efc66d"), overlay)
	var flame := Polygon2D.new()
	flame.polygon = PackedVector2Array([
		HEARTH + Vector2(-9, -10), HEARTH + Vector2(-2, -44), HEARTH + Vector2(3, -24),
		HEARTH + Vector2(10, -37), HEARTH + Vector2(12, -10)
	])
	flame.color = Color("d88a3e")
	overlay.add_child(flame)
