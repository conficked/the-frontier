extends Node2D

const Region = preload("res://campaign/runtime/authored_region_module.gd")
const Deepwood = preload("res://campaign/runtime/authored_set7_module.gd")
const ASSETS := "res://assets/vendor-runtime/frontier-bundle/"
const CONNECTOR_WIDTH := 256
const SCENERY_DEPTH := [480, 480, 384, 640, 640, 640]
const DUSK_BOUNDS := Rect2(-1280, -60, 1280, 540)
const REGIONS := [
	{"offset": Vector2(256, 42), "entry": 256, "exit": 328, "checkpoint": Vector2(20, 216),
		"patrols": [["Skeleton", Vector2(145, 381), Vector2(103, 303)], ["Armored Skeleton", Vector2(365, 314), Vector2(323, 498)]]},
	{"offset": Vector2(1152, 138), "entry": 328, "exit": 298, "checkpoint": Vector2(48, 157),
		"patrols": [["Skeleton", Vector2(240, 223), Vector2(167, 367)], ["Armored Skeleton", Vector2(430, 188), Vector2(397, 471)]]},
	{"offset": Vector2(2048, 108), "entry": 298, "exit": 395, "checkpoint": Vector2(24, 185),
		"patrols": [["Skeleton", Vector2(503, 154), Vector2(387, 568)], ["Greatsword Skeleton", Vector2(1065, 284), Vector2(982, 1160)]]},
	{"offset": Vector2(3584, -190), "entry": 396, "exit": 286, "checkpoint": Vector2(32, 573),
		"patrols": [["Skeleton", Vector2(271, 538), Vector2(212, 434)], ["Armored Skeleton", Vector2(764, 442), Vector2(712, 810)]]},
	{"offset": Vector2(5120, 62), "entry": 285, "exit": 350, "checkpoint": Vector2(48, 195),
		"patrols": [["Elite Orc", Vector2(551, 221), Vector2(524, 624)]]},
]
const SEAMS := [
	["authored-set2/12-Platform.png", Rect2(832, 277, 160, 136), 8],
	["authored-set3/05-decoratives_1.png", Rect2(160, 383, 160, 35), 1],
	["authored-set4/05-decoratives3.png", Rect2(96, 222, 224, 15), 2],
	["authored-set5/08-main_platform-.png", Rect2(964, 287, 64, 105), 0],
	["authored-set6/15-platform2.png", Rect2(1089, 381, 153, 53), 0],
]
const FINAL_SITE := Vector2(745, 287)

const EastRoad = preload("res://campaign/onslaught/east_road.gd")
var east_road := false
var valid := false
var final_site := Vector2.ZERO
var areas: Array[Node2D] = []
var view_bounds: Array[Rect2] = []
var titles: Array[String] = []

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	for index in REGIONS.size():
		var region: Dictionary = REGIONS[index]
		var area: Node2D
		var size_on_map: Vector2
		if index == 4:
			area = Deepwood.new()
			area.solid_collisions = true
			area.z_index = -32
			size_on_map = Vector2(Deepwood.CANVAS)
		else:
			area = Region.new()
			area.region = index + 3
		area.position = region.offset
		if east_road and index >= 1:
			area.position.x += EastRoad.INSERT_WIDTH
		add_child(area)
		if not area.valid:
			return
		if index != 4:
			size_on_map = Vector2(area.canvas)
			titles.append(area.manifest.title)
		else:
			titles.append("Deepwood")
		var bounds := Rect2(area.position, size_on_map)
		view_bounds.append(bounds)
		areas.append(area)
		if not east_road or index != 1:
			add_connector(index, bounds)
		add_scenery(Rect2(Vector2(bounds.position.x, -540), Vector2(bounds.size.x, 1700)), index + 3, index + 3, Vector2(bounds.position.y, bounds.position.y))
		add_dressing("rim-%d-top" % (index + 3), bounds.position - Vector2(0, 128))
		add_dressing("rim-%d-bottom" % (index + 3), Vector2(bounds.position.x, bounds.end.y))
	add_crystal_access()
	add_deepwood_contacts()
	if east_road:
		_animate_garrison(areas[2])
		var road := EastRoad.new()
		road.position = Vector2(EastRoad.SHIFT, 0) - position
		add_child(road)
	var edge := StaticBody2D.new()
	edge.name = "EasternBoundary"
	var wall := RectangleShape2D.new()
	wall.size = Vector2(16, Deepwood.CANVAS.y + 128)
	var barrier := CollisionShape2D.new()
	barrier.shape = wall
	barrier.position = Vector2(Deepwood.CANVAS.x + 8, Deepwood.CANVAS.y / 2.0)
	edge.add_child(barrier)
	areas.back().add_child(edge)
	final_site = to_global(view_bounds.back().position + FINAL_SITE)
	valid = true

func add_connector(index: int, east: Rect2) -> void:
	var west := DUSK_BOUNDS if index == 0 else view_bounds[index - 1]

	add_scenery(Rect2(Vector2(west.end.x,-540), Vector2(CONNECTOR_WIDTH,1700)), index + 2, index + 3, Vector2(0 if index == 0 else west.position.y, east.position.y))
	add_dressing("crossing-%d" % index, Vector2(west.end.x, -192))
	var west_height: float = 252 if index == 0 else REGIONS[index - 1].exit
	var east_height: float = REGIONS[index].entry
	var source: Array = SEAMS[index]
	var deck := StaticBody2D.new()
	deck.name = "Crossing%d" % index
	deck.collision_layer = 2
	add_child(deck)
	var crop: Rect2 = source[1]
	var deck_texture := load(ASSETS + source[0]) as Texture2D
	var source_image := deck_texture.get_image()
	for x in range(0, CONNECTOR_WIDTH, int(crop.size.x)):
		var count := mini(int(crop.size.x), CONNECTOR_WIDTH - x)
		var at := Vector2(west.end.x + x, roundf(lerpf(west_height, east_height, float(x) / CONNECTOR_WIDTH)) - source[2])
		var sprite := Sprite2D.new()
		sprite.texture = deck_texture
		sprite.centered = false
		sprite.region_enabled = true
		sprite.region_rect = Rect2(crop.position, Vector2(count, crop.size.y))
		sprite.position = at
		sprite.z_index = -2
		deck.add_child(sprite)
		for column in count:
			for row in 16:
				if source_image.get_pixel(int(crop.position.x) + column, int(crop.position.y) + row).a < 0.98:
					continue
				add_tread(deck, at + Vector2(column, row))
				break

func add_dressing(key: String, at: Vector2) -> void:
	var art := Sprite2D.new()
	art.name = key
	art.texture = load(ASSETS + "road-backdrops/" + key + ".png")
	art.centered = false
	art.position = at
	art.z_index = -4
	add_child(art)

func add_tread(body: StaticBody2D, point: Vector2) -> void:
	var shape := SegmentShape2D.new()
	shape.a = point
	shape.b = point + Vector2.RIGHT
	var collider := CollisionShape2D.new()
	collider.shape = shape
	collider.one_way_collision = true
	collider.one_way_collision_margin = 2
	body.add_child(collider)

func add_scenery(rect: Rect2, west: int, east: int, origins: Vector2) -> void:
	var backdrop := ColorRect.new()
	backdrop.position = rect.position
	backdrop.size = rect.size
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.z_index = -150
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://campaign/runtime/road_backdrop.gdshader")
	mat.set_shader_parameter("west", load(ASSETS + "road-backdrops/set%d.png" % west))
	mat.set_shader_parameter("east", load(ASSETS + "road-backdrops/set%d.png" % east))
	mat.set_shader_parameter("origins_y", origins)
	mat.set_shader_parameter("depth_start", Vector2(SCENERY_DEPTH[west - 2], SCENERY_DEPTH[east - 2]))
	mat.set_shader_parameter("draw_top", rect.position.y)
	mat.set_shader_parameter("draw_height", rect.size.y)
	mat.set_shader_parameter("panorama", west == east)
	backdrop.material = mat
	add_child(backdrop)

func add_crystal_access() -> void:
	var crystal := areas[3]
	var ladder := Sprite2D.new()
	ladder.name = "RoadworkLadder"
	ladder.texture = preload("res://assets/vendor-runtime/frontier-bundle/authored-set3/10-ladder.png")
	ladder.centered = false
	ladder.position = Vector2(815, 348)
	ladder.region_enabled = true
	ladder.region_rect = Rect2(37, 208, 22, 96)
	ladder.z_index = -1
	crystal.add_child(ladder)
	crystal.add_ladder(Vector2(826, 356), 440)

func add_deepwood_contacts() -> void:
	var deepwood: Node2D = areas.back()
	var ladder := Marker2D.new()
	ladder.position = Vector2(272, 192)
	ladder.set_meta("length", 96.0)
	ladder.add_to_group("campaign_ladders")
	deepwood.add_child(ladder)
	var ramp := StaticBody2D.new()
	ramp.name = "LowerBridgeApproach"
	ramp.collision_layer = 2
	deepwood.add_child(ramp)
	var art: Sprite2D = deepwood.layers[11]
	var source := art.texture.get_image()
	for x in range(262, 352):
		for y in range(282, 297):
			if source.get_pixel(x, y).a >= 0.98:
				add_tread(ramp, Vector2(x, y))
				break

func area_index_at(world_x: float) -> int:
	var local_x := world_x - global_position.x
	for index in view_bounds.size():
		if local_x < view_bounds[index].end.x:
			return index
	return view_bounds.size() - 1

func _animate_garrison(area: Node2D) -> void:
	var path := ASSETS + "winter-motion/"
	var motion: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path + "motion.json"))
	for record in motion.records:
		var layer: Sprite2D = area.layers[int(record.layer)]
		layer.texture = load(path + str(int(record.layer)) + ".png")
		var sheet: Texture2D = load(path + record.name + ".png")
		var frames := SpriteFrames.new()
		frames.set_animation_speed("default", 6.0 if record.name.begins_with("grass") else 10.0)
		var size := sheet.get_size() / Vector2(4, 2)
		for i in 6:
			var cell := AtlasTexture.new()
			cell.atlas = sheet
			cell.region = Rect2(Vector2(i % 4, i / 4) * size, size)
			frames.add_frame("default", cell)
		for pos in record.positions:
			var sprite := AnimatedSprite2D.new()
			sprite.centered = false
			sprite.position = Vector2(pos[0], pos[1])
			sprite.sprite_frames = frames
			layer.add_child(sprite)
			sprite.play()
			sprite.frame = int(pos[0] / 64) % 6


func region_title_at(world_x: float) -> String:
	return titles[area_index_at(world_x)]

func world_right() -> float:
	return global_position.x + view_bounds.back().end.x

func checkpoint_at(world_x: float) -> Vector2:
	var index := area_index_at(world_x)
	if world_x < global_position.x + view_bounds[index].position.x + 16:
		index -= 1
	if index < 0:
		return to_global(Vector2(-40, 251))
	return to_global(view_bounds[index].position + REGIONS[index].checkpoint)

func fall_limit_at(world_x: float) -> float:
	if east_road and world_x >= EastRoad.START and world_x < EastRoad.END:
		return EastRoad.bounds_at(world_x, world_right()).end.y + 48.0
	var index := area_index_at(world_x)
	var bounds := view_bounds[index]
	if world_x < global_position.x + bounds.position.x:
		var west := DUSK_BOUNDS if index == 0 else view_bounds[index - 1]
		return global_position.y + maxf(west.end.y, bounds.end.y) + 56
	return global_position.y + bounds.end.y + 56

func camera_bounds_at(world_x: float) -> Rect2:
	if east_road and world_x >= EastRoad.START and world_x < EastRoad.END:
		return EastRoad.bounds_at(world_x, world_right())
	var index := area_index_at(world_x)
	var bounds := view_bounds[index]
	var local_x := world_x - global_position.x
	var middle := bounds.get_center().y
	var half_height := maxf(270, bounds.size.y / 2)
	if local_x < bounds.position.x:
		var west := DUSK_BOUNDS if index == 0 else view_bounds[index - 1]
		var fraction := inverse_lerp(west.end.x, bounds.position.x, local_x)
		middle = lerpf(west.get_center().y, middle, fraction)
		half_height = lerpf(maxf(270, west.size.y / 2), half_height, fraction)
	return Rect2(Vector2(0, global_position.y + middle - half_height), Vector2(world_right(), half_height * 2))

func encounter_sites() -> Array[Dictionary]:
	var sites: Array[Dictionary] = []
	for region in REGIONS:
		var origin := to_global(region.offset)
		for patrol in region.patrols:
			var landing: bool = region == REGIONS.front() and patrol[0] == "Skeleton"
			sites.append({"actor": "Armored Skeleton" if landing else patrol[0], "position": origin + patrol[1], "bounds": patrol[2] + Vector2.ONE * origin.x, "landing_guard": landing})
	var perch: Vector2 = to_global(REGIONS[1].offset)
	sites.append({"actor": "Skeleton Archer", "position": perch + Vector2(541, 188), "bounds": Vector2(503, 582) + Vector2.ONE * perch.x})
	return sites
