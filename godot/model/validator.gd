extends RefCounted

const PASSAGE_EDGE_INSET := 32

static func validate(world: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var chunks_variant: Variant = world.get("chunks")
	if not chunks_variant is Array or not world.get("entry") is String or not world.get("exit") is String:
		errors.append("Malformed world descriptor")
		return errors
	var chunks: Array = chunks_variant
	var by_id := {}
	if world.get("viewport", []) != [960, 540]:
		errors.append("Unsupported viewport")
	if chunks.size() != 3:
		errors.append("Expedition must have three chunks")
	var expected_x := 0
	for chunk_variant in chunks:
		if not valid_chunk(chunk_variant):
			errors.append("Malformed chunk descriptor")
			continue
		var chunk: Dictionary = chunk_variant
		if by_id.has(chunk.id):
			errors.append("Duplicate chunk ID")
		by_id[chunk.id] = chunk
		if chunk.dimensions[0] < 960 or chunk.dimensions[1] < 540:
			errors.append("Chunk smaller than viewport")
		if chunk.origin != [expected_x, 0]:
			errors.append("Noncontiguous chunk")
		expected_x += int(chunk.dimensions[0])
		if int(chunk.passages.left.position[0]) != PASSAGE_EDGE_INSET or int(chunk.passages.right.position[0]) != int(chunk.dimensions[0]) - PASSAGE_EDGE_INSET:
			errors.append("Misaligned passage X edge")
		for point in [chunk.spawn, chunk.passages.left.position, chunk.passages.right.position]:
			if not safe_anchor(point, chunk):
				errors.append("Unsafe anchor in " + chunk.id)
		var corridor := Rect2(0, 438, chunk.dimensions[0], 42)
		for solid in chunk.collision:
			var r: Array = solid.rect
			if corridor.intersects(Rect2(r[0], r[1], r[2], r[3])):
				errors.append("Blocked bidirectional walking route")
		for marker in chunk.markers:
			if not route_reachable_marker(marker.position, chunk):
				errors.append("Unreachable marker in " + chunk.id)
	for chunk_variant in chunks:
		if not valid_chunk(chunk_variant):
			continue
		var chunk: Dictionary = chunk_variant
		for side in ["left", "right"]:
			var target: String = chunk.links[side]
			if target.is_empty():
				continue
			var opposite := "right" if side == "left" else "left"
			if not by_id.has(target):
				errors.append("Missing link target")
				continue
			var other: Dictionary = by_id[target]
			if other.links[opposite] != chunk.id or other.passages[opposite].type != chunk.passages[side].type:
				errors.append("Incompatible bidirectional link")
			var expected: int = int(chunk.origin[0]) + int(chunk.dimensions[0]) if side == "right" else int(other.origin[0]) + int(other.dimensions[0])
			var actual: int = int(other.origin[0]) if side == "right" else int(chunk.origin[0])
			if actual != expected or other.passages[opposite].position[1] != chunk.passages[side].position[1]:
				errors.append("Misaligned passage")
	if world.get("dimensions", []) != [expected_x, 600]:
		errors.append("World dimensions mismatch")
	var forward := reachable(world.entry, by_id)
	var backward := reachable(world.exit, by_id)
	if not forward.has(world.exit) or not backward.has(world.entry):
		errors.append("Entry/exit return route missing")
	for id in by_id:
		if not forward.has(id) or not backward.has(id):
			errors.append("Landmark graph disconnected")
	return errors

static func valid_chunk(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var chunk: Dictionary = value
	if not chunk.get("id") is String or not number_array(chunk.get("dimensions"), 2) or not number_array(chunk.get("origin"), 2) or not number_array(chunk.get("spawn"), 2):
		return false
	if not chunk.get("links") is Dictionary or not chunk.get("passages") is Dictionary or not chunk.get("collision") is Array or not chunk.get("markers") is Array:
		return false
	var links: Dictionary = chunk.links
	var passages: Dictionary = chunk.passages
	if not links.get("left") is String or not links.get("right") is String or not valid_passage(passages.get("left")) or not valid_passage(passages.get("right")):
		return false
	for solid in chunk.collision:
		if not solid is Dictionary or not number_array(solid.get("rect"), 4):
			return false
	for marker in chunk.markers:
		if not marker is Dictionary or not number_array(marker.get("position"), 2):
			return false
	return true

static func valid_passage(value: Variant) -> bool:
	return value is Dictionary and value.get("type") is String and number_array(value.get("position"), 2)

static func number_array(value: Variant, size: int) -> bool:
	if not value is Array or value.size() != size:
		return false
	for item in value:
		if not (item is int or item is float) or not is_finite(float(item)):
			return false
	return true

# Surface markers must be on the corridor proven above; platforms are decorative.
static func route_reachable_marker(point: Array, chunk: Dictionary) -> bool:
	return safe_anchor(point, chunk) and int(point[1]) == 458

static func safe_anchor(point: Array, chunk: Dictionary) -> bool:
	var body := Rect2(float(point[0]) - 12, float(point[1]) - 20, 24, 40)
	if body.position.x < 0 or body.end.x > chunk.dimensions[0] or body.position.y < 0 or body.end.y > chunk.dimensions[1]:
		return false
	var supported := false
	for solid in chunk.collision:
		var r: Array = solid.rect
		var rect := Rect2(r[0], r[1], r[2], r[3])
		if body.intersects(rect):
			return false
		if absf(rect.position.y - body.end.y) <= 4 and rect.position.x <= body.position.x and rect.end.x >= body.end.x:
			supported = true
	# Every authored route has a continuous floor and all platforms are above the walk corridor.
	var floor_found := false
	for solid in chunk.collision:
		var r: Array = solid.rect
		if r == [0, 480, chunk.dimensions[0], 120]:
			floor_found = true
	return supported and floor_found

static func reachable(start: String, chunks: Dictionary) -> Array:
	var visited := []
	var queue := [start]
	while not queue.is_empty():
		var id: String = queue.pop_front()
		if visited.has(id) or not chunks.has(id):
			continue
		visited.append(id)
		for target in chunks[id].links.values():
			if not str(target).is_empty():
				queue.append(target)
	return visited
