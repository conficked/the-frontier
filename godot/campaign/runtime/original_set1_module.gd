extends Node2D
const ASSETS := "res://assets/vendor-runtime/frontier-bundle/original-set1/"
const WORLD_BOUNDS := Rect2(0,-60,1600,540)
var frontier := true
var static_capture := false
var layers: Array[Sprite2D] = []
var animations: Array[Sprite2D] = []
var surfaces: Array = []
var environment_tick := 0
var phase := -1
func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ASSETS+"manifest.json"))
	for record in manifest.source_records + manifest.layers:
		if record.file.get_file() != record.file or FileAccess.get_sha256(ASSETS+record.file) != record.sha256:
			push_error("Original SET1 provenance failure")
			queue_free()
			return
	for i in range(manifest.layers.size()):
		var record: Dictionary = manifest.layers[i]
		var sprite := Sprite2D.new()
		sprite.name = record.file.get_basename()
		sprite.texture = load(ASSETS+record.file)
		sprite.centered = false
		sprite.position.y = -60
		sprite.z_index = [-20,-10,-2,3][i]
		add_child(sprite)
		layers.append(sprite)
	for x in range(384,960,32):
		animated("water",Vector2(x,432),Vector2i(32,64),-5)
	for p in [Vector2(330,302),Vector2(932,306)]: animated("plant1",p,Vector2i(32,32),-1)
	for contact in manifest.contacts:
		var body := StaticBody2D.new()
		body.name = contact.name
		var points := PackedVector2Array()
		for p in contact.points: points.append(Vector2(p[0],p[1]))
		var start := 0
		for i in range(1,points.size()+1):
			if i < points.size() and points[i].y == points[start].y: continue
			var shape := SegmentShape2D.new()
			shape.a = points[start]
			shape.b = Vector2(points[i-1].x+1,points[i-1].y)
			var collider := CollisionShape2D.new()
			collider.shape = shape
			collider.one_way_collision = true
			body.add_child(collider)
			start = i
		add_child(body)
		surfaces.append({"name":contact.name,"points":points})
		var overlay := Line2D.new()
		overlay.points = points
		overlay.width = 1
		overlay.default_color = Color.MAGENTA
		overlay.z_index = 10
		overlay.visible = false
		add_child(overlay)
	var walls := StaticBody2D.new()
	walls.name = "EdgeContainment"
	for x in [0,1600]:
		var wall := CollisionShape2D.new()
		var segment := SegmentShape2D.new()
		segment.a = Vector2(x,-60)
		segment.b = Vector2(x,480)
		wall.shape = segment
		walls.add_child(wall)
	add_child(walls)
	update_phase()
func animated(family: String, at: Vector2, size: Vector2i, depth: int) -> void:
	var atlas := AtlasTexture.new()
	atlas.atlas = load(ASSETS+family+".png")
	atlas.region = Rect2(Vector2.ZERO,Vector2(size))
	var sprite := Sprite2D.new()
	sprite.texture = atlas
	sprite.centered = false
	sprite.position = at
	sprite.z_index = depth
	add_child(sprite)
	animations.append(sprite)
func update_phase() -> void:
	var next := int(environment_tick/8)%8
	if next == phase: return
	phase = next
	for sprite in animations:
		var atlas := sprite.texture as AtlasTexture
		atlas.region.position.x = (phase%4)*atlas.region.size.x
		atlas.region.position.y = int(phase/4)*32 if atlas.atlas.resource_path.ends_with("plant1.png") else 0
func _physics_process(_delta: float) -> void:
	if not static_capture: environment_tick = Engine.get_physics_frames()
	update_phase()
func show_collision(enabled: bool) -> void:
	for child in get_children():
		if child is Line2D: child.visible = enabled
