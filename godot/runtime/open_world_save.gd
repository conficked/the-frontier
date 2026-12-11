extends RefCounted
const Descriptor = preload("res://model/open_world_descriptor.gd")
const Generator = preload("res://model/open_world_generator.gd")
const Catalog = preload("res://model/world_catalog.gd")
const Mutations = preload("res://model/world_mutations.gd")
const Encounters = preload("res://runtime/world_encounters.gd")
const Store = preload("res://model/save_store.gd")
const Camp = preload("res://runtime/camp_view.gd")
const PATH := "user://open_world_expedition.json"
const VERSION := "continuous-save-v2"
const FAMILY := "continuous-open-world"
const MAX_BYTES := 131072
const KEYS := ["save_schema_version","family","descriptor_schema_version","generator_version","catalog_version","seed","descriptor_hash","location","player_position","active_chunk_id","bound_rest","last_field_position","mutations","ecology","camp_counters","discoveries"]

static func snapshot(runtime: Node2D) -> Dictionary:
	var world: Dictionary = runtime.descriptor
	var discovered := {}
	for id in runtime.discoveries: discovered[id]=runtime.discoveries[id]
	var field: Vector2 = runtime.field_position if runtime.in_camp else runtime.player.position
	return {"save_schema_version":VERSION,"family":FAMILY,"descriptor_schema_version":Descriptor.SCHEMA_VERSION,"generator_version":world.generator_version,"catalog_version":world.catalog_version,"seed":world.seed,"descriptor_hash":world.canonical_hash,"location":"camp" if runtime.in_camp else "field","player_position":[runtime.player.position.x,runtime.player.position.y],"active_chunk_id":Descriptor.chunk_at(world,field),"bound_rest":runtime.bound_rest.duplicate(true),"last_field_position":[field.x,field.y],"mutations":runtime.mutation_overlay.duplicate(true),"ecology":runtime.encounters.snapshot(),"camp_counters":runtime.camp_counters.duplicate(true),"discoveries":discovered}

# Bound the complete tree before invoking semantic validators; reject shared containers
# as well as cycles in programmatic callers. JSON disk records cannot contain aliases.
static func tree(value: Variant, seen: Array, depth: int = 0) -> bool:
	if depth>8: return false
	if value is Dictionary or value is Array:
		for prior in seen:
			if is_same(prior,value): return false
		seen.append(value)
		if value.size()>256: return false
		if value is Dictionary:
			for key in value:
				if not key is String or key.length()>128 or not tree(value[key],seen,depth+1): return false
		else:
			for child in value:
				if not tree(child,seen,depth+1): return false
		return true
	if value is String: return value.length()<=256
	if value is bool: return true
	return (value is int or value is float) and is_finite(float(value)) and absf(value)<=1000000000

static func safe_position(value: Variant, world: Dictionary, mutations: Dictionary) -> bool:
	if not Store.pair(value): return false
	var point := Vector2(value[0],value[1])
	var bounds: Array = world.world_bounds
	if point.x<bounds[0]+16 or point.x>bounds[0]+bounds[2]-16 or point.y<bounds[1]+64 or point.y>bounds[1]+bounds[3]: return false
	if Descriptor.chunk_by_id(world,Descriptor.chunk_at(world,point)).is_empty(): return false
	var body := PackedVector2Array([point+Vector2(-16,-64),point+Vector2(16,-64),point+Vector2(16,-0.01),point+Vector2(-16,-0.01)])
	for chunk in world.chunks:
		for solid in chunk.collision:
			if solid.id==Mutations.EARTH_ID and mutations.records.has(solid.id): continue
			if solid.one_way: continue
			var polygon := PackedVector2Array()
			for vertex in solid.polygon: polygon.append(Vector2(vertex[0],vertex[1]))
			for overlap in Geometry2D.intersect_polygons(body,polygon):
				if absf(Generator.polygon_area(overlap))>0.1: return false
	for link in world.links:
		if mutations.records.has(link.id): continue
		var r: Array = link.gate
		if Rect2(point-Vector2(16,64),Vector2(32,63.99)).intersects(Rect2(r[0],r[1],r[2],r[3])): return false
	return true

static func validate(data: Variant) -> Dictionary:
	if not tree(data,[]): return {"reason":"invalid-tree"}
	if not data is Dictionary: return {"reason":"invalid-record"}
	if not data.get("family") is String or data.family!=FAMILY: return {"reason":"legacy-or-foreign-save"}
	if data.get("save_schema_version") is String and data.save_schema_version!=VERSION: return {"reason":"incompatible-save_schema_version"}
	if data.size()!=KEYS.size() or not data.has_all(KEYS): return {"reason":"unknown-or-missing-fields"}
	for identity in [["save_schema_version",VERSION],["descriptor_schema_version",Descriptor.SCHEMA_VERSION],["generator_version",Descriptor.GENERATOR_VERSION],["catalog_version",Catalog.VERSION]]:
		if not data[identity[0]] is String or data[identity[0]]!=identity[1]: return {"reason":"incompatible-"+identity[0]}
	if not data.seed is String or data.seed!=Descriptor.normalize_seed(data.seed): return {"reason":"invalid-seed"}
	var world := Generator.generate(data.seed)
	if not data.descriptor_hash is String or data.descriptor_hash!=world.canonical_hash: return {"reason":"descriptor-hash-mismatch"}
	if not data.mutations is Dictionary or data.mutations.size()!=7 or not data.mutations.has_all(["schema_version","family","seed","generator_version","catalog_version","descriptor_hash","records"]): return {"reason":"invalid-mutations"}
	for key in ["schema_version","family","seed","generator_version","catalog_version","descriptor_hash"]:
		if not data.mutations[key] is String: return {"reason":"invalid-mutations"}
	if not Mutations.validate(data.mutations,world).is_empty(): return {"reason":"invalid-mutations"}
	if not data.discoveries is Dictionary or data.discoveries.size()>world.markers.size(): return {"reason":"invalid-discoveries"}
	for id in data.discoveries:
		var known := false
		for marker in world.markers:
			if id==marker.id and marker.kind=="cave-landmark": known=true
		if not known or not data.discoveries[id] is bool or data.discoveries[id]!=true: return {"reason":"invalid-discoveries"}
	if not data.location is String or data.location not in ["field","camp"]: return {"reason":"invalid-location"}
	if not safe_position(data.last_field_position,world,data.mutations): return {"reason":"invalid-field-return"}
	if not Store.pair(data.player_position): return {"reason":"invalid-player-position"}
	var field: Array = data.player_position if data.location=="field" and data.player_position is Array else data.last_field_position
	if not data.active_chunk_id is String or data.active_chunk_id!=Descriptor.chunk_at(world,Vector2(field[0],field[1])): return {"reason":"invalid-active-chunk"}
	if data.location=="field":
		if not safe_position(data.player_position,world,data.mutations): return {"reason":"invalid-player-position"}
	elif not Store.pair(data.player_position) or not Store.number(data.player_position[0],-4096+16,-4096+Camp.WIDTH-16) or not Store.number(data.player_position[1],64,Camp.FLOOR_Y): return {"reason":"invalid-camp-position"}
	var rest: Variant = data.bound_rest
	if not rest is Dictionary or rest.size()!=3 or not rest.has_all(["location","id","position"]): return {"reason":"invalid-rest-binding"}
	if not rest.location is String or not rest.id is String or not Store.pair(rest.position): return {"reason":"invalid-rest-binding"}
	var expected := {"location":"field","id":"continuous-v1:field-stone","position":world.entry.position}
	if rest.location=="camp": expected={"location":"camp","id":"camp_hearth","position":[-4096+Camp.HEARTH_APPROACH.x,Camp.HEARTH_APPROACH.y]}
	# JSON returns floats while the descriptor stores integers; compare numerically.
	if rest.location!=expected.location or rest.id!=expected.id or Vector2(rest.position[0],rest.position[1])!=Vector2(expected.position[0],expected.position[1]): return {"reason":"invalid-rest-binding"}
	if not data.camp_counters is Dictionary or data.camp_counters.size()!=2 or not data.camp_counters.has_all(["visits","rests"]): return {"reason":"invalid-camp-counters"}
	for count in data.camp_counters.values():
		if not Store.integer(count,0,100000000): return {"reason":"invalid-camp-counters"}
	if not data.ecology is Dictionary or not data.ecology.get("descriptor_hash") is String: return {"reason":"invalid-ecology"}
	var ecology := Encounters.new()
	ecology.setup(world)
	var valid: bool = ecology.validate(data.ecology)
	ecology.free()
	if not valid: return {"reason":"invalid-ecology"}
	return {"reason":"","data":data.duplicate(true),"world":world}

# Godot's JSON parser does not round-trip every double exactly, which breaks
# next-tick ecology equivalence. Floats cross the file boundary as raw IEEE-754 hex.
const FLOAT_TAG := "f64:"
const STRING_TAG := "s64:"
static func encode(value: Variant) -> Variant:
	if value is Dictionary:
		var out := {}
		for key in value: out[key]=encode(value[key])
		return out
	if value is Array:
		var out := []
		for child in value: out.append(encode(child))
		return out
	if value is String and (value.begins_with(FLOAT_TAG) or value.begins_with(STRING_TAG)): return STRING_TAG+value
	if value is float:
		var bytes := PackedByteArray()
		bytes.resize(8)
		bytes.encode_double(0,value)
		return FLOAT_TAG+bytes.hex_encode()
	return value

static func decode(value: Variant, depth: int = 0) -> Variant:
	if depth>8: return null
	if value is Dictionary:
		var out := {}
		for key in value: out[key]=decode(value[key],depth+1)
		return out
	if value is Array:
		var out := []
		for child in value: out.append(decode(child,depth+1))
		return out
	if value is String and value.begins_with(STRING_TAG): return value.substr(STRING_TAG.length())
	if value is String and value.begins_with(FLOAT_TAG):
		var digits: String = value.substr(FLOAT_TAG.length())
		if digits.length()!=16 or not digits.is_valid_hex_number(): return null
		return digits.hex_decode().decode_double(0)
	return value

static func read_candidate(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {"reason":"missing"}
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null: return {"reason":"read-error"}
	if file.get_length()>MAX_BYTES: return {"reason":"oversized-file"}
	var json := JSON.new()
	if json.parse(file.get_as_text())!=OK: return {"reason":"invalid-json"}
	return validate(decode(json.data))

static func read(path: String = PATH) -> Dictionary:
	var primary := read_candidate(path)
	if primary.reason=="":
		primary["source"]="primary"
		return primary
	var backup := read_candidate(Store.backup_path(path))
	if backup.reason=="":
		backup["source"]="backup"
		backup["primary_reason"]=primary.reason
		return backup
	return {"reason":primary.reason,"backup_reason":backup.reason}

static func write(runtime: Node2D, path: String = PATH) -> Dictionary:
	var data := snapshot(runtime)
	var checked := validate(data)
	if checked.reason!="": return checked
	# Preserve rejected files for inspection, including an otherwise valid backup.
	for candidate in [path,Store.backup_path(path)]:
		var existing := read_candidate(candidate)
		if existing.reason not in ["","missing"]: return {"reason":"retained-rejected-file","detail":existing.reason}
	var encoded: Variant = encode(data)
	if JSON.stringify(encoded,"",true,true).to_utf8_buffer().size()>MAX_BYTES: return {"reason":"oversized-file"}
	var result := Store.write_physical(encoded,path,FileAccess.file_exists(path),true)
	return {"reason":"" if result==OK else "write-error","error":result}
