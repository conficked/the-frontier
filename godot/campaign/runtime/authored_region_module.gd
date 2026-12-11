extends Node2D

@export var region := 3
var valid := false
var manifest: Dictionary
var layers: Array[Sprite2D] = []
var canvas := Vector2i.ZERO
var spawn := Vector2.ZERO

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	var assets := "res://assets/vendor-runtime/frontier-bundle/authored-set%d/" % region
	manifest = JSON.parse_string(FileAccess.get_file_as_string(assets + "manifest.json"))
	canvas = Vector2i(manifest.canvas[0], manifest.canvas[1])
	spawn = Vector2(manifest.spawn[0], manifest.spawn[1])
	var main_layer: int = manifest.player_layer
	for record in manifest.layers:
		if FileAccess.get_sha256(assets + record.file) != record.sha256:
			push_error("Region source drift: " + record.file)
			return
		var art := Sprite2D.new()
		art.texture = load(assets + record.file)
		if art.texture == null or art.texture.get_size() != Vector2(canvas):
			push_error("Region layer dimensions: " + record.file)
			return
		art.name = "Layer_%02d" % int(record.index)
		art.centered = false
		art.z_index = int(record.index) - main_layer
		add_child(art)
		layers.append(art)
	var ledges: Array = LEDGES.get(region, [])
	var tops: Array[Dictionary] = []
	for zone in ledges:
		tops.append({})
	for record in manifest.contacts:
		var body := StaticBody2D.new()
		body.name = "Structure_%d" % int(record.layer)
		body.collision_layer = 2 if record.one_way else 1
		for rect in record.rectangles:
			var zone := -1 if record.one_way else _ledge_of(ledges, rect)
			if zone >= 0:
				for x in range(rect[0], rect[0] + rect[2]):
					tops[zone][x] = mini(tops[zone].get(x, rect[1]), rect[1])
				continue
			var shape := RectangleShape2D.new()
			shape.size = Vector2(rect[2], rect[3])
			var collider := CollisionShape2D.new()
			collider.shape = shape
			collider.position = Vector2(rect[0], rect[1]) + shape.size / 2
			collider.one_way_collision = record.one_way
			collider.one_way_collision_margin = 2
			body.add_child(collider)
		add_child(body)
	if not ledges.is_empty():
		_add_ledge_treads(ledges, tops)
	if region == 3:
		add_ladder(Vector2(48, 216), 350.0)
		add_ladder(Vector2(336, 0), 60.0)
	elif region == 5:
		add_bridge(Vector2(634, 253), 140.0, "authored-set4/05-decoratives3.png", Rect2(96, 222, 224, 15))
		add_ladder(Vector2(742, 253), 563.0)
		add_ladder_art(Vector2(731, 249), 563.0)
		add_bridge(Vector2(160, 466), 44.0, "authored-set4/05-decoratives3.png", Rect2(96, 222, 224, 15), true)
		add_bridge(Vector2(184, 410), 40.0, "authored-set4/05-decoratives3.png", Rect2(96, 222, 224, 15), true)
	elif region == 6:
		add_ladder(Vector2(1137, 220), 381.0)
		add_bridge(Vector2(346, 544), 76.0, "authored-set6/15-platform2.png", Rect2(1089, 381, 153, 14))
		add_bridge(Vector2(442, 528), 44.0, "authored-set6/15-platform2.png", Rect2(1089, 381, 153, 14))
		add_bridge(Vector2(24, 525), 40.0, "authored-set6/15-platform2.png", Rect2(1089, 381, 153, 14), true)
	valid = true

# Floating rock ledges that become jump-through: solid ones bonk every jump in the caverns maze.
const LEDGES := {3: [Rect2i(224, 20, 32, 32), Rect2i(224, 115, 160, 66), Rect2i(448, 147, 128, 66),
		Rect2i(0, 211, 128, 38), Rect2i(288, 221, 64, 24), Rect2i(88, 247, 8, 9)],
	5: [Rect2i(64, 89, 192, 58), Rect2i(0, 185, 160, 26), Rect2i(64, 249, 160, 57), Rect2i(0, 380, 160, 55),
		Rect2i(320, 270, 40, 80)]}
const TREAD_STEP := 8

func _ledge_of(ledges: Array, rect: Array) -> int:
	var r := Rect2i(int(rect[0]), int(rect[1]), int(rect[2]), int(rect[3]))
	for i in ledges.size():
		if ledges[i].encloses(r):
			return i
	return -1

# The grass tops are jagged, so each ledge gets a smoothed chain of one-way segments.
func _add_ledge_treads(ledges: Array, tops: Array[Dictionary]) -> void:
	var body := StaticBody2D.new()
	body.name = "Ledges"
	body.collision_layer = 2
	for z in ledges.size():
		var zone: Rect2i = ledges[z]
		var points: Array[Vector2] = []
		var x: int = zone.position.x
		while x < zone.end.x:
			var window: Array[int] = []
			for i in range(x, mini(x + TREAD_STEP, zone.end.x)):
				if tops[z].has(i):
					window.append(tops[z][i])
			if not window.is_empty():
				window.sort()
				points.append(Vector2(x + TREAD_STEP / 2.0, window[window.size() / 2]))
			x += TREAD_STEP
		if points.is_empty():
			continue
		points.push_front(Vector2(zone.position.x, points.front().y))
		points.append(Vector2(zone.end.x, points.back().y))
		for i in points.size() - 1:
			var seg := SegmentShape2D.new()
			seg.a = points[i]
			seg.b = points[i + 1]
			var collider := CollisionShape2D.new()
			collider.shape = seg
			collider.one_way_collision = true
			collider.one_way_collision_margin = 4
			body.add_child(collider)
	add_child(body)

# Solid span over a gap the authored map leaves too wide to jump or bottomless.
func add_bridge(top_left: Vector2, width: float, art_file: String, crop: Rect2, one_way := false) -> void:
	var body := StaticBody2D.new()
	body.name = "Bridge"
	body.collision_layer = 2 if one_way else 1
	var shape := RectangleShape2D.new()
	shape.size = Vector2(width, 6)
	var collider := CollisionShape2D.new()
	collider.shape = shape
	collider.position = top_left + shape.size / 2
	collider.one_way_collision = one_way
	body.add_child(collider)
	var texture := load("res://assets/vendor-runtime/frontier-bundle/" + art_file) as Texture2D
	var x := 0.0
	while x < width:
		var art := Sprite2D.new()
		art.texture = texture
		art.centered = false
		art.region_enabled = true
		art.region_rect = Rect2(crop.position, Vector2(minf(crop.size.x, width - x), crop.size.y))
		art.position = top_left + Vector2(x, -1)
		body.add_child(art)
		x += crop.size.x
	add_child(body)

func add_ladder_art(top: Vector2, bottom: float) -> void:
	var texture := preload("res://assets/vendor-runtime/frontier-bundle/authored-set3/10-ladder.png")
	var y := top.y
	while y < bottom:
		var art := Sprite2D.new()
		art.texture = texture
		art.centered = false
		art.region_enabled = true
		art.region_rect = Rect2(37, 208, 22, minf(96.0, bottom - y))
		art.position = Vector2(top.x, y)
		art.z_index = -1
		add_child(art)
		y += 96.0

func add_ladder(top: Vector2, bottom: float) -> void:
	var ladder := Marker2D.new()
	ladder.position = top
	ladder.set_meta("length", bottom - top.y)
	ladder.add_to_group("campaign_ladders")
	add_child(ladder)
