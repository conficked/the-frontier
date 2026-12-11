extends RefCounted
const Authored = preload("res://content/regions/verdant_ruins.gd")
const Generator = preload("res://model/generator.gd")
const PATH = "user://forest_expedition.json"
const BACKUP_SUFFIX = ".bak"
const TEMP_SUFFIX = ".tmp"
const CAMP_WIDTH := 2200.0
const CAMP_HEARTH := [1294.0, 480.0]

static func snapshot(world: Dictionary, position: Vector2, active_id: String, claimed: Array) -> Dictionary:
	return {"seed": world.seed, "generator_version": world.generator_version, "player_position": [position.x, position.y], "active_id": active_id, "claimed_landmark_ids": claimed.duplicate()}

static func backup_path(path: String) -> String:
	return path + BACKUP_SUFFIX

static func temporary_path(path: String) -> String:
	return path + TEMP_SUFFIX

static func write(state: Dictionary, path: String = PATH) -> Error:
	return write_physical(state, path, FileAccess.file_exists(path) and not read_valid(path).is_empty())

static func write_physical(state: Dictionary, path: String, backup_primary: bool, full_precision: bool = false) -> Error:
	var temporary := temporary_path(path)
	remove_if_present(temporary)
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(state, "", true, full_precision))
	file.flush()
	var write_error := file.get_error()
	file = null
	if write_error != OK:
		return write_error
	if backup_primary:
		var backup_temporary := temporary_path(backup_path(path))
		var backup_error := DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(backup_temporary))
		if backup_error != OK:
			return backup_error
		backup_error = DirAccess.rename_absolute(ProjectSettings.globalize_path(backup_temporary), ProjectSettings.globalize_path(backup_path(path)))
		if backup_error != OK: return backup_error
	var replace_error := DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(path))
	if replace_error != OK:
		return replace_error
	return OK

static func read(path: String = PATH) -> Dictionary:
	var primary := read_valid(path)
	if not primary.is_empty():
		return primary
	return read_valid(backup_path(path))

static func read_valid(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	var parsed: Dictionary = json.data
	if parsed.get("generator_version", "") not in [Generator.VERSION,Authored.VERSION] or not parsed.get("seed") is String:
		return {}
	var position: Variant = parsed.get("player_position")
	if not position is Array or position.size() != 2:
		return {}
	for value in position:
		if not (value is float or value is int) or not is_finite(float(value)):
			return {}
	if not parsed.get("active_id") is String or not parsed.get("claimed_landmark_ids") is Array:
		return {}
	if not valid_state(parsed): return {}
	if parsed.generator_version == Authored.VERSION:
		var p: Dictionary = parsed.region_progress
		for key in ["checkpoint","wave","transition_ticks","spawn_ticks","spawned","score"]: p[key] = int(p[key])
		for i in range(p.clears.size()): p.clears[i] = int(p.clears[i])
	return parsed

static func reset(path: String = PATH) -> Error:
	for candidate in [path, backup_path(path), temporary_path(path), temporary_path(backup_path(path))]:
		var result := remove_if_present(candidate)
		if result != OK:
			return result
	return OK

static func remove_if_present(path: String) -> Error:
	if not FileAccess.file_exists(path):
		return OK
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

static func pair(value: Variant) -> bool:
	if not value is Array or value.size() != 2: return false
	for number in value:
		if not (number is int or number is float) or not is_finite(float(number)): return false
	return true

static func valid_state(data: Dictionary) -> bool:
	if not data.get("seed") is String or not data.get("active_id") is String or not data.get("claimed_landmark_ids") is Array or not pair(data.get("player_position")): return false
	if data.get("generator_version") == Authored.VERSION: return valid_authored(data)
	var world := Generator.generate(data.seed)
	var ids: Array = []
	var landmarks: Array = []
	for chunk in world.chunks:
		ids.append(chunk.id)
		for marker in chunk.markers:
			if marker.kind == "landmark": landmarks.append(marker.id)
	if not ids.has(data.active_id): return false
	for id in data.claimed_landmark_ids:
		if not id is String or not landmarks.has(id): return false
	if not data.has("schema_version"):
		return safe_field(data.player_position, world, data.active_id)
	if (data.schema_version != 2 and data.schema_version != 3) or data.get("location") not in ["field", "camp"]: return false
	if not pair(data.get("field_rest")) or not pair(data.get("last_field_position")): return false
	if not safe_field(data.last_field_position, world, data.active_id) or not safe_field(data.field_rest, world): return false
	var rest: Variant = data.get("bound_rest")
	if not rest is Dictionary or not pair(rest.get("position")) or not rest.get("id") is String: return false
	if rest.get("location") == "camp":
		if rest.id != "camp_hearth" or (data.schema_version == 3 and rest.position != CAMP_HEARTH): return false
	elif rest.get("location") == "field":
		if not safe_field(rest.position, world): return false
		if rest.id != "" and not landmarks.has(rest.id): return false
		if rest.id != "":
			var canonical := false
			for chunk in world.chunks:
				for marker in chunk.markers:
					if marker.id == rest.id and Vector2(rest.position[0],rest.position[1]) == Vector2(chunk.origin[0] + marker.position[0],480): canonical = true
			if not canonical or not data.claimed_landmark_ids.has(rest.id): return false
	else: return false
	if data.location == "field":
		if not safe_field(data.player_position, world, data.active_id): return false
	elif not pair(data.player_position) or data.player_position[0] < 14 or data.player_position[0] > CAMP_WIDTH - 14 or data.player_position[1] < 50 or data.player_position[1] > 480: return false
	var camp: Variant = data.get("camp_state")
	if not camp is Dictionary: return false
	for key in ["visits", "rests", "conversations"]:
		var count: Variant = camp.get(key)
		if not (count is float or count is int) or not is_finite(float(count)) or count < 0 or count != int(count): return false
	var enemies: Variant = data.get("enemy_state")
	if not enemies is Array or enemies.size() not in [0, 2]: return false
	for enemy in enemies:
		if not enemy is Dictionary or not pair(enemy.get("position")) or not pair(enemy.get("velocity")): return false
		if enemy.get("state") not in ["idle", "run", "walk", "attack", "hurt", "death"]: return false
		for key in ["health", "state_time", "dead_time", "attack_cooldown", "facing"]:
			var number: Variant = enemy.get(key)
			if not (number is float or number is int) or not is_finite(float(number)): return false
		if (enemy.health == 0) != (enemy.state == "death"): return false
		if enemy.health < 0 or enemy.health > 60 or enemy.health != int(enemy.health): return false
		if enemy.position[0] < 0 or enemy.position[0] > world.dimensions[0] or enemy.position[1] < 0 or enemy.position[1] > 600: return false
	return true

static func safe_field(p: Array, world: Dictionary, active_id: String = "") -> bool:
	if not pair(p) or p[0] < 14 or p[0] > world.dimensions[0] - 14 or p[1] < 50 or p[1] > (560 if world.has("region") else 480): return false
	var found := ""
	for chunk in world.chunks:
		if p[0] >= chunk.origin[0] and p[0] < chunk.origin[0] + chunk.dimensions[0]: found = chunk.id
		for solid in chunk.collision:
			var r: Array = solid.rect
			if Rect2(Vector2(p[0] - 16, p[1] - 64), Vector2(32, 64)).intersects(Rect2(chunk.origin[0] + r[0], r[1], r[2], r[3])): return false
	return active_id == "" or active_id == found

static func number(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= low and value <= high

static func integer(value: Variant, low: int, high: int) -> bool:
	return number(value,low,high) and value == int(value)

static func string_set(value: Variant, allowed: Array) -> bool:
	if not value is Array or value.size() > allowed.size(): return false
	var seen: Array = []
	for item in value:
		if not item is String or not allowed.has(item) or seen.has(item): return false
		seen.append(item)
	return true

static func valid_authored(data: Dictionary) -> bool:
	if data.get("schema_version") != 4 or data.get("location") not in ["field","camp"]: return false
	var world := Authored.generate(data.seed)
	if data.active_id not in ["verdant_0","verdant_1","verdant_2"]: return false
	if not string_set(data.claimed_landmark_ids,["stone_96","stone_1280","stone_3024"]): return false
	if not pair(data.get("field_rest")) or not pair(data.get("last_field_position")): return false
	if not safe_field(data.last_field_position,world,data.active_id) or not safe_field(data.field_rest,world): return false
	if data.location == "field":
		if not safe_field(data.player_position,world,data.active_id): return false
	elif not pair(data.player_position) or not number(data.player_position[0],14,CAMP_WIDTH-14) or not number(data.player_position[1],50,480): return false
	var rest: Variant = data.get("bound_rest")
	if not rest is Dictionary or not pair(rest.get("position")) or not rest.get("id") is String: return false
	if rest.get("location") == "camp":
		if rest.id != "camp_hearth" or rest.position != CAMP_HEARTH: return false
	elif rest.get("location") == "field":
		if not safe_field(rest.position,world): return false
		if rest.id != "":
			if not data.claimed_landmark_ids.has(rest.id): return false
			if rest.id != "stone_%d" % rest.position[0] or rest.position[1] != 560: return false
	else: return false
	var camp: Variant = data.get("camp_state")
	if not camp is Dictionary: return false
	for key in ["visits","rests","conversations"]:
		if not integer(camp.get(key),0,100000000): return false
	var p: Variant = data.get("region_progress")
	if not p is Dictionary: return false
	if not integer(p.get("checkpoint"),96,3024) or int(p.checkpoint) not in [96,1280,3024]: return false
	if not integer(p.get("wave"),1,3) or p.get("phase") not in ["travel","ready","combat","clear","objective","exit"]: return false
	for key in ["transition_ticks","spawn_ticks","spawned","score"]:
		if not integer(p.get(key),0,100000000): return false
	if p.transition_ticks > 180 or p.spawn_ticks > 10000000 or p.spawned > (1 if p.wave == 3 else 4+p.wave): return false
	if not p.get("clears") is Array: return false
	var expected: Array = [1,2,3] if p.get("boss") == "defeated" else range(1,int(p.wave))
	if p.phase == "clear": expected = range(1,int(p.wave)+1)
	if p.clears.size() != expected.size(): return false
	for i in range(expected.size()):
		if not integer(p.clears[i],int(expected[i]),int(expected[i])): return false
	if p.get("boss") not in ["unseen","active","defeated"] or not p.get("objective") is bool: return false
	if p.boss != "unseen" and p.wave != 3: return false
	if p.boss == "defeated" and p.phase not in ["objective","exit"]: return false
	if p.phase in ["objective","exit"] and p.boss != "defeated": return false
	if p.phase == "clear" and p.wave == 3: return false
	if p.objective != (p.phase == "exit"): return false
	if not string_set(p.get("claims"),["cache","sanctuary"]) or p.claims.has("sanctuary") != p.objective: return false
	if not string_set(p.get("kill_claims"),["1:1","1:2","1:3","1:4","1:5","2:1","2:2","2:3","2:4","2:5","2:6","3:1"]): return false
	if not string_set(p.get("mechanisms"),["1180","2350","640"]): return false
	var enemies: Variant = data.get("enemy_state")
	if not enemies is Array or enemies.size() > 12: return false
	var boss_count := 0
	for e in enemies:
		if not e is Dictionary or not e.get("boss") is bool: return false
		if not e.get("reward_key") is String or not e.reward_key in ["1:1","1:2","1:3","1:4","1:5","2:1","2:2","2:3","2:4","2:5","2:6","3:1"]: return false
		if e.get("actor") not in (["Mushroom"] if e.boss else ["Orc","Armored Orc"]): return false
		if e.boss: boss_count += 1
		if not integer(e.get("health"),0,240 if e.boss else 44): return false
		if e.get("state") not in ["idle","run","attack","hurt","death"] or (e.health == 0) != (e.state == "death"): return false
		for key in ["position","home","velocity"]:
			if not pair(e.get(key)): return false
		if not number(e.position[0],0,3840) or not number(e.position[1],0,600): return false
		for key in ["state_time","dead_time","attack_cooldown"]:
			if not number(e.get(key),0,10000000): return false
		if not number(e.get("facing"),-1,1) or absf(float(e.facing)) != 1: return false
		for key in ["windup","recovery","hit_stun","attack_timer","attack_count","age"]:
			if not integer(e.get(key),0,10000000): return false
		if e.windup > 60 or e.recovery > 42 or e.hit_stun > 10 or e.attack_timer > 150: return false
		if not rectangle(e.get("telegraph")): return false
		if not e.get("sources") is Array or e.sources.size() > 3: return false
		for source in e.sources:
			if not source is Dictionary or not rectangle(source.get("rect")) or not pair(source.get("velocity")): return false
			if not integer(source.get("damage"),8,20) or not integer(source.get("ticks"),1,100) or not source.get("hit") is bool: return false
	if boss_count > 1 or (p.boss == "active" and boss_count != 1): return false
	return true

static func rectangle(value: Variant) -> bool:
	if not value is Array or value.size() != 4: return false
	for n in value:
		if not number(n,-100000,100000): return false
	return value[2] >= 0 and value[3] >= 0

static func migrate_fixture(data: Dictionary) -> Dictionary:
	if data.get("generator_version") != Generator.VERSION or not valid_state(data): return {}
	# Procedural IDs/encounters have no authored equivalent. Preserve camp history,
	# place the new route at its canonical stone, and never reinterpret old geometry.
	var camp_bound: bool = data.get("bound_rest",{}).get("location") == "camp"
	return {"schema_version":4,"seed":data.seed,"generator_version":Authored.VERSION,
		"player_position":data.player_position.duplicate() if data.get("location") == "camp" else [96.0,560.0],
		"active_id":"verdant_0","claimed_landmark_ids":["stone_96"],"location":data.get("location","field"),
		"bound_rest":{"location":"camp" if camp_bound else "field","position":CAMP_HEARTH.duplicate() if camp_bound else [96.0,560.0],"id":"camp_hearth" if camp_bound else "stone_96"},
		"field_rest":[96.0,560.0],"last_field_position":[96.0,560.0],
		"camp_state":data.get("camp_state",{"visits":0,"rests":0,"conversations":0}).duplicate(true),
		"enemy_state":[],"region_progress":Authored.progress()}
