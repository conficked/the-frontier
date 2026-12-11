extends RefCounted
const ROOT := "res://assets/vendor-runtime/zerie/"
const LARGE_SHEETS := ["Goblin", "Flying Eye", "Cairn Skeleton"]
const VISUAL_SCALE := 2.5
static var anchors := {}

static func source_path(actor: String, action: String) -> String:
	var strip := actor + "/" + actor + "_" + action + ".png"
	if actor in LARGE_SHEETS:
		return "res://assets/vendor-runtime/watch-quarries/" + strip
	var original := ROOT + strip
	if ResourceLoader.exists(original):
		return original
	return "res://assets/vendor-runtime/relief-crews/" + strip

static func sheet_frames(actor: String, action: String) -> Array[Texture2D]:
	var texture := load(source_path(actor, action)) as Texture2D
	assert(texture != null, "Missing licensed actor sheet")
	var cell := texture.get_height()
	assert(cell > 0 and texture.get_width() % cell == 0)
	var result: Array[Texture2D] = []
	for x in range(0, texture.get_width(), cell):
		var frame := AtlasTexture.new()
		frame.atlas = texture
		frame.region = Rect2(x, 0, cell, cell)
		result.append(frame)
	return result

static func sequences(actor: String, actions: Dictionary, counts: Dictionary) -> Dictionary:
	var result := {}
	for state in counts:
		var source := sheet_frames(actor, actions[state])
		var sequence: Array[Texture2D] = []
		for i in range(counts[state]):
			# Python round uses ties to even.
			var sample: float = float(i * (source.size() - 1)) / maxi(1, counts[state] - 1)
			var lower := floori(sample)
			var index := lower if sample - lower == 0.5 and lower % 2 == 0 else roundi(sample)
			sequence.append(source[index])
		result[state] = sequence
	return result

static func standing_anchor(actor: String) -> Rect2i:
	if not anchors.has(actor):
		var bounds := Rect2i()
		for frame in sheet_frames(actor, "Idle"):
			# Measure after nearest scaling, matching Python's 250px opaque union.
			var image := frame.get_image()
			var opaque := scaled_opaque_rect(image, roundi(image.get_height() * VISUAL_SCALE))
			bounds = opaque if bounds.size == Vector2i.ZERO else bounds.merge(opaque)
		anchors[actor] = bounds
	return anchors[actor]

static func sprite_offset(actor: String, flipped: bool) -> Vector2:
	var anchor := standing_anchor(actor)
	var center_x := anchor.position.x + anchor.size.x / 2
	var extent := 375 if actor in LARGE_SHEETS else 250
	if flipped: center_x = extent - center_x
	return Vector2(extent * 0.5 - center_x, extent * 0.5 - anchor.end.y)

static func scaled_opaque_rect(image: Image, size: int) -> Rect2i:
	# pygame.transform.scale samples floor(destination * source / destination_size).
	# Godot nearest resize rounds differently at fractional 2.5x scale.
	var source := image.get_used_rect()
	var left := ceili(float(source.position.x * size) / image.get_width())
	var top := ceili(float(source.position.y * size) / image.get_height())
	var right := ceili(float(source.end.x * size) / image.get_width())
	var bottom := ceili(float(source.end.y * size) / image.get_height())
	return Rect2i(left,top,right-left,bottom-top)
