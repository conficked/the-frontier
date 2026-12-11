extends Node2D
const ASSETS := "res://assets/vendor-runtime/frontier-bundle/authored-set2/"
const CANVAS := Vector2i(1280,480)
const WORLD_BOUNDS := Rect2(0,0,1280,480)
const CONTRACT_SHA := "343cbea9e9bace7dc3715d55e7d0a84e3390b1dcccd3d37f8a9fd39ec6be3799"
const CONTACTS_SHA := "e75830304e7c2aa37ee28cabf24388ff34b135a03a8e04d43cd1e8ab5ab94fbc"
var layers: Array[Sprite2D] = []
var overlays: Array[Sprite2D] = []
var surfaces: Array = []
var static_capture := false
var phase := -1
var environment_tick := 0
var valid := false
var solid_collisions := false
var spikes: Area2D

const PLAYABLE_SPANS := [
	[11, "east_roof_step1", 1024, 1120, 58, 74],
	[11, "east_roof_step2", 1152, 1248, 58, 74],
	[12, "west_upper_bridge", 32, 224, 90, 102],
	[12, "west_upper_stairs", 224, 256, 58, 103],
	[12, "upper_center_bridge", 256, 588, 58, 74],
	[12, "upper_east_bridge", 992, 1280, 90, 102],
	[12, "west_lower_bridge", 120, 232, 218, 234],
	[12, "west_middle_stairs", 232, 256, 185, 227],
	[12, "west_middle_bridge", 256, 416, 185, 202],
	[12, "east_long_bridge", 832, 992, 282, 299],
	[12, "east_stairs", 624, 704, 109, 200],
	[14, "east_small_step1", 1040, 1104, 153, 171],
	[14, "east_small_step2", 1104, 1168, 185, 202],
	[17, "center_wood_bridge", 448, 520, 345, 359],
	[17, "east_wood_bridge", 920, 992, 345, 359],
	[13, "rear_west_crown", 384, 448, 152, 174],
	[13, "rear_west_slope", 448, 512, 155, 214],
	[13, "rear_west_lower", 512, 576, 215, 250],
	[13, "rear_east_crown", 608, 736, 183, 214],
	[13, "rear_east_lower", 736, 768, 215, 250],
	[16, "rear_lower_crown", 672, 832, 280, 305],
	[16, "rear_lower_slope", 640, 672, 280, 338],
	[18, "west_verge", 0, 128, 215, 240],
	[18, "west_slope", 128, 208, 225, 303],
	[18, "west_slope_end", 208, 256, 280, 307],
	[18, "west_bottom", 0, 128, 440, 465],
	[18, "center_islet", 320, 448, 342, 369],
	[18, "center_floor", 384, 448, 438, 460],
	[18, "center_stairs", 448, 568, 375, 455],
	[18, "center_ground", 568, 704, 375, 398],
	[18, "center_ground_slope", 704, 800, 380, 437],
	[18, "east_lone_pillar", 864, 896, 377, 399],
	[18, "west_lone_pillar", 160, 192, 407, 430],
	[18, "west_turf_pillar", 256, 288, 377, 405],
	[18, "east_lower_shelf", 992, 1088, 282, 305],
	[18, "east_ground_slope", 1088, 1184, 248, 301],
	[18, "east_verge", 1184, 1280, 248, 272],
]

func validate_manifest(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	if not (value.get("schema") is float or value.get("schema") is int) or value.get("schema") != 2 or not value.get("canvas") is Array or value.get("canvas") != JSON.parse_string("[1280,480]"):
		return false
	if FileAccess.get_sha256(ASSETS+"contract.json") != CONTRACT_SHA:
		return false
	var contract: Variant = JSON.parse_string(FileAccess.get_file_as_string(ASSETS+"contract.json"))
	if not contract is Dictionary:
		return false
	for key in contract:
		if typeof(value.get(key)) != typeof(contract[key]) or value.get(key) != contract[key]:
			return false
	for field in ["contract_sha256","contacts_sha256","source_archive"]:
		if not value.get(field) is String:
			return false
	if value.get("contract_sha256") != CONTRACT_SHA or value.get("contacts_sha256") != CONTACTS_SHA:
		return false
	if value.get("source_archive") != "new realms and assets/SSWorlds_SET2_v1.0.zip":
		return false
	if FileAccess.get_sha256(ASSETS+"contacts.json") != CONTACTS_SHA or FileAccess.get_sha256(ASSETS+"composite.png") != contract.composite_sha256 or (not OS.has_feature("template") and FileAccess.get_sha256(ASSETS+"source/SSWorlds_SET2_v1.0.zip") != contract.archive_sha256):
		return false
	if Engine.get_version_info().string != "4.7.2-stable (official)" or Engine.get_version_info().hash != "ed1daf0bf001b61586d9930840f2f1394092c079":
		return false
	# Exported builds ship without the raw pack sources under source/, and rewrite .import files.
	for record in contract.layers + contract.animations + contract.records + contract.imports:
		if OS.has_feature("template") and (record.file.begins_with("source/") or record.file.ends_with(".import")):
			continue
		if FileAccess.get_sha256(ASSETS+record.file) != record.sha256:
			return false
	for record in contract.layers + contract.animations:
		var dimensions: Array = contract.canvas if record in contract.layers else record.dimensions
		if not validate_texture(load(ASSETS+record.file) as Texture2D,ASSETS+record.file,Vector2i(dimensions[0],dimensions[1])):
			return false
	return true

func validate_texture(texture: Texture2D, path: String, dimensions: Vector2i) -> bool:
	if texture == null or texture.get_size() != Vector2(dimensions):
		return false
	var raw := Image.new()
	if raw.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		return false
	var imported := texture.get_image()
	if imported == null:
		return false
	raw.convert(Image.FORMAT_RGBA8)
	imported.convert(Image.FORMAT_RGBA8)
	return raw.get_size() == dimensions and raw.get_data() == imported.get_data()

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(ASSETS+"manifest.json"))
	if not validate_manifest(manifest):
		push_error("SET2 fixture validation failed")
		process_mode = Node.PROCESS_MODE_DISABLED
		return
	for record in manifest.layers:
		var texture := load(ASSETS+record.file) as Texture2D
		if texture == null or texture.get_size() != Vector2(CANVAS):
			push_error("SET2 layer dimensions failed")
			return
		var art := Sprite2D.new()
		art.name = "Layer_%02d_%s" % [int(record.index),record.name]
		art.centered = false
		art.texture = texture
		art.z_index = int(record.index)*2
		add_child(art)
		layers.append(art)
	for record in manifest.overlays:
		var art := Sprite2D.new()
		art.name = "Overlay_"+record.family
		art.centered = false
		art.texture = load(ASSETS+record.file)
		art.region_enabled = true
		art.position = Vector2(record.position[0],record.position[1])
		art.z_index = int(record.layer_index)*2+1
		art.visible = not static_capture
		add_child(art)
		overlays.append(art)
	var contacts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ASSETS+"contacts.json"))
	if solid_collisions:
		for span in PLAYABLE_SPANS:
			add_playable_contact(span)
		add_spikes()
	else:
		for record in contacts.surfaces:
			add_contact(record)
	valid = true
	set_global_tick(0)

func add_contact(record: Dictionary) -> void:
	surfaces.append(record)
	var body: CollisionObject2D
	var line := Line2D.new()
	line.name = "Contact_"+record.name
	line.z_index = 100
	line.width = 1
	line.default_color = Color(1,0,0.75)
	line.visible = false
	body = StaticBody2D.new()
	var run := PackedVector2Array()
	var previous := Vector2(-100,-100)
	for point in record.points:
		var native := Vector2(point[0],point[1])
		var shape := SegmentShape2D.new()
		shape.a = native
		shape.b = native+Vector2.RIGHT
		var collider := CollisionShape2D.new()
		collider.shape = shape
		collider.one_way_collision = true
		collider.one_way_collision_margin = 1
		body.add_child(collider)
		if not run.is_empty() and native.x != previous.x+1:
			var segment := line.duplicate() as Line2D
			segment.points = run
			add_child(segment)
			run = PackedVector2Array()
		run.append(native)
		run.append(native+Vector2.RIGHT)
		previous = native
	line.points = run
	body.name = record.name
	add_child(body)
	add_child(line)

func add_playable_contact(span: Array) -> void:
	var image := Image.new()
	image.load_png_from_buffer(FileAccess.get_file_as_bytes(layers[span[0]].texture.resource_path))
	var optional: bool = span[0] != 18
	var body := StaticBody2D.new()
	body.name = span[1]
	body.collision_layer = 2 if optional else 1
	for x in range(span[2], span[3]):
		var top := -1
		for y in range(span[4], span[5]):
			if image.get_pixel(x, y).a == 1 and (span[0] in [11, 12, 14, 17] or image.get_pixel(x, y - 1).a < 0.98) and image.get_pixel(x, y + 1).a >= 0.98 and image.get_pixel(x, y + 2).a >= 0.98:
				top = y
				break
		if top < 0:
			continue
		var bottom := top + 3
		while bottom < CANVAS.y and image.get_pixel(x, bottom).a >= 0.98:
			bottom += 1
		if optional:
			bottom = mini(bottom, top + 4)
		var shape := RectangleShape2D.new()
		shape.size = Vector2(1, bottom - top)
		var collider := CollisionShape2D.new()
		collider.shape = shape
		collider.one_way_collision = optional
		collider.one_way_collision_margin = 2
		collider.position = Vector2(x + 0.5, (top + bottom) / 2.0)
		body.add_child(collider)
	add_child(body)

func add_spikes() -> void:
	spikes = Area2D.new()
	spikes.name = "Spikes"
	spikes.collision_layer = 0
	spikes.collision_mask = 1
	var image := Image.new()
	image.load_png_from_buffer(FileAccess.get_file_as_bytes(layers[19].texture.resource_path))
	var bounds := image.get_used_rect()
	for x in range(bounds.position.x, bounds.end.x):
		var y := bounds.position.y
		while y < bounds.end.y:
			if image.get_pixel(x, y).a < 0.98:
				y += 1
				continue
			var top := y
			while y < bounds.end.y and image.get_pixel(x, y).a >= 0.98:
				y += 1
			var shape := RectangleShape2D.new()
			shape.size = Vector2(1, y - top)
			var collider := CollisionShape2D.new()
			collider.shape = shape
			collider.position = Vector2(x + 0.5, (top + y) / 2.0)
			spikes.add_child(collider)
	add_child(spikes)

func draw_playable_collision(view: Node2D) -> void:
	for body in get_children():
		if not (body is StaticBody2D or body == spikes):
			continue
		for collider in body.get_children():
			if collider is CollisionShape2D and collider.shape is RectangleShape2D:
				var bounds := Rect2(collider.position - collider.shape.size / 2, collider.shape.size)
				var color := Color(1, 0.2, 0.1, 0.6) if body == spikes else Color(0.1, 1, 0.7, 0.3)
				view.draw_rect(bounds, color)
				view.draw_line(bounds.position, bounds.position + Vector2(bounds.size.x, 0), Color.MAGENTA, 1)

func show_collision(enabled: bool) -> void:
	if solid_collisions:
		var view := get_node_or_null("PlayableCollision") as Node2D
		if view == null:
			view = Node2D.new()
			view.name = "PlayableCollision"
			view.z_index = 100
			view.draw.connect(draw_playable_collision.bind(view))
			add_child(view)
		view.visible = enabled
		view.queue_redraw()
	for child in get_children():
		if child is Line2D:
			child.visible = enabled

func set_global_tick(tick: int) -> void:
	environment_tick = tick
	var next := int(tick / 8) % 6
	for art in overlays:
		art.visible = not static_capture
	if next == phase:
		return
	phase = next
	for art in overlays:
		art.region_rect = Rect2((phase % 4)*32,int(phase / 4)*32,32,32)

func _physics_process(_delta: float) -> void:
	if spikes != null:
		for body in spikes.get_overlapping_bodies():
			if body.is_in_group("warrior"):
				body.take_damage(25)
	if not static_capture:
		set_global_tick(Engine.get_physics_frames())
