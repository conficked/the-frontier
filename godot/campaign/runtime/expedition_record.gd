extends RefCounted

const Store = preload("res://model/save_store.gd")
const PATH := "user://frontier_alpha_v1.json"
const VERSION := 1
const CAMP_CHECKPOINT := Vector2(1250, 480)
const ROLES := ["quartermaster", "healer", "scout"]
const LAST_NOTE := "The last lantern"
const SIGNAL_NOTE := "Nell answered from the last lantern. We took the west road home together."

static func snapshot(world: Node2D) -> Dictionary:
	if world.player.dead or world.recovery_time > 0:
		return {}
	var dead_enemies := []
	for i in world.enemies.size():
		if not world.enemies[i].alive():
			dead_enemies.append(i)
	var camp: Node2D = world.camp
	return {
		"version": VERSION,
		"in_camp": world.in_camp,
		"checkpoint": [world.checkpoint.x, world.checkpoint.y],
		"health": world.player.health,
		"dead_enemies": dead_enemies,
		"relief": world.relief.snapshot(),
		"hunt": world.hunt.snapshot(),
		"watch": world.watch_book.snapshot(),
		"tracked": world.tracked_quest,
		"reached_east": world.reached_east,
		"reached_dusk": world.reached_dusk,
		"surveyed_ruins": world.surveyed_ruins,
		"returned": world.returned,
		"signal_sent": world.lantern.lit,
		"winter_relay": world.relay.lit or world.lantern.lit,
		"notes": world.road_notes.keys(),
		"camp": {
			"has_dressing": camp != null and camp.has_dressing,
			"offered_dressing": camp != null and camp.offered_dressing,
			"reported_signal": camp != null and camp.reported_signal,
			"conversations": [] if camp == null else camp.conversations.keys(),
		},
	}

static func valid(world: Node2D, data: Variant) -> bool:
	if not data is Dictionary or not Store.integer(data.get("version"), VERSION, VERSION):
		return false
	for key in ["in_camp", "reached_east", "reached_dusk", "surveyed_ruins", "returned", "signal_sent"]:
		if not data.get(key) is bool:
			return false
	if not Store.integer(data.get("health"), 1, world.player.MAX_HEALTH) or not Store.pair(data.get("checkpoint")):
		return false
	if data.has("winter_relay") and (not data.winter_relay is bool or (data.signal_sent and not data.winter_relay)):
		return false
	if data.has("deliveries") and not world.Relief.valid_legacy(data.deliveries):
		return false
	if data.has("relief") and not world.Relief.valid(data.relief):
		return false
	if data.has("tracked") and data.tracked not in world.QUEST_TITLES:
		return false
	if data.has("watch") and not world.WatchBook.valid(data.watch):
		return false
	if data.has("hunt") and not world.Hunt.valid(data.hunt):
		return false
	var checkpoint := Vector2(data.checkpoint[0], data.checkpoint[1])
	if data.in_camp and checkpoint != CAMP_CHECKPOINT:
		return false
	if not data.in_camp:
		var allowed := [
			world.FRONTIER_ENTRY, world.FRONTIER_EAST,
			world.DUSK_ORIGIN + Vector2(20, 216),
			world.extension.position + Vector2(-40, 251),
		]
		for region in world.extension.REGIONS:
			allowed.append(world.extension.position + region.offset + region.checkpoint)
		if checkpoint not in allowed:
			return false
	var encounter_count: int = world.Roster.ORCS.size() + world.extension.encounter_sites().size() if world.encounters_enabled else 0
	var dead: Variant = data.get("dead_enemies")
	if not dead is Array or dead.size() > encounter_count:
		return false
	var seen := {}
	for index in dead:
		if not Store.integer(index, 0, encounter_count - 1) or seen.has(int(index)):
			return false
		seen[int(index)] = true
	var camp: Variant = data.get("camp")
	if not camp is Dictionary or not Store.string_set(camp.get("conversations"), ROLES):
		return false
	for key in ["has_dressing", "offered_dressing", "reported_signal"]:
		if not camp.get(key) is bool:
			return false
	if camp.reported_signal and not data.signal_sent:
		return false
	var allowed_notes: Array = world.CLUES.keys() + world.Landmarks.NOTES.keys()
	if data.signal_sent:
		allowed_notes.append(LAST_NOTE)
	return Store.string_set(data.get("notes"), allowed_notes)

static func read(world: Node2D, path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not valid(world, json.data):
		return {}
	return json.data

static func save(world: Node2D, path: String = PATH) -> Error:
	var data := snapshot(world)
	if data.is_empty():
		return ERR_BUSY
	if not valid(world, data):
		return ERR_INVALID_DATA
	return Store.write_physical(data, path, not read(world, path).is_empty(), true)

static func load_into(world: Node2D, path: String = PATH) -> Error:
	var data := read(world, path)
	if data.is_empty():
		var backup := Store.backup_path(path)
		data = read(world, backup)
		if data.is_empty():
			return ERR_INVALID_DATA if FileAccess.file_exists(path) or FileAccess.file_exists(backup) else ERR_FILE_NOT_FOUND
	_apply(world, data)
	return OK

static func _apply(world: Node2D, data: Dictionary) -> void:
	if world.in_camp and (not data.in_camp or (world.enemies.is_empty() and not data.dead_enemies.is_empty())):
		world.enter_frontier()
	if not world.in_camp and data.in_camp:
		world.enter_camp()
	world.checkpoint = Vector2(data.checkpoint[0], data.checkpoint[1])
	world.recover()
	world.player.health = int(data.health)
	var dead_indices: Array = data.dead_enemies.map(func(index): return int(index))
	for i in world.enemies.size():
		var enemy: CharacterBody2D = world.enemies[i]
		enemy.reset_enemy()
		enemy.velocity = Vector2.ZERO
		enemy.telegraph = Rect2()
		if i in dead_indices:
			enemy.health = 0
			enemy.collision_layer = 0
			enemy.state = "death"
			enemy.state_time = 1.0
			enemy.hide()
		else:
			enemy.show()
	world.reached_east = data.reached_east
	world.reached_dusk = data.reached_dusk
	world.surveyed_ruins = data.surveyed_ruins
	world.returned = data.returned
	if data.get("winter_relay", data.signal_sent):
		world.relay.kindle()
	else:
		world.relay.reset()
	if data.signal_sent:
		world.lantern.kindle()
	else:
		world.lantern.reset()
	world.lantern.answering = world.relay.lit and not world.lantern.lit
	if world.camp == null:
		world.camp = world.Camp.instantiate()
		world.camp.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.camp.reset_visit()
	world.camp.has_dressing = data.camp.has_dressing
	world.camp.offered_dressing = data.camp.offered_dressing
	world.camp.reported_signal = data.camp.reported_signal
	for role in data.camp.conversations:
		world.camp.conversations[role] = true
	world.road_notes.clear()
	for title in data.notes:
		world.road_notes[title] = SIGNAL_NOTE if title == LAST_NOTE else world.CLUES.get(title, world.Landmarks.NOTES.get(title))
	world.latest_clue = ""
	world.message_time = 0
	world.route_name = world.location_name()
	world.sound.set_region(world.route_name)
	world.open_return_road()
	world.landmarks.recue()
	world.hunt.restore(data.get("hunt", {}))
	world.relief.restore(data.get("relief", {}), data.get("deliveries", []))
	world.watch_book.restore(data.get("watch", {}))
	world.tracked_quest = str(data.get("tracked", "watch"))
	if world.tracked_quest not in world.active_quests():
		world.tracked_quest = "watch"
	world.nell.regroup()
	world.update_status()
