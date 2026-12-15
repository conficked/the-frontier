extends Node2D

const ASSETS := "res://assets/vendor-runtime/frontier-bundle/set1-set2-transition/"
const DIMENSIONS := Vector2i(1024, 480)
var valid := false
var lower_points := PackedVector2Array()
var static_capture := false
var water: ShaderMaterial

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ASSETS + "manifest.json"))
	if data.get("schema") != 2 or data.get("dimensions") != [1024.0, 480.0]:
		push_error("Connection manifest bounds")
		return
	for record in data.background_sources:
		if FileAccess.get_sha256(record.source) != record.sha256:
			push_error("Connection artist source drift")
			return
	for record in data.generated:
		if FileAccess.get_sha256(ASSETS + record.file) != record.sha256:
			push_error("Connection backdrop drift")
			return
	add_sprite("SkyHeadroom", ASSETS + "headroom.png", Rect2(), Vector2(0, -60), -100)
	add_sprite("DistantLandscape", ASSETS + "background.png", Rect2(), Vector2.ZERO, -40)
	add_sprite("WoodlandTreeContinuation", ASSETS + "woodland-tree-edge.png", Rect2(), Vector2.ZERO, -10)
	var river := Polygon2D.new()
	river.polygon = PackedVector2Array([Vector2(0, 318), Vector2(1024, 318), Vector2(1024, 480), Vector2(0, 480)])
	river.color = Color8(int(data.river_color[0]), int(data.river_color[1]), int(data.river_color[2]), int(data.river_color[3]))
	var depth := river.color.lerp(Color("#101523"), 0.73)
	river.vertex_colors = PackedColorArray([river.color, river.color, depth, depth])
	river.z_index = 2
	add_child(river)
	add_sprite("RavineIslets", "res://assets/vendor-runtime/frontier-bundle/road-backdrops/ravine-rocks.png", Rect2(), Vector2(0, -192), 4)
	water = ShaderMaterial.new()
	water.shader = load("res://campaign/runtime/authored_water.gdshader")
	water.set_shader_parameter("water_frames", load("res://assets/vendor-runtime/frontier-bundle/authored-set1/water.png"))
	for record in data.placements:
		var crop := Rect2(record.rect[0], record.rect[1], record.rect[2] - record.rect[0], record.rect[3] - record.rect[1])
		var sprite := add_sprite(record.name, record.source, crop, Vector2(record.position[0], record.position[1]), int(record.z))
		if record.name.begins_with("river_"):
			sprite.material = water
		if record.get("solid", false):
			add_shore_collision(record, crop)
	for record in data.contacts:
		var body := StaticBody2D.new()
		body.name = record.name + "_collision"
		body.collision_layer = 1
		var outline := PackedVector2Array()
		for point in record.points:
			var at := Vector2(point[0], point[1])
			lower_points.append(at)
			if outline.is_empty() or outline[-1] != at:
				outline.append(at)
				outline.append(at + Vector2.RIGHT)
			else:
				# Keep only the endpoints of each flat run in the physics polygon.
				outline[-1] = at + Vector2.RIGHT
		var bottom: float = record.points[0][1] + 8 if record.name != "woodland_rise" else DIMENSIONS.y
		outline.append(Vector2(outline[-1].x, bottom))
		outline.append(Vector2(outline[0].x, bottom))
		var shape := CollisionPolygon2D.new()
		shape.polygon = outline
		body.add_child(shape)
		add_child(body)
	valid = lower_points.size() == DIMENSIONS.x

func add_shore_collision(record: Dictionary, crop: Rect2) -> void:
	var image := Image.new()
	image.load_png_from_buffer(FileAccess.get_file_as_bytes(record.source))
	var body := StaticBody2D.new()
	body.name = record.name + "_collision"
	body.collision_layer = 1
	body.position = Vector2(record.position[0], record.position[1])
	for x in range(int(crop.position.x), int(crop.end.x)):
		var y := int(crop.position.y)
		while y < crop.end.y:
			if image.get_pixel(x, y).a < 0.98:
				y += 1
				continue
			var top := y
			while y < crop.end.y and image.get_pixel(x, y).a >= 0.98:
				y += 1
			if y - top < 3:
				continue
			var shape := RectangleShape2D.new()
			shape.size = Vector2(1, y - top)
			var collider := CollisionShape2D.new()
			collider.shape = shape
			collider.position = Vector2(x + 0.5, (top + y) / 2.0) - crop.position
			body.add_child(collider)
	add_child(body)

func add_sprite(label: String, source: String, crop: Rect2, at: Vector2, depth: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = label
	sprite.centered = false
	sprite.texture = load(source)
	sprite.position = at
	sprite.z_index = depth
	if crop.size != Vector2.ZERO:
		sprite.region_enabled = true
		sprite.region_rect = crop
	add_child(sprite)
	return sprite

func _physics_process(_delta: float) -> void:
	if water != null:
		water.set_shader_parameter("live", not static_capture)
		water.set_shader_parameter("phase", int(Engine.get_physics_frames() / 8) % 4)
