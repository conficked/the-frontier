extends Node2D

const Module = preload("res://campaign/runtime/authored_set1_module.gd")
const Dusk = preload("res://campaign/runtime/authored_set2_module.gd")
const Connection = preload("res://campaign/runtime/set1_set2_transition_module.gd")
const Player = preload("res://campaign/runtime/expedition_knight.gd")
const Extension = preload("res://campaign/runtime/frontier_extension.gd")
const WatchBook = preload("res://campaign/runtime/watch_book.gd")
const Landmarks = preload("res://campaign/runtime/expedition_landmarks.gd")
const Hunt = preload("res://campaign/runtime/spore_hunt.gd")
const Relief = preload("res://campaign/runtime/relief_road.gd")
const Sound = preload("res://campaign/runtime/expedition_sound.gd")
const SignalLamp = preload("res://campaign/runtime/road_signal.gd")
const Record = preload("res://campaign/runtime/expedition_record.gd")
const Interface = preload("res://campaign/runtime/expedition_ui.gd")
const Flash = preload("res://campaign/runtime/strike_flash.gd")
const Warden = preload("res://campaign/runtime/road_warden.gd")
const Enemy = preload("res://campaign/runtime/campaign_enemy.gd")
const Camp = preload("res://scenes/campaign/areas/outskirts_camp.tscn")
const CAMP_GATE := Vector2(1040, 480)
const TERRAIN_STEP_HEIGHT := 20.0
const FRONTIER_ENTRY := Vector2(48, 318)
const FRONTIER_EAST := Vector2(1248, 254)
const Roster = preload("res://content/campaign/zerie_roster.gd")
const DUSK_ORIGIN := Vector2(2304, 0)
const WORLD_WIDTH := 3584.0

var module: Node2D
var player: CharacterBody2D
var camera_warp := true
var camera: Camera2D
var encounters_enabled := true
var enemies: Array[CharacterBody2D] = []
var strike_claims := {}
var checkpoint := Vector2.ZERO
var recovery_time := 0.0
var reached_east := false
var surveyed_ruins := false
var returned := false
var status: Label
var interface: CanvasLayer
var paused := false
var extension: Node2D
var sound: Node
var watch_book: Node
var landmarks: Node2D
var hunt: Node2D
var relief: Node2D
var relay: Node2D
var nell: Node2D
var lantern: Node2D
var keeper_challenged := false
var guardian: CharacterBody2D
var route_name := ""
var latest_clue := ""
var message_time := 0.0
var journal_open := false
var tracked_quest := "watch"
const QUEST_TITLES := {"watch": "The Last Watch", "flour": "Flour for the Refuge", "spores": "Spore Sovereign", "writ": "Winter Watch writ"}
var road_notes := {}
const CLUES := {
	"Iren’s sister": "Nell stayed to guide the last families. Fenn saw where she went. His post is just west of the Refuge gate.",
	"The ridge guard": "Fenn saw the armored orc take Nell’s shutter. Climb the woodland ridge before the ravine.",
	"Nell’s shutter": "The ridge guard carried a little brass door with two rows of vents. With it fitted, the winter post can burn in a crosswind.",
	"The winter relay": "When the relay caught, a pinprick shone beyond the crystal shelf, went dark, then shone again. Someone was answering.",
	"The watch relieved": "Nell gave her lamp to Fenn at the gate. Iren put a kettle on.",
	"Dusk Ruins": "The watch marks face west. Whoever cut them was watching the people behind.",
	"Root Caverns": "Under the roots, the old relief road still has its timber braces.",
	"Sunken Catacombs": "The sluice wheels stand on the flooded side. The keepers opened them from within.",
	"Frozen Ruins": "The winter watch marked the sheltered crossing, where a cart could wait out the snow.",
	"Crystal Highlands": "From these heights a road lantern could answer another miles away.",
	"Deepwood": "One lantern still waits at the far end of the road."
}
var start_at_camp := true
var in_camp := false
var camp: Node2D
var connection: Node2D
var dusk: Node2D
var reached_dusk := false

func _ready() -> void:
	module = Module.new()
	module.solid_collisions = true
	module.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(module)
	if not is_instance_valid(module) or not module.valid:
		return
	module.get_node("EdgeContainment").get_child(1).disabled = true
	module.get_node("Continuation").visible = false
	connection = Connection.new()
	connection.position = Vector2(1280, 0)
	connection.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(connection)
	dusk = Dusk.new()
	dusk.solid_collisions = true
	dusk.position = DUSK_ORIGIN
	dusk.z_index = -37
	dusk.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(dusk)
	extension = Extension.new()
	extension.position = Vector2(WORLD_WIDTH, 0)
	extension.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(extension)
	lantern = SignalLamp.new()
	lantern.position = extension.to_local(extension.final_site)
	extension.add_child(lantern)
	relay = SignalLamp.new()
	relay.position = Vector2(1175,286)
	extension.areas[2].add_child(relay)
	var headroom := Polygon2D.new()
	headroom.polygon = PackedVector2Array([Vector2(0,-60),Vector2(1280,-60),Vector2(1280,0),Vector2(0,0)])
	var sky := Image.new()
	sky.load_png_from_buffer(FileAccess.get_file_as_bytes(Dusk.ASSETS + "00-bakcground1.png"))
	headroom.color = sky.get_pixel(0,0)
	headroom.z_index = -100
	dusk.add_child(headroom)
	player = Player.new()
	player.step_height = TERRAIN_STEP_HEIGHT
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.name = "CampaignKnight"
	player.position = FRONTIER_ENTRY
	player.z_index = 0
	add_child(player)
	player.strike_opened.connect(strike)
	camera = Camera2D.new()
	camera.position = Vector2(480, 270)
	add_child(camera)
	hunt = Hunt.new()
	hunt.world = self
	extension.areas[0].add_child(hunt)
	landmarks = Landmarks.new()
	landmarks.world = self
	add_child(landmarks)
	if start_at_camp:
		remove_child(module)
		remove_child(connection)
		remove_child(dusk)
		remove_child(extension)
		camp = Camp.instantiate()
		camp.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(camp)
		in_camp = true
		player.position = Vector2(1250, 480)
	else:
		spawn_encounters()
	checkpoint = player.position
	nell = preload("res://campaign/runtime/lampwright.gd").new()
	nell.world = self
	add_child(nell)
	relief = Relief.new()
	relief.world = self
	add_child(relief)
	watch_book = WatchBook.new()
	watch_book.world = self
	add_child(watch_book)
	build_ui()
	process_mode = Node.PROCESS_MODE_ALWAYS
	update_status()

func spawn_encounters() -> void:
	if not enemies.is_empty():
		for enemy in enemies:
			add_child(enemy)
	elif encounters_enabled:
		for entry in Roster.ALPHA_ORCS + extension.encounter_sites():
			var woodland: bool = entry.has("id")
			var ridge: bool = entry.get("id", "") == "encounter.woodland.ridge_guard"
			var enemy = Enemy.new() if woodland and not ridge else Warden.new()
			if ridge:
				enemy.ridge_guard = true
			if entry.get("landing_guard", false):
				enemy.landing_guard = true
			enemy.process_mode = Node.PROCESS_MODE_PAUSABLE
			enemy.actor = entry.actor
			enemy.position = entry.position
			enemy.patrol_bounds = entry.bounds
			enemy.reward_key = entry.get("id", "")
			if not woodland and enemy.actor == "Elite Orc":
				enemy.last_keeper = true
			enemy.z_index = player.z_index
			enemy.attack_warned.connect(func(): sound.cue("enemy_tell"))
			if enemy.reward_key == "encounter.woodland.ridge_guard":
				enemy.died.connect(recover_shutter)
			add_child(enemy)
			enemies.append(enemy)
			if enemy.get("last_keeper") == true:
				guardian = enemy

func update_boss_encounter() -> void:
	if in_camp or player.dead or guardian == null or not guardian.alive():
		keeper_challenged = false
	elif keeper_challenged:
		# Backsteps on the lantern shelf belong to the same duel.
		if player.position.x < guardian.patrol_bounds.x - 240 or absf(player.position.y - guardian.home.y) > 200:
			keeper_challenged = false
	elif guardian.tracking_ticks > 0 or guardian.windup > 0 or guardian.health < guardian.max_health:
		keeper_challenged = player.position.distance_to(guardian.position) < 220
	watch_book.update_golem()
	sound.set_boss_encounter(keeper_challenged or hunt.active() or watch_book.golem_challenged)

func open_return_road() -> void:
	clear_projectiles()
	for enemy in enemies:
		if enemy.has_method("recognize_lamp"):
			enemy.recognize_lamp(lantern.lit)

func recover_shutter(_guard: Node) -> void:
	road_notes["Nell’s shutter"] = CLUES["Nell’s shutter"]
	latest_clue = "Nell’s brass shutter. There is still soot on the hinge."
	message_time = 6
	sound.cue("checkpoint")

func has_shutter() -> bool:
	if not encounters_enabled:
		return true
	for enemy in enemies:
		if enemy.reward_key == "encounter.woodland.ridge_guard":
			return not enemy.alive()
	return false

func beside_relay() -> bool:
	return not in_camp and player.position.distance_to(relay.global_position) <= 65

func rescue_objective(place: String) -> String:
	if camp != null and camp.reported_signal:
		return "The last watch is over. Nell is home with Iren."
	if lantern.lit:
		return "Bring Nell to Fenn at the camp gate." if in_camp else "Walk west with Nell. Fenn is waiting at Refuge."
	if in_camp and not has_shutter():
		if camp.conversations.has("scout") or road_notes.has("The ridge guard"):
			return "West gate • Take the woodland road to the armored ridge guard."
		if camp.conversations.has("healer") or road_notes.has("Iren’s sister"):
			return "Fenn saw the last family come in. Find him by the west gate."
		return "Nell missed the last watch. Speak to Iren at the infirmary."
	if not has_shutter():
		return "Recover Nell’s brass shutter from the armored orc on the woodland ridge."
	if not relay.lit:
		if beside_relay():
			return "E   Fit the brass shutter to the winter relay."
		match place:
			"Dusk Ruins": return "Follow Nell’s split wick to the marked lower arch."
			"Root Caverns": return "The ladder is ready for the way home. Follow the lower walk east." if road_notes.has("Return ladder released") else "Descend the timber ladders. Unlash the return ladder from below."
			"Sunken Catacombs": return "Reach the winter stair. The lower beam shelters you from the burial archer."
			"Crystal Highlands", "Deepwood": return "Turn west. Nell needs the relay burning in the Frozen Ruins."
		return "Carry the shutter east to the relay beyond the broken span in the Frozen Ruins."
	if near_lantern():
		return "Drive the toll-keeper away from Nell." if guardian != null and guardian.alive() else "E   Answer Nell’s light and take her home."
	if place == "Crystal Highlands":
		return "Follow Nell’s answering light. Descend the eastern scaffold into Deepwood."
	return "The winter relay burns. Find Nell at the last lantern in Deepwood."

func patrol_remaining() -> int:
	if enemies.is_empty() and encounters_enabled:
		return Roster.ORCS.size()
	var count := 0
	for enemy in enemies:
		if enemy.reward_key != "" and enemy.alive():
			count += 1
	return count

func clear_projectiles() -> void:
	for bolt in get_tree().get_nodes_in_group("expedition_projectiles"):
		if bolt.get_parent() == self:
			bolt.set_physics_process(false)
			bolt.queue_free()

func build_ui() -> void:
	interface = Interface.new()
	add_child(interface)
	interface.menu_action.connect(menu_command)
	status = Label.new()
	status.hide()
	interface.add_child(status)
	sound = Sound.new()
	add_child(sound)
	player.jumped.connect(func(): sound.cue("jump"))
	player.landed.connect(func(): sound.cue("land"))
	player.rolled.connect(func(): sound.cue("dodge"))
	player.wounded.connect(func(): sound.cue("hurt"))
	player.died.connect(func(): sound.cue("death"))
	player.dodged_strike.connect(func(): sound.cue("perfect_dodge"))

func enter_frontier() -> void:
	remove_child(camp)
	add_child(module)
	add_child(connection)
	add_child(dusk)
	add_child(extension)
	in_camp = false
	player.position = FRONTIER_ENTRY
	player.velocity = Vector2.ZERO
	checkpoint = FRONTIER_ENTRY
	nell.regroup()
	camera_warp = true
	spawn_encounters()
	watch_book.enter_field()
	update_status()

func enter_camp() -> void:
	watch_book.clear_field()
	keeper_challenged = false
	relief.cancel()
	if surveyed_ruins and patrol_remaining() == 0:
		returned = true
	remove_child(module)
	remove_child(connection)
	remove_child(dusk)
	remove_child(extension)
	clear_projectiles()
	for enemy in enemies:
		remove_child(enemy)
	if camp == null:
		camp = Camp.instantiate()
		camp.process_mode = Node.PROCESS_MODE_PAUSABLE
	camp.reset_visit()
	add_child(camp)
	in_camp = true
	player.position = CAMP_GATE
	player.velocity = Vector2.ZERO
	checkpoint = Vector2(1250, 480)
	nell.regroup()
	camera_warp = true
	update_status()

func combat_targets() -> Array:
	return enemies + relief.raiders + watch_book.creatures

func strike(rect: Rect2, damage: int, knockback: float) -> void:
	if in_camp:
		return
	if not player.rushing:
		sound.cue("swing")
	var hit := Rect2(player.position + rect.position, rect.size)
	if hunt.strike(hit, damage + (22 if player.counter_time > 0 else 0), player.attack_serial):
		player.counter_time = 0
		sound.cue("hit")
	for enemy: CharacterBody2D in combat_targets():
		var key := "%d:%d" % [enemy.get_instance_id(), player.attack_serial]
		if enemy.alive() and not strike_claims.has(key) and hit.intersects(Rect2(enemy.position - Vector2(14, 36), Vector2(28, 36))) and enemy.terrain_clear(player):
			var impact := Flash.new()
			impact.position = enemy.position + Vector2(0,-24)
			impact.direction = player.facing
			impact.counter = player.counter_time > 0
			add_child(impact)
			var dealt := damage
			if impact.counter:
				dealt += 22
				player.counter_time = 0
				if enemy.has_method("stagger"):
					enemy.stagger()
			sound.cue("hit" if enemy.take_damage(dealt, knockback) else "block")
			strike_claims[key] = true

func location_name() -> String:
	if in_camp:
		return "Castle Refuge"
	if player.position.x >= WORLD_WIDTH:
		return extension.region_title_at(player.position.x)
	if player.position.x >= DUSK_ORIGIN.x:
		return "Dusk Ruins"
	return "Ravine Causeway" if player.position.x >= 1280 else "Frontier Woodland"

func near_lantern() -> bool:
	return not in_camp and player.position.distance_to(extension.final_site) < 72

func active_quests() -> Array[String]:
	var quests: Array[String] = ["watch"]
	if relief.job_state in [Relief.ACCEPTED, Relief.DELIVERED]:
		quests.append("flour")
	if hunt.discovered and not hunt.turned_in:
		quests.append("spores")
	if watch_book.signed_order >= 0:
		quests.append("writ")
	return quests

func quest_direction(place: String) -> String:
	match tracked_quest:
		"flour":
			return "Return to Mara with news of the flour." if relief.job_state == Relief.DELIVERED else "Meet Mara’s porter at the west end of Ravine Causeway."
		"spores":
			if hunt.victory:
				return "Bring the shed cap to Ossa at the Refuge tavern."
			return "Hunt the Spore Sovereign on the lower scaffold in Root Caverns." if hunt.accepted else "Show Ossa the spore sign. She is cutting wood by the Refuge tavern."
		"writ":
			return watch_book.notice().get_slice("\n", 0)
	if in_camp and watch_book.available() and watch_book.finished.is_empty():
		return "Nell is home. Harl keeps the winter hunting writs by the west gate."
	return rescue_objective(place)

func journal_entries() -> Dictionary:
	var entries := {}
	var flour: String = relief.journal_entry()
	if flour != "":
		entries["Flour for the Refuge"] = flour
	var spores: String = hunt.journal_entry()
	if spores != "":
		entries["Spore Sovereign"] = spores
	var watch: String = watch_book.entry()
	if watch != "":
		entries[WatchBook.BOOK] = watch
	entries.merge(road_notes)
	return entries

func update_status() -> void:
	var place := location_name()
	if place != route_name:
		route_name = place
		sound.set_region(place)
		if CLUES.has(place) and not road_notes.has(place):
			road_notes[place] = CLUES[place]
	var direction := quest_direction(place)
	var objective := direction
	if place == "Frozen Ruins":
		var ice_x: float = player.position.x - extension.areas[2].global_position.x
		if ice_x > 485 and ice_x < 910:
			objective = "Broken span · Jump toward the far lip, then roll in the air with Q."
	if place in ["Root Caverns", "Crystal Highlands", "Deepwood"]:
		for ladder in get_tree().get_nodes_in_group("campaign_ladders"):
			var feet: Vector2 = player.position - ladder.global_position
			if absf(feet.x) < 32 and feet.y >= -10 and feet.y < float(ladder.get_meta("length")) + 10:
				objective = "Climb here · Release A/D, then hold W or S."
				break
	var flour_hint: String = relief.objective()
	if flour_hint != "":
		objective = flour_hint
	var hunt_hint: String = hunt.objective()
	if hunt_hint != "":
		objective = hunt_hint
	if player.counter_time > 0:
		objective = "Clean dodge · Strike now for a riposte."
	var has_dressing: bool = camp != null and camp.has_dressing
	var guardian_vitals := Vector2i.ZERO
	if keeper_challenged and guardian != null and guardian.alive():
		guardian_vitals = Vector2i(guardian.health, guardian.max_health)
		interface.boss_name.text = "The Toll-Keeper"
	elif hunt.active():
		guardian_vitals = hunt.vitals()
		interface.boss_name.text = "Spore Sovereign"
	elif watch_book.golem_challenged:
		guardian_vitals = Vector2i(watch_book.golem.health, watch_book.golem.max_health)
		interface.boss_name.text = "The Cinder Golem"
	status.text = "%s · %d / %d HP\n%s" % [place, player.health, player.MAX_HEALTH, objective]
	if journal_open:
		interface.set_tracking(QUEST_TITLES[tracked_quest], active_quests().size() > 1)
		interface.set_watch_progress(has_shutter() or relay.lit, relay.lit, lantern.lit, camp != null and camp.reported_signal, tracked_quest == "watch")
	interface.refresh(place, objective, player.health, player.MAX_HEALTH, has_dressing,
		latest_clue if message_time > 0 else "", guardian_vitals, paused, journal_open, journal_entries() if journal_open else road_notes)
	if journal_open:
		interface.journal_goal.text = direction

func menu_command(action: StringName) -> void:
	match action:
		&"track":
			var quests := active_quests()
			tracked_quest = quests[(quests.find(tracked_quest) + 1) % quests.size()]
			update_status()
			return
		&"save", &"load":
			var saving := action == &"save"
			var result := Record.save(self) if saving else Record.load_into(self)
			if result == OK:
				latest_clue = "Expedition recorded at your last checkpoint." if saving else "Expedition restored."
			else:
				latest_clue = "No expedition recorded yet." if result == ERR_FILE_NOT_FOUND else "Record unavailable · " + error_string(result)
			message_time = 4.0
		&"restart", &"title":
			get_tree().paused = false
			if action == &"title":
				get_tree().change_scene_to_file("res://main.tscn")
			else:
				get_tree().reload_current_scene()
			return
	paused = false
	journal_open = false
	get_tree().paused = false
	update_status()

func recover() -> void:
	watch_book.golem_challenged = false
	for quarry in watch_book.creatures:
		if quarry.alive():
			quarry.reset_enemy()
	hunt.reset_attempt()
	keeper_challenged = false
	sound.set_boss_encounter(false)
	relief.cancel()
	clear_projectiles()
	player.retry()
	player.position = checkpoint
	nell.regroup()
	camera_warp = true
	strike_claims.clear()
	for enemy in enemies:
		if enemy.is_inside_tree() and enemy.alive():
			enemy.reset_enemy()
			if enemy is Warden:
				enemy.recognize_lamp(lantern.lit)
	recovery_time = 0

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_F5, KEY_F9] and not journal_open:
			menu_command(&"save" if event.keycode == KEY_F5 else &"load")
			get_viewport().set_input_as_handled()
			return
		if not paused and event.physical_keycode == KEY_TAB and watch_book.cycle():
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_J and (not paused or journal_open):
			journal_open = not journal_open
			paused = journal_open
			get_tree().paused = paused
			update_status()
			get_viewport().set_input_as_handled()
			return
		if not paused and event.physical_keycode == KEY_X and relief.fire():
			get_viewport().set_input_as_handled()
			return
		if not paused and event.physical_keycode == KEY_H and camp != null and camp.use_dressing(player):
			sound.cue("rest")
	if not paused and not player.dead and event.is_action_pressed("interact") and not event.is_echo():
		var previous_quests := active_quests()
		if in_camp and player.position.distance_to(CAMP_GATE) < 64:
			call_deferred("enter_frontier")
		elif in_camp and (watch_book.interact() or hunt.interact()):
			update_status()
		elif in_camp:
			var before: int = player.health
			var relieved: bool = camp.reported_signal
			if camp.interact(player, patrol_remaining(), surveyed_ruins, lantern.lit, has_shutter(), relay.lit, relief) and player.health > before:
				sound.cue("rest")
			if camp.active_speaker != null and not lantern.lit and not has_shutter():
				match camp.active_speaker.identity.anchor:
					"healer": road_notes["Iren’s sister"] = CLUES["Iren’s sister"]
					"scout": road_notes["The ridge guard"] = CLUES["The ridge guard"]
			if camp.reported_signal and not relieved:
				road_notes["The watch relieved"] = CLUES["The watch relieved"]
				sound.cue("signal")
		elif player.position.distance_to(FRONTIER_ENTRY) < 64:
			call_deferred("enter_camp")
		elif landmarks.interact() or hunt.interact() or relief.interact():
			update_status()
		elif beside_relay() and not relay.lit and has_shutter():
			relay.kindle()
			lantern.answering = true
			road_notes["The winter relay"] = CLUES["The winter relay"]
			player.health = player.MAX_HEALTH
			sound.cue("signal")
			latest_clue = "A light answers from Deepwood. Nell is alive."
			message_time = 7
		elif near_lantern() and relay.lit and not lantern.lit and (guardian == null or not guardian.alive()):
			lantern.kindle()
			open_return_road()
			sound.cue("signal")
			road_notes["The last lantern"] = Record.SIGNAL_NOTE
			latest_clue = "Nell: “Walk beside my lamp. Even the old garrison remembers what it means.”"
			message_time = 8
			update_status()
		var quests := active_quests()
		for quest in quests:
			if quest not in previous_quests:
				tracked_quest = quest
		if tracked_quest not in quests:
			tracked_quest = "watch"
	elif event.is_action_pressed("pause") and not event.is_echo():
		journal_open = false
		paused = not paused
		get_tree().paused = paused
		update_status()
		get_viewport().set_input_as_handled()
	elif paused and not journal_open and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER:
			menu_command(&"title")
		elif event.keycode == KEY_R:
			menu_command(&"restart")

func follow_camera(delta: float) -> void:
	var x: float = player.position.x
	var bounds := Rect2(0,-60, extension.world_right() if not in_camp else 2200,540)
	var target_y := 270.0 if in_camp else 210.0
	var target_zoom := 1.0
	if not in_camp and x >= WORLD_WIDTH:
		bounds = extension.camera_bounds_at(x)
		var entry: float = WORLD_WIDTH + extension.REGIONS[0].offset.x
		var exit: float = WORLD_WIDTH + extension.REGIONS[2].offset.x
		target_zoom += smoothstep(WORLD_WIDTH, entry, x) * (1.0 - smoothstep(exit - extension.CONNECTOR_WIDTH, exit, x))
		target_y = player.position.y - 84.0 / target_zoom + hunt.overlook_camera_drop()
	elif in_camp:
		bounds.position.y = 0
	var snap: bool = camera.position.distance_to(player.position) > 760 or camera_warp
	camera_warp = false
	var blend := 1.0 if snap else 1.0 - exp(-delta * 8.0)
	camera.zoom = camera.zoom.lerp(Vector2.ONE * target_zoom, blend)
	var half_view := Vector2(480,270) / camera.zoom
	var lead := clampf(player.velocity.x * 0.18, -44, 44) / camera.zoom.x
	var center := Vector2(x + lead, target_y)
	var next := camera.position.lerp(center, blend)
	next.x = clampf(next.x, bounds.position.x + half_view.x, bounds.end.x - half_view.x)
	next.y = clampf(next.y, bounds.position.y + half_view.y, bounds.end.y - half_view.y)
	camera.position = next

func _process(_delta: float) -> void:
	if player == null or paused:
		return
	follow_camera(_delta)
	var x: float = player.position.x
	message_time = maxf(0, message_time - _delta)
	if in_camp:
		camp.set_expedition(has_shutter(), relay.lit, lantern.lit)
		camp.update_player(player)
	update_boss_encounter()
	if player.dead:
		recovery_time += _delta
		if recovery_time >= 0.8:
			recover()
	elif player.position.y > (extension.fall_limit_at(x) if not in_camp and x >= WORLD_WIDTH else Module.CANVAS.y + 48):
		recover()
	elif not in_camp and player.is_on_floor():
		if player.position.x >= WORLD_WIDTH - 72:
			surveyed_ruins = true
		if x >= WORLD_WIDTH:
			var rest_point: Vector2 = extension.checkpoint_at(x)
			if checkpoint != rest_point:
				checkpoint = rest_point
				sound.cue("checkpoint")
		elif player.position.x >= DUSK_ORIGIN.x + 32:
			reached_dusk = true
			checkpoint = DUSK_ORIGIN + Vector2(20, 216)
		elif player.position.x > 1220 and player.position.x < 1280 and player.position.y < 280:
			reached_east = true
			checkpoint = FRONTIER_EAST
	update_status()

func _exit_tree() -> void:
	if extension != null and not extension.is_inside_tree():
		extension.free()
	if paused:
		get_tree().paused = false
	if module != null and not module.is_inside_tree():
		module.free()
	if connection != null and not connection.is_inside_tree():
		connection.free()
	if dusk != null and not dusk.is_inside_tree():
		dusk.free()
	if camp != null and not camp.is_inside_tree():
		camp.free()
	for enemy in enemies:
		if not enemy.is_inside_tree():
			enemy.free()
