extends RefCounted
# This identity is deliberately unrelated to the frozen room-graph save family.
const SCHEMA_VERSION := "continuous-descriptor-v1"
const GENERATOR_VERSION := "continuous-geography-v1"
const SAVE_VERSION := "continuous-mutations-v1"
const CHUNK_WIDTH := 2048
const CHUNK_HEIGHT := 1024
static func normalize_seed(value: String) -> String:
	var normalized := value.strip_edges().to_lower()
	return normalized if not normalized.is_empty() else "cruel-world"
static func canonical(world: Dictionary) -> String:
	return JSON.stringify(world, "", true, true)
static func hash(world: Dictionary) -> String:
	var payload := world.duplicate(true)
	payload.erase("canonical_hash")
	return canonical(payload).sha256_text()
static func chunk_id(column: int, row: int) -> String:
	return "continuous-v1:%02d:%02d" % [column, row]
static func chunk_at(world: Dictionary, point: Vector2) -> String:
	return chunk_id(clampi(int(floor(point.x / CHUNK_WIDTH)), 0, int(world.world_bounds[2]/CHUNK_WIDTH)-1), clampi(int(floor(point.y / CHUNK_HEIGHT)), 0, int(world.world_bounds[3]/CHUNK_HEIGHT)-1))
static func chunk_by_id(world: Dictionary, id: String) -> Dictionary:
	for chunk in world.chunks:
		if chunk.id == id: return chunk
	return {}
static func surface_height(world: Dictionary, x: float) -> float:
	var profile: Array = world.surface_profile
	for index in range(1, profile.size()):
		if x <= profile[index][0]:
			var a: Array = profile[index - 1]
			var b: Array = profile[index]
			return lerpf(float(a[1]), float(b[1]), clampf((x-a[0]) / float(b[0]-a[0]), 0.0, 1.0))
	return float(profile[-1][1])

static func seal(value: Variant) -> void:
	if value is Dictionary:
		for child in value.values(): seal(child)
		value.make_read_only()
	elif value is Array:
		for child in value: seal(child)
		value.make_read_only()
