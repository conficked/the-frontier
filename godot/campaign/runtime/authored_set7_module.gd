extends Node2D
const ASSETS := "res://assets/vendor-runtime/frontier-bundle/authored-set7/"
const CANVAS := Vector2i(1024,640)
const WORLD_BOUNDS := Rect2(0,0,1024,640)
const CONTRACT_SHA := "ca0bd9b29c723e8bad87cf133849b36d803983ec2a672c6584f898450ebec9dc"
const CONTACTS_SHA := "90a5a5a010c5185c0e02458c3027e3438d2d76140ca7f90874d3ef98614d44c5"
var layers: Array[Sprite2D] = []
var overlays: Array[Sprite2D] = []
var surfaces: Array = []
var static_capture := false
var solid_collisions := false
var phase := -1
var environment_tick := 0
var valid := false

func validate_manifest(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	if not (value.get("schema") is float or value.get("schema") is int) or value.get("schema") != 7 or not value.get("canvas") is Array or value.get("canvas") != JSON.parse_string("[1024,640]"):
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
	if value.get("source_archive") != "new realms and assets/SSW_SET7_v1.0.zip":
		return false
	if not value.get("overlays") is Array or value.get("overlays") != JSON.parse_string(JSON.stringify([{"family":"plantC1","file":"animations/plantC1.png","layer_index":17,"position":[193,512],"cell":[32,32],"frames":6,"evidence":"First-frame opaque pixels match layer 17 exactly at native coordinates; no synthetic replacement"}])):
		return false
	if FileAccess.get_sha256(ASSETS+"contacts.json") != CONTACTS_SHA or FileAccess.get_sha256(ASSETS+"composite.png") != contract.composite_sha256 or (not OS.has_feature("template") and FileAccess.get_sha256(ASSETS+"source/SSW_SET7_v1.0.zip") != contract.archive_sha256):
		return false
	# Exported builds ship without the raw pack sources under source/, and rewrite .import files.
	for record in contract.layers + contract.animations + contract.records + contract.imports:
		if OS.has_feature("template") and (record.file.begins_with("source/") or record.file.ends_with(".import")):
			continue
		if FileAccess.get_sha256(ASSETS+record.file) != record.sha256:
			return false
	return true

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(ASSETS+"manifest.json"))
	if not validate_manifest(manifest):
		push_error("SET7 fixture validation failed")
		process_mode = Node.PROCESS_MODE_DISABLED
		return
	for record in manifest.layers:
		var texture := load(ASSETS+record.file) as Texture2D
		if texture == null or texture.get_size() != Vector2(CANVAS):
			push_error("SET7 layer dimensions failed")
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
	for record in contacts.surfaces:
		if solid_collisions and record.kind != "climb_area" and not record.name.ends_with("_wood_bridge") and record.name != "wood_step":
			continue
		add_contact(record)
	if solid_collisions:
		add_solid_structure(16, "RootAndRock")
		add_solid_structure(19, "EasternCrag")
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
	if record.kind == "climb_area":
		var area := Area2D.new()
		area.collision_layer = 2
		area.collision_mask = 1
		area.add_to_group("set7_ladders")
		body = area
		var rect: Array = record.rect
		var shape := RectangleShape2D.new()
		shape.size = Vector2(rect[2],rect[3])
		var collider := CollisionShape2D.new()
		collider.shape = shape
		collider.position = Vector2(rect[0],rect[1])+shape.size/2
		body.add_child(collider)
		line.points = PackedVector2Array([Vector2(262,176),Vector2(282,176),Vector2(282,288),Vector2(262,288),Vector2(262,176)])
	else:
		body = StaticBody2D.new()
		if solid_collisions:
			body.collision_layer = 2
		var points := PackedVector2Array()
		for point in record.points:
			points.append(Vector2(point[0],point[1]))
		# Each native pixel owns a horizontal tread; no slope smoothing or hidden fill.
		for point in points:
			var shape := SegmentShape2D.new()
			shape.a = point
			shape.b = point+Vector2.RIGHT
			var collider := CollisionShape2D.new()
			collider.shape = shape
			collider.one_way_collision = true
			collider.one_way_collision_margin = 1
			body.add_child(collider)
		line.points = points
	body.name = record.name
	add_child(body)
	add_child(line)

func add_solid_structure(layer_index: int, label: String) -> void:
	var image := layers[layer_index].texture.get_image()
	var bounds := image.get_used_rect()
	var body := StaticBody2D.new()
	body.name = label
	var active := {}
	for x in range(bounds.position.x, bounds.end.x + 1):
		var runs := {}
		var y := bounds.position.y
		while x < bounds.end.x and y < bounds.end.y:
			if image.get_pixel(x, y).a < 0.98:
				y += 1
				continue
			var top := y
			while y < bounds.end.y and image.get_pixel(x, y).a >= 0.98:
				y += 1
			if y - top >= 3:
				var span := Vector2i(top, y)
				runs[span] = true
				if not active.has(span):
					active[span] = x
		for span: Vector2i in active.keys():
			if runs.has(span):
				continue
			var left: int = active[span]
			var shape := RectangleShape2D.new()
			# Slightly overlap adjacent columns so standing on a shared edge still resolves as floor.
			shape.size = Vector2(x - left + 0.06, span.y - span.x)
			var collider := CollisionShape2D.new()
			collider.shape = shape
			collider.position = Vector2((left + x) / 2.0, (span.x + span.y) / 2.0)
			body.add_child(collider)
			active.erase(span)
	add_child(body)

func show_collision(enabled: bool) -> void:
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
	if not static_capture:
		set_global_tick(Engine.get_physics_frames())
