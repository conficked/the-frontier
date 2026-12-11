extends Node2D
# Szadi Art's HELP_SCR composition: native pixels, retained layers, no atlas terrain.
const ASSETS := "res://assets/vendor-runtime/frontier-bundle/authored-set1/"
const CANVAS := Vector2i(1280,480)
const WORLD_BOUNDS := Rect2(0,-60,1280,540)
const NAMES := ["background2","background3","background4","background5","decoratives1","rear ground","decoratives2","decoratives3","handrail","water","main_platform","decoratives4","second_platform","spikes","decoratives5","grass","front_decoratives","front_ground","stairs"]
const SURFACE_NAMES := ["west_bank","west_stair","west_low","west_shelf","bridge_stair","bridge","ruin_bank","east_low","east_supported_ledge","east_shelf","east_exit","optional_root_lower","optional_root_middle","optional_root_crown"]
var frontier := true
var surfaces: Array = []
var layers: Array[Sprite2D] = []
var static_capture := false
var collision_overlay := false
var environment_tick := 0
var phase := -1
var water_material: ShaderMaterial
var solid_collisions := false
var valid := false

func fail_closed(message: String) -> void:
	push_error("Authored SET1 validation failed: " + message)
	process_mode = Node.PROCESS_MODE_DISABLED
	queue_free()

func safe_file_name(value: Variant) -> bool:
	return value is String and value != "" and value.get_file() == value and not ".." in value and not "/" in value and not "\\" in value

func valid_hash(value: Variant) -> bool:
	if not value is String or value.length() != 64:
		return false
	var pattern := RegEx.new()
	pattern.compile("^[0-9a-f]{64}$")
	return pattern.search(value) != null

func whole_number(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value) and value == floor(value))

func numeric_pair(value: Variant, first: int, second: int) -> bool:
	return value is Array and value.size() == 2 and whole_number(value[0]) and whole_number(value[1]) and int(value[0]) == first and int(value[1]) == second

func validate_manifest(manifest: Variant) -> bool:
	if not manifest is Dictionary or manifest.get("schema") != 2 or not numeric_pair(manifest.get("canvas"),CANVAS.x,CANVAS.y):
		return false
	if manifest.get("source_archive") != "new realms and assets/SSWorlds_SET1_v1.0.zip":
		return false
	var toolchain: Variant = manifest.get("toolchain")
	if not toolchain is Dictionary or toolchain != {"pillow":"12.3.0","psd_tools":"1.24.0","zlib":"1.3"}:
		return false
	var records: Variant = manifest.get("layers")
	if not records is Array or records.size() != NAMES.size():
		return false
	for i in range(NAMES.size()):
		var record: Variant = records[i]
		if not record is Dictionary or record.get("index") != i or record.get("name") != NAMES[i]:
			return false
		var file: Variant = record.get("file")
		if not safe_file_name(file) or record.get("resource") != ASSETS + file or record.get("runtime_destination") != ASSETS + file or not valid_hash(record.get("sha256")):
			return false
		var bbox: Variant = record.get("bbox")
		if not bbox is Array or bbox.size() != 4:
			return false
		for coordinate in bbox:
			if not whole_number(coordinate) or coordinate < -2048 or coordinate > 4096:
				return false
		if not FileAccess.file_exists(record.resource) or FileAccess.get_sha256(record.resource) != record.sha256:
			return false
	var animation: Variant = manifest.get("animation")
	if not animation is Dictionary or animation.get("resource") != ASSETS + "water.png" or animation.get("runtime_destination") != ASSETS + "water.png" or not numeric_pair(animation.get("dimensions"),128,64) or not valid_hash(animation.get("sha256")):
		return false
	if not FileAccess.file_exists(animation.resource) or FileAccess.get_sha256(animation.resource) != animation.sha256:
		return false
	var contacts: Variant = manifest.get("contacts")
	if not contacts is Dictionary or contacts.get("resource") != ASSETS + "contacts.json" or contacts.get("surface_names") != SURFACE_NAMES or not valid_hash(contacts.get("sha256")):
		return false
	if not FileAccess.file_exists(contacts.resource) or FileAccess.get_sha256(contacts.resource) != contacts.sha256:
		return false
	var water_texture := load(animation.resource) as Texture2D
	return water_texture != null and water_texture.get_size() == Vector2(128,64)

func validate_contacts(data: Variant, manifest: Dictionary) -> bool:
	if not data is Dictionary or not numeric_pair(data.get("canvas"),CANVAS.x,CANVAS.y):
		return false
	var records: Variant = data.get("surfaces")
	if not records is Array or records.size() != 14:
		return false
	var names := {}
	for record_index in range(records.size()):
		var record: Variant = records[record_index]
		if not record is Dictionary or not record.get("name") is String or record.name == "" or names.has(record.name):
			return false
		if record.name != SURFACE_NAMES[record_index]:
			return false
		names[record.name] = true
		var layer_index: int = NAMES.find(record.get("layer"))
		if layer_index < 0 or record.get("source_sha256") != manifest.layers[layer_index].sha256:
			return false
		var bands: Variant = record.get("bands")
		var points: Variant = record.get("contacts")
		if not bands is Array or bands.is_empty() or not points is Array or points.is_empty():
			return false
		for band in bands:
			if not band is Array or band.size() != 3 or not whole_number(band[0]) or not whole_number(band[1]) or not whole_number(band[2]) or band[0] < 0 or band[1] <= band[0] or band[1] > CANVAS.x or band[2] < 0 or band[2] >= CANVAS.y:
				return false
		var previous_x := -1
		for point in points:
			if not point is Array or point.size() != 2 or not whole_number(point[0]) or not whole_number(point[1]):
				return false
			if point[0] <= previous_x or point[0] < 0 or point[0] >= CANVAS.x or point[1] < 0 or point[1] >= CANVAS.y:
				return false
			var owned := false
			for band in bands:
				if point[0] >= band[0] and point[0] < band[1] and abs(point[1]-band[2]) <= 8:
					owned = true
					break
			if not owned:
				return false
			previous_x = point[0]
	return true

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(ASSETS+"manifest.json"))
	if not validate_manifest(manifest):
		fail_closed("manifest, layer, or water contract")
		return
	var contacts: Variant = JSON.parse_string(FileAccess.get_file_as_string(ASSETS+"contacts.json"))
	if not validate_contacts(contacts,manifest):
		fail_closed("contact schema or bounds")
		return
	var sky_headroom := Polygon2D.new()
	sky_headroom.name = "SkyHeadroom"
	sky_headroom.polygon = PackedVector2Array([Vector2(0,-60),Vector2(CANVAS.x,-60),Vector2(CANVAS.x,0),Vector2(0,0)])
	sky_headroom.color = Color8(78,199,217)
	sky_headroom.z_index = -100
	add_child(sky_headroom)
	for ownership in ["Background","Midground","Route","Foreground"]:
		var group := Node2D.new()
		group.name = ownership
		add_child(group)
	for i in range(NAMES.size()):
		var record: Dictionary = manifest.layers[i]
		var texture := load(record.resource) as Texture2D
		if texture == null or texture.get_size() != Vector2(CANVAS):
			fail_closed("layer texture dimensions: " + record.name)
			return
		var art := Sprite2D.new()
		art.name = NAMES[i]
		art.centered = false
		art.texture = texture
		art.z_index = i-16
		var ownership := "Background" if i < 4 else "Midground" if i < 10 else "Route" if i < 16 else "Foreground"
		get_node(ownership).add_child(art)
		layers.append(art)
	var shader := load("res://campaign/runtime/authored_water.gdshader") as Shader
	if shader == null:
		fail_closed("water shader")
		return
	water_material = ShaderMaterial.new()
	water_material.shader = shader
	water_material.set_shader_parameter("water_frames",load(manifest.animation.resource))
	layers[9].material = water_material
	for contact in contacts.surfaces:
		add_contact(contact)
	var containment := StaticBody2D.new()
	containment.name = "EdgeContainment"
	add_child(containment)
	for x in [-8,1288]:
		var shape := CollisionShape2D.new()
		var rectangle := RectangleShape2D.new()
		rectangle.size = Vector2(16,800)
		shape.shape = rectangle
		shape.position = Vector2(x,200)
		containment.add_child(shape)
	var marker := Label.new()
	marker.name = "Continuation"
	marker.text = "Trail continues →"
	marker.position = Vector2(1120,-38)
	marker.add_theme_font_size_override("font_size",12)
	add_child(marker)
	update_phase()
	valid = true

func add_contact(contact: Dictionary) -> void:
	var solid := StaticBody2D.new()
	solid.name = contact.name
	var solid_structure: bool = solid_collisions and not contact.name.begins_with("optional_root_")
	if solid_collisions and not solid_structure:
		solid.collision_layer = 2
	var points := PackedVector2Array()
	for point in contact.contacts:
		points.append(Vector2(point[0],point[1]))
	if solid_structure:
		add_solid_contact(solid, contact, points)
	var start := 0
	for i in range(1,points.size()+1):
		if solid_structure:
			break
		if i < points.size() and points[i].y == points[start].y:
			continue
		var collider := CollisionShape2D.new()
		var shape := SegmentShape2D.new()
		shape.a = points[start]
		shape.b = Vector2(points[i-1].x+1,points[start].y)
		collider.shape = shape
		collider.one_way_collision = true
		collider.one_way_collision_margin = 2
		solid.add_child(collider)
		start = i
	add_child(solid)
	surfaces.append({"name":contact.name,"layer":contact.layer,"points":points})
	var line := Line2D.new()
	line.name = contact.name+"_overlay"
	line.points = points
	line.default_color = Color(1,0.2,0.6)
	line.width = 1
	line.z_index = 30
	line.visible = false
	add_child(line)

func add_solid_contact(body: StaticBody2D, contact: Dictionary, points: PackedVector2Array) -> void:
	var image := Image.new()
	image.load_png_from_buffer(FileAccess.get_file_as_bytes(layers[NAMES.find(contact.layer)].texture.resource_path))
	var columns: Array[Vector3i] = []
	for point in points:
		var bottom := int(point.y) + 4
		while bottom < CANVAS.y and image.get_pixel(int(point.x), bottom).a * 255 >= 250:
			bottom += 1
		columns.append(Vector3i(int(point.x), int(point.y), bottom))
	var start := 0
	for i in range(1, columns.size() + 1):
		if i < columns.size() and columns[i].x == columns[i - 1].x + 1 and columns[i].y == columns[start].y and columns[i].z == columns[start].z:
			continue
		var shape := RectangleShape2D.new()
		shape.size = Vector2(columns[i - 1].x + 1 - columns[start].x, columns[start].z - columns[start].y)
		var collider := CollisionShape2D.new()
		collider.shape = shape
		collider.position = Vector2(columns[start].x, columns[start].y) + shape.size / 2
		body.add_child(collider)
		start = i

func update_phase() -> void:
	if water_material == null:
		return
	var next := int(environment_tick / 8) % 4
	water_material.set_shader_parameter("live",not static_capture)
	if phase != next:
		phase = next
		water_material.set_shader_parameter("phase",phase)

func _physics_process(_delta: float) -> void:
	if not static_capture:
		environment_tick = Engine.get_physics_frames()
	update_phase()

func show_collision(enabled: bool) -> void:
	collision_overlay = enabled
	for child in get_children():
		if child is Line2D:
			child.visible = enabled
