extends Node2D

const ROOT := "res://assets/vendor-runtime/frontier-bundle/east-road/"
const FEN := Vector2(10304, -160)
const QUAY := Vector2(12224, -126)
const KEEP := Vector2(14080, -126)
# Keep authored coordinates local to the three coastal canvases.
const START := 4480.0
const END := 10624.0
const INSERT_WIDTH := 5888.0
const SHIFT := START - 9728.0
const JOIN := 9728.0
const Ctx = preload("res://campaign/onslaught/ctx.gd")
# Native-pixel positions inside fen.png, quay.png and keep.png (ripple z is its width).
const FEN_WATER := [Vector3(236, 603, 8), Vector3(318, 605, 6), Vector3(402, 603, 7), Vector3(470, 606, 5)]
const QUAY_WATER := [
	Vector3(180, 566, 10), Vector3(300, 572, 8), Vector3(420, 568, 12), Vector3(560, 575, 9),
	Vector3(700, 568, 10), Vector3(860, 572, 8), Vector3(1000, 567, 11), Vector3(1140, 574, 9),
	Vector3(250, 596, 14), Vector3(480, 604, 12), Vector3(760, 598, 16), Vector3(1060, 606, 12),
	Vector3(620, 624, 18), Vector3(940, 628, 14), Vector3(1220, 590, 10),
]
const QUAY_FLAMES := [Vector2(648, 392), Vector2(1008, 432)]
const KEEP_FLAMES := [
	Vector2(47, 232), Vector2(207, 327), Vector2(624, 72), Vector2(653, 172), Vector2(550, 276),
	Vector2(601, 276), Vector2(624, 358), Vector2(909, 105), Vector2(977, 326), Vector2(1105, 135),
	Vector2(1203, 458),
]
var lanterns: Array[Vector2] = []
var elapsed := 0.0


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	var spans: Array = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "road.json")).heights
	_art("ash-crossing", Vector2(JOIN, -160), -60)
	_art("tide-crossing", Vector2(11584, -160), -60)
	_art("root", Vector2(11584, -160), -38)
	_art("wall", Vector2(12084, -126), -38)
	_art("ash-tree", FEN - Vector2(104, 0), -40)
	_art("bank", FEN + Vector2(-160, 460), -38)
	_art("fen", FEN, -36)
	_art("quay", QUAY, -36)
	_art("keep-crossing", Vector2(13504, -126), -60)
	_art("keep", KEEP, -36)
	_bridge("customs", Vector2(13504, 220), spans[2])
	_bridge("ash", Vector2(JOIN, 328), spans[0])
	_art("vault", Vector2(15360, -126), -36)
	_bridge("vault-walk", Vector2(15232, 329), spans[3])
	_bridge("tide", Vector2(11584, 243), spans[1])

	# Top edges of the moss bank, shallows, thorn hollow, rail walks and ladder landing.
	_trace(FEN, [0,532, 128,530, 207,532, 341,530, 351,535])
	_trace(FEN, [193,599, 480,599, 513,598])
	_trace(FEN, [480,568, 513,562, 560,565])
	_trace(FEN, [576,470, 684,468, 704,475])
	_trace(FEN, [480,466, 576,466])
	_trace(FEN, [448,346, 495,345, 540,314, 576,314])
	_trace(FEN, [608,378, 640,378])
	_trace(FEN, [699,531, 798,531, 940,595, 996,595, 1088,563, 1179,563, 1238,595, 1280,563])
	_trace(FEN, [800,442, 832,442])
	_trace(FEN, [864,378, 911,371, 992,372])
	_trace(FEN, [896,475, 960,466, 1056,471])
	_trace(FEN, [1152,410, 1216,402, 1280,403])
	_ladder(FEN + Vector2(1168, 408), 156)

	# Wharf, viaduct, loading dock, broken gangway and both rope ladders.
	_trace(QUAY, [0,343, 32,314, 96,314, 148,346, 226,346])
	_trace(QUAY, [0,473, 64,472, 158,482, 192,474, 320,410, 512,410, 640,474, 676,477, 715,474, 828,474, 891,507])
	_trace(QUAY, [286,284, 326,282, 535,282, 546,286])
	_trace(QUAY, [957,516, 1024,510, 1056,475, 1248,475])
	_trace(QUAY, [1120,346, 1280,346])
	for x in [1168, 1264]:
		_ladder(QUAY + Vector2(x, 346), 131)
	_trace(KEEP, [0,416, 352,416, 416,352, 544,352, 640,448, 896,448, 960,384, 1056,384, 1120,448, 1152,455])
	_trace(KEEP, [288,128, 544,128])
	_trace(KEEP, [544,160, 640,160])
	_trace(KEEP, [736,192, 992,192, 1024,224, 1280,224])
	_trace(KEEP, [640,352, 704,352])
	_trace(KEEP, [704,320, 768,320])
	_trace(KEEP, [640,256, 704,256])
	_trace(KEEP, [704,96, 768,96])
	_trace(KEEP, [1184,320, 1280,320])


func _art(id: String, at: Vector2, depth: int) -> void:
	var s := Sprite2D.new()
	s.texture = load(ROOT + id + ".png")
	s.centered = false
	s.position = at
	s.z_index = depth
	add_child(s)


func _bridge(id: String, at: Vector2, heights: Array) -> void:
	var origin := at - Vector2(0, 104)
	_art(id, origin, -1)
	for x in range(137, heights.size() * 8 - 12, 336):
		lanterns.append(origin + Vector2(x - 11, heights[x / 8] - 84))
	var path := []
	for i in heights.size():
		path.append(i * 8)
		path.append(heights[i])
	path.append(heights.size() * 8)
	path.append(heights.back())
	_trace(origin, path)


func _trace(origin: Vector2, points: Array) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 2
	body.position = origin
	add_child(body)
	for i in range(2, points.size(), 2):
		var segment := SegmentShape2D.new()
		segment.a = Vector2(points[i-2], points[i-1])
		segment.b = Vector2(points[i], points[i+1])
		var shape := CollisionShape2D.new()
		shape.shape = segment
		shape.one_way_collision = true
		shape.one_way_collision_margin = 2
		body.add_child(shape)


func _ladder(at: Vector2, length: int) -> void:
	var ladder := Marker2D.new()
	ladder.position = at
	ladder.set_meta("length", float(length))
	ladder.add_to_group("campaign_ladders")
	add_child(ladder)


static func bounds_at(x: float, width: float) -> Rect2:
	var enter := smoothstep(START, FEN.x + SHIFT, x)
	var leave := smoothstep(KEEP.x + SHIFT + 1280, END, x)
	var top := lerpf(-36, FEN.y, enter) + 34 * smoothstep(FEN.x + SHIFT + 1280, QUAY.x + SHIFT, x)
	return Rect2(0, lerpf(top, 60, leave), width, 540 + 100 * (enter - leave))


func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()


func _draw() -> void:
	var glow: Texture2D = Ctx.assets.bullet_tex.glow
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	view = view.grow(64)
	view.position -= global_position
	for area in [[FEN, FEN_WATER, []], [QUAY, QUAY_WATER, QUAY_FLAMES], [KEEP, [], KEEP_FLAMES]]:
		var origin: Vector2 = area[0]
		if not view.intersects(Rect2(origin, Vector2(1280, 640))):
			continue
		for r in area[1]:
			var seed: float = r.x * 0.37 + r.y
			var pulse := 0.5 + 0.5 * sin(elapsed * 1.3 + seed)
			var drift := roundf(sin(elapsed * 0.7 + seed) * 3)
			var length: float = r.z * (0.6 + 0.4 * pulse)
			draw_rect(Rect2(origin + Vector2(r.x + drift - length * 0.5, r.y), Vector2(roundf(length), 1)), Color(0.72, 0.9, 0.92, 0.1 + 0.16 * pulse))
		for f in area[2]:
			var at: Vector2 = origin + f
			var flick := 0.5 + 0.3 * sin(elapsed * 9 + f.x) + 0.2 * sin(elapsed * 23 + f.y)
			draw_texture_rect(glow, Rect2(at - Vector2(22, 22), Vector2(44, 44)), false, Color(1, 0.62, 0.25, 0.16 + 0.08 * flick))
			draw_rect(Rect2(at + Vector2(0, -1 - roundf(flick)), Vector2(1, 1 + roundf(flick))), Color(1, 0.9, 0.55, 0.55 + 0.3 * flick))
			for i in 2:
				var t := fmod(elapsed * 0.45 + f.x * 0.013 + i * 0.5, 1.0)
				var spark := at + Vector2(roundf(sin(t * 9 + f.y + i * 2) * 2), roundf(-4 - t * 20))
				draw_rect(Rect2(spark, Vector2(1, 1)), Color(1, 0.7, 0.3, 0.7 * (1 - t)))
	for center in lanterns:
		var alpha := 0.52 + 0.06 * sin(elapsed * 4 + center.x) + 0.035 * sin(elapsed * 7)
		draw_texture_rect(glow, Rect2(center - Vector2(56, 56), Vector2(112, 112)), false, Color(1, 0.6, 0.22, alpha))
