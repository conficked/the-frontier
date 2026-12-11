extends RefCounted
const Descriptor = preload("res://model/open_world_descriptor.gd")
const KINDS := ["claimed_reward","broken_blocker","opened_shortcut","defeated_boss","ecology","faction","terrain_delta"]
static func empty(world: Dictionary) -> Dictionary:
	return {"schema_version":Descriptor.SAVE_VERSION,"family":"continuous-open-world","seed":world.seed,"generator_version":world.generator_version,"catalog_version":world.catalog_version,"descriptor_hash":world.canonical_hash,"records":{}}
# The only excavatable earth segment is an authored 128px surface slab.
# Target geometry always comes from the sealed descriptor, never from save payloads.
const EARTH_ID := "surface:003"
static func earth(world: Dictionary) -> Dictionary:
	for chunk in world.chunks:
		for solid in chunk.terrain:
			if solid.id==EARTH_ID and solid.role=="earth" and solid.route=="surface" and not solid.one_way: return solid
	return {}
static func validate(overlay: Dictionary,world: Dictionary) -> Array:
	var keys := ["schema_version","family","seed","generator_version","catalog_version","descriptor_hash","records"]
	if overlay.size()!=7 or not overlay.has_all(keys): return ["malformed"]
	for key in keys.slice(0,6):
		if not overlay[key] is String: return ["malformed"]
	if overlay.schema_version!=Descriptor.SAVE_VERSION or overlay.family!="continuous-open-world" or overlay.seed!=world.seed or overlay.generator_version!=world.generator_version or overlay.catalog_version!=world.catalog_version or overlay.descriptor_hash!=world.canonical_hash: return ["incompatible"]
	if not overlay.records is Dictionary or overlay.records.size()>2: return ["malformed"]
	var seen := []
	for id in overlay.records:
		var mutation: Variant=overlay.records[id]
		if not id is String or not mutation is Dictionary or not mutation.get("kind") is String: return ["malformed"]
		for prior in seen:
			if is_same(prior,mutation): return ["alias"]
		seen.append(mutation)
		if id==world.links[0].id:
			if mutation.kind!="opened_shortcut": return ["target-kind"]
			if mutation.size()!=2 or not mutation.get("open") is bool or mutation.open!=true: return ["payload"]
		elif id==EARTH_ID and not earth(world).is_empty():
			if mutation.kind!="broken_blocker": return ["target-kind"]
			if mutation.size()!=2 or not mutation.get("broken") is bool or mutation.broken!=true: return ["payload"]
		else: return ["target"]
	return []
