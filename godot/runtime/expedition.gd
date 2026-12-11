extends Node2D
const Generator = preload("res://model/generator.gd")
const Validator = preload("res://model/validator.gd")
const SaveStore = preload("res://model/save_store.gd")
const Player = preload("res://runtime/player.gd")
const FactionEnemy = preload("res://runtime/faction_enemy.gd")
const ChunkView = preload("res://runtime/chunk_view.gd")
const Authored = preload("res://content/regions/verdant_ruins.gd")
const RegionView = preload("res://runtime/region_view.gd")
const LiveMonster = preload("res://runtime/live_monster.gd")
const AudioLoops = preload("res://runtime/audio_loops.gd")
var authored := true
var region_ticks := 0.0
var visual_ticks := 0
var strike_targets := {}
var sword_source := {}
var prop_health := {}
var loops: Node
var world: Dictionary
var player: CharacterBody2D
var views := {}
var enemies: Array[CharacterBody2D] = []
var active := -1
var claimed: Array = []
var boss_bar: ProgressBar
var boss_label: Label
var hud: Label
var message_label: Label
var seed_input: LineEdit
var hud_layer: CanvasLayer
var title_layer: CanvasLayer
var title_music: AudioStreamPlayer
var message := "Find the Mourning Stone. Steel yourself against the forest's rot."
var reached_exit := false
var death_time := -1.0
const Session = preload("res://runtime/world_session.gd")
const CampView = preload("res://runtime/camp_view.gd")
var session = Session.new()
var camp: Node2D
var fade: ColorRect

func _ready() -> void:
	build_hud()
	show_title()

func build_hud() -> void:
	hud_layer = CanvasLayer.new()
	var layer := hud_layer
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 16)
	panel.size = Vector2(340, 106)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("17191adf")
	style.border_color = Color("b99b59")
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)
	var rows := VBoxContainer.new()
	panel.add_child(rows)
	hud = Label.new()
	hud.add_theme_color_override("font_color", Color("eee1ba"))
	hud.add_theme_font_size_override("font_size", 17)
	rows.add_child(hud)
	message_label = Label.new()
	message_label.position = Vector2(18, 498)
	message_label.size = Vector2(920, 28)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_color_override("font_color", Color("ead399"))
	message_label.add_theme_font_size_override("font_size", 16)
	layer.add_child(message_label)
	boss_bar = ProgressBar.new()
	boss_bar.position = Vector2(390,66)
	boss_bar.size = Vector2(280,18)
	boss_bar.max_value = 240
	var boss_fill := StyleBoxFlat.new()
	boss_fill.bg_color = Color8(151,44,49)
	boss_bar.add_theme_stylebox_override("fill",boss_fill)
	boss_bar.show_percentage = false
	boss_bar.visible = false
	layer.add_child(boss_bar)
	boss_label = Label.new()
	boss_label.position = Vector2(390,40)
	boss_label.text = "SPORE SOVEREIGN"
	boss_label.add_theme_color_override("font_color",Color("ead399"))
	boss_label.visible = false
	layer.add_child(boss_label)
	seed_input = LineEdit.new()
	seed_input.position = Vector2(690, 18)
	seed_input.size = Vector2(165, 30)
	seed_input.placeholder_text = "Expedition seed"
	seed_input.text = "cruel-world"
	layer.add_child(seed_input)
	var regenerate := Button.new()
	regenerate.text = "RENEW"
	regenerate.position = Vector2(858, 18)
	regenerate.pressed.connect(func():
		if session.transition.target == "": begin(seed_input.text))
	layer.add_child(regenerate)

func show_title() -> void:
	if not is_instance_valid(title_music):
		title_music = AudioStreamPlayer.new()
		add_child(title_music)
		title_music.stream = load("res://assets/ported/audio/forest_theme.ogg")
		title_music.stream.loop = true
		title_music.volume_db = -5.2
		title_music.play()
		tree_exiting.connect(func():
			title_music.stop()
			title_music.stream = null)
	if is_instance_valid(hud_layer):
		hud_layer.visible = false
	title_layer = CanvasLayer.new()
	add_child(title_layer)
	var veil := ColorRect.new()
	veil.color = Color("08100ce8")
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_layer.add_child(veil)
	var title := Label.new()
	title.text = "THE FRONTIER"
	title.position = Vector2(0, 70)
	title.size = Vector2(960, 80)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("e7d9ae"))
	title.add_theme_color_override("font_outline_color", Color("4b1822"))
	title.add_theme_constant_override("outline_size", 8)
	title.add_theme_font_size_override("font_size", 58)
	title_layer.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "AUTHORED FRONTIER CAMPAIGN"
	subtitle.position = Vector2(0, 160)
	subtitle.size = Vector2(960, 36)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_color_override("font_color", Color("bda260"))
	subtitle.add_theme_font_size_override("font_size", 21)
	title_layer.add_child(subtitle)
	var campaign := Button.new()
	campaign.text = "[ C ] CAMPAIGN — CASTLE REFUGE"
	campaign.focus_mode = Control.FOCUS_NONE
	campaign.position = Vector2(210, 222)
	campaign.size = Vector2(540, 52)
	campaign.add_theme_font_size_override("font_size", 24)
	campaign.pressed.connect(launch_campaign)
	title_layer.add_child(campaign)
	var scope := Label.new()
	scope.text = "Castle Refuge outskirts camp · Woodland Road opening"
	scope.position = Vector2(0, 282)
	scope.size = Vector2(960, 28)
	scope.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_layer.add_child(scope)
	var baseline := Button.new()
	baseline.text = "[ B ] PLAY ALPHA — CAMP → FRONTIER"
	baseline.focus_mode = Control.FOCUS_NONE
	baseline.position = Vector2(210, 318)
	baseline.size = Vector2(540, 48)
	baseline.add_theme_font_size_override("font_size", 22)
	baseline.pressed.connect(launch_woodland_baseline)
	title_layer.add_child(baseline)
	var region_names := ["ROOT CAVERNS", "CATACOMBS", "FROZEN RUINS", "CRYSTAL HIGHLANDS"]
	for i in 4:
		var area := Button.new()
		area.text = "[%d] %s" % [i + 3, region_names[i]]
		area.position = Vector2(90 + i * 196, 373)
		area.size = Vector2(192, 30)
		area.focus_mode = Control.FOCUS_NONE
		area.add_theme_font_size_override("font_size", 13)
		area.pressed.connect(launch_authored_region.bind(i + 3))
		title_layer.add_child(area)
	var prototypes := Label.new()
	prototypes.text = "Prototype / Regression Builds"
	prototypes.position = Vector2(0, 410)
	prototypes.size = Vector2(960, 28)
	prototypes.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prototypes.add_theme_font_size_override("font_size", 20)
	title_layer.add_child(prototypes)
	var prompt := Label.new()
	prompt.text = "[ ENTER ] SEEDED GRAPH    [ V ] VERDANT RUINS (REGRESSION)\n[ O ] CONTINUOUS WORLD (R&D)"
	prompt.position = Vector2(0, 440)
	prompt.size = Vector2(960, 58)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_color_override("font_color", Color("eee1ba"))
	prompt.add_theme_font_size_override("font_size", 18)
	title_layer.add_child(prompt)
	seed_input.reparent(title_layer)
	seed_input.position = Vector2(390,505)
	if not seed_input.text_submitted.is_connected(on_seed_submitted): seed_input.text_submitted.connect(on_seed_submitted)

func dismiss_title() -> void:
	if is_instance_valid(title_music): title_music.stop()
	if is_instance_valid(title_layer) and seed_input.get_parent() == title_layer:
		seed_input.reparent(hud_layer)
		seed_input.position = Vector2(690,18)
	if is_instance_valid(title_layer):
		title_layer.queue_free()
	title_layer = null
	if is_instance_valid(hud_layer):
		hud_layer.visible = true

func begin_fixture(seed_text: String, state_data: Dictionary = {}) -> void:
	begin(seed_text,state_data,false)

func begin(seed_text: String, state_data: Dictionary = {}, use_authored: bool = true) -> void:
	dismiss_title()
	if is_instance_valid(fade): fade.visible = false
	dialogue_time = 0.0
	authored = use_authored if state_data.is_empty() else state_data.get("generator_version", "") == Authored.VERSION
	world = Authored.generate(seed_text) if authored else Generator.generate(seed_text)
	var errors: Array = [] if authored else Validator.validate(world)
	if not errors.is_empty():
		push_error(str(errors))
		return
	clear_runtime()
	active = -1
	region_ticks = 0
	visual_ticks = 0
	strike_targets.clear()
	sword_source.clear()
	prop_health.clear()
	reached_exit = false
	death_time = -1.0
	session = Session.new()
	session.setup(world, state_data)
	claimed = session.claimed_landmarks
	seed_input.text = seed_text
	player = Player.new()
	player.add_to_group("warrior")
	var spawn: Array = world.chunks[0].spawn
	player.position = Vector2(spawn[0], spawn[1])
	if not state_data.is_empty() and state_data.has("player_position"):
		var p := Vector2(state_data.player_position[0], state_data.player_position[1])
		if p.x >= 12 and p.x <= world.dimensions[0] - 12 and p.y >= 20 and p.y <= (560 if authored else 480) and chunk_id_at(p.x) == state_data.active_id and SaveStore.safe_field(state_data.player_position, world):
			player.position = p
	if not state_data.is_empty() and session.location == "camp":
		player.position = Vector2(state_data.player_position[0], state_data.player_position[1])
	add_child(player)
	player.strike_opened.connect(on_player_strike)
	player.died.connect(on_player_died)
	var camera := Camera2D.new()
	camera.name = "Camera2D"
	camera.position = Vector2(0, -130)
	camera.limit_left = 0
	camera.limit_right = int(world.dimensions[0])
	camera.limit_top = 0
	camera.limit_bottom = 600 if authored else 540
	player.add_child(camera)
	refresh_chunks()
	if authored:
		for data in session.enemy_state:
			var enemy = add_live_enemy(data.actor,data.boss,Vector2(data.position[0],data.position[1]))
			enemy.restore(data)
	else:
		spawn_encounter()
		apply_enemy_state()
	if not is_instance_valid(loops):
		loops = AudioLoops.new()
		add_child(loops)
	loops.request_loops("forest_theme","forest_night_ambience")
	loops.set_field(session.location == "field")
	if session.location == "camp":
		switch_location("camp", player.position)

func clear_runtime() -> void:
	if is_instance_valid(camp):
		remove_child(camp)
		camp.queue_free()
		camp = null
	for view in views.values():
		view.queue_free()
	views.clear()
	for enemy in enemies:
		if is_instance_valid(enemy):
			remove_child(enemy)
			enemy.queue_free()
	enemies.clear()
	if is_instance_valid(player):
		remove_child(player)
		player.queue_free()

func spawn_encounter() -> void:
	for local_x in [420.0, 520.0]:
		var enemy := FactionEnemy.new()
		enemy.actor = "Orc" if local_x == 420.0 else "Armored Orc"
		enemy.position = Vector2(world.chunks[1].origin[0] + local_x, 480)
		add_child(enemy)
		enemies.append(enemy)

func on_player_strike(local_area: Rect2, damage: int, knockback: float) -> void:
	if player.suspended or session.location != "field": return
	var world_area := Rect2(player.global_position + local_area.position, local_area.size.abs())
	if authored:
		if damage != 35 and sword_source.get("serial",-1) != player.attack_serial:
			sword_source = {"serial":player.attack_serial,"rect":world_area,"ticks":10,"damage":damage}
		hit_breakables(world_area,damage)
	for enemy in enemies:
		if authored and strike_targets.get(enemy.get_instance_id(),-1) == player.attack_serial: continue
		if is_instance_valid(enemy) and enemy.alive() and world_area.intersects(Rect2(enemy.global_position + (Vector2(-32,-84) if authored and enemy.boss else Vector2(-18,-56) if authored else Vector2(-24,-70)), Vector2(64,84) if authored and enemy.boss else Vector2(36,56) if authored else Vector2(48,70))):
			enemy.take_damage(damage, knockback)
			strike_targets[enemy.get_instance_id()] = player.attack_serial

func on_player_died() -> void:
	message = "The forest takes another oath. Returning to the Mourning Stone..."
	death_time = 1.35

func chunk_id_at(x: float) -> String:
	for chunk in world.chunks:
		if x >= chunk.origin[0] and x < chunk.origin[0] + chunk.dimensions[0]: return chunk.id
	return ""

func overlaps_solid(p: Vector2) -> bool:
	var body := Rect2(p - Vector2(12, 20), Vector2(24, 40))
	for chunk in world.chunks:
		for solid in chunk.collision:
			var r: Array = solid.rect
			if body.intersects(Rect2(chunk.origin[0] + r[0], r[1], r[2], r[3])): return true
	return false

func refresh_chunks() -> void:
	var next := 0
	for i in range(world.chunks.size()):
		if player.position.x >= world.chunks[i].origin[0]: next = i
	if next == active: return
	active = next
	for id in views.keys():
		if absi(int(id) - active) > 1:
			views[id].queue_free()
			views.erase(id)
	for i in range(maxi(0, active - 1), mini(world.chunks.size(), active + 2)):
		if not views.has(i):
			var view = RegionView.new() if authored else ChunkView.new()
			view.setup(world.chunks[i], world.seed)
			view.claimed = claimed
			if authored: view.progress = session.region_progress
			add_child(view)
			move_child(view, 0)
			views[i] = view

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player): return
	if death_time >= 0.0:
		death_time -= delta
		if death_time <= 0.0:
			death_time = -1.0
			start_transition(session.bound_rest.location, true)
	dialogue_time = maxf(0, dialogue_time - delta)
	update_transition(delta)
	if session.transition.target == "":
		player.position.x = clampf(player.position.x, 14, (CampView.WIDTH if session.location == "camp" else world.dimensions[0]) - 14)
		if session.location == "field":
			refresh_chunks()
			if authored: update_region(delta)
			session.last_field_position = [player.position.x, player.position.y]
			session.active_chunk = chunk_id_at(player.position.x)
		if Input.is_action_just_pressed("interact"): interact()
		var prompt := interaction_prompt()
		if prompt != "" and dialogue_time <= 0: message = prompt
	var foes := enemies.filter(func(enemy): return is_instance_valid(enemy) and enemy.alive()).size()
	hud.text = "WARRIOR   %d / %d HP\n%s — %s\nF: sword   E: interact   F5 save / F9 load" % [player.health, player.MAX_HEALTH, ("Castle Refuge" if session.location == "camp" else world.chunks[active].title), "FOES %d" % foes]
	boss_bar.visible = false
	boss_label.visible = false
	if authored and session.location == "field":
		hud.text += "\nWave %d: %s   Score %d" % [session.region_progress.wave,session.region_progress.phase,session.region_progress.score]
		for enemy in enemies:
			if enemy.boss and enemy.alive():
				boss_bar.visible = true
				boss_label.visible = true
				boss_bar.value = enemy.health
				hud.text += "\nSPORE SOVEREIGN  %d / 240 HP" % enemy.health
	message_label.text = message

func nearby(p: Vector2) -> bool:
	return absf(player.position.x - p.x) < 46 and absf(player.position.y - p.y) < 55

func stone() -> Dictionary:
	for chunk in world.chunks:
		for marker in chunk.markers:
			if marker.kind == "landmark" and nearby(Vector2(chunk.origin[0] + marker.position[0], marker.position[1])):
				return {"id": marker.id, "position": [chunk.origin[0] + marker.position[0], 560.0 if authored else 480.0]}
	return {}

func pressure() -> bool:
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.alive() and (absf(enemy.position.x - player.position.x) < 270 or enemy.state == "attack"):
			return true
	return false

func interaction_prompt() -> String:
	if session.location == "camp":
		if nearby(CampView.HEARTH): return "E: rest at hearth — bind camp, heal, renew field encounters"
		if nearby(CampView.DEPARTURE): return "E: departure cart — return to bound field stone"
		if nearby(CampView.SERVICE): return "E: speak with Quartermaster"
	else:
		if authored:
			var prompt := region_prompt()
			if prompt != "": return prompt
		var point := stone()
		if not point.is_empty():
			if session.bound_rest.id != point.id: return "E: bind Mourning Stone and fully heal; press again to travel"
			return "E: travel to camp — enemies nearby prevent departure" if pressure() else "E: travel to camp from bound Mourning Stone"
	return ""

func interact() -> void:
	if player.dead or session.transition.target != "" or session.transition.cooldown > 0: return
	if session.location == "camp":
		if nearby(CampView.HEARTH):
			session.bound_rest = {"location": "camp", "position": [CampView.HEARTH_APPROACH.x, CampView.HEARTH_APPROACH.y], "id": "camp_hearth"}
			session.camp_state.rests += 1
			player.retry()
			if authored: retry_region()
			else:
				for enemy in enemies: enemy.reset_enemy()
			remember_enemies()
			message = "Hearth bound. Wounds tended; the field stirs anew."
		elif nearby(CampView.DEPARTURE): start_transition("field")
		elif nearby(CampView.SERVICE):
			session.camp_state.conversations += 1
			dialogue_time = 4.0
			message = "Quartermaster: Travel light. Keep your hands ready. Your timing matters more."
			message_label.text = message
		return
	if authored and interact_region(): return
	var point := stone()
	if point.is_empty():
		player.secondary()
		return
	if session.bound_rest.id != point.id:
		session.bound_rest = {"location": "field", "position": point.position.duplicate(), "id": point.id}
		session.field_rest = point.position.duplicate()
		if not claimed.has(point.id): claimed.append(point.id)
		player.health = player.MAX_HEALTH
		for view in views.values():
			if not authored: view.queue_redraw()
		message = "Mourning Stone bound. Fully healed. E again: travel to camp."
	elif pressure(): message = "Camp travel denied: nearby enemies threaten the road."
	else: start_transition("camp")

var dialogue_time := 0.0
var death_transition := false
func start_transition(target: String, from_death: bool = false) -> void:
	if session.transition.target != "" or (session.transition.cooldown > 0 and not from_death): return
	remember_enemies()
	death_transition = from_death
	if authored and from_death:
		session.region_progress.score = maxi(0,session.region_progress.score-250)
		if session.bound_rest.location == "field":
			var checkpoint: int = session.region_progress.checkpoint
			var id := "stone_%d" % checkpoint
			session.bound_rest = {"location":"field","position":[float(checkpoint),560.0],"id":id}
			session.field_rest = [float(checkpoint),560.0]
			if not claimed.has(id): claimed.append(id)
	if session.location == "field":
		session.last_field_position = [player.position.x, player.position.y]
		session.active_chunk = chunk_id_at(player.position.x)
	session.transition = {"target": target, "elapsed": 0.0, "midpoint": false, "cooldown": 0.0}
	player.suspended = true
	player.velocity = Vector2.ZERO
	for enemy in enemies: enemy.suspended = true
	if not is_instance_valid(fade):
		fade = ColorRect.new()
		fade.size = Vector2(960, 540)
		fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud_layer.add_child(fade)
	fade.visible = true
	fade.color = Color(0.03, 0.025, 0.035, 0)

func update_transition(delta: float) -> void:
	session.transition.cooldown = maxf(0, session.transition.cooldown - delta)
	if session.transition.target == "": return
	session.transition.elapsed += delta
	var t: float = session.transition.elapsed
	fade.color.a = clampf(t / 0.4 if t < 0.4 else (0.8 - t) / 0.4, 0, 1)
	if t >= 0.4 and not session.transition.midpoint:
		session.transition.midpoint = true
		var target: String = session.transition.target
		var destination := CampView.HEARTH_APPROACH if target == "camp" else Vector2(session.field_rest[0], session.field_rest[1])
		if death_transition and target == "field": destination = Vector2(session.bound_rest.position[0], session.bound_rest.position[1])
		switch_location(target, destination)
		if death_transition:
			player.retry()
			if authored: retry_region()
	if t >= 0.8:
		session.transition.target = ""
		session.transition.cooldown = 0.4
		player.suspended = false
		for enemy in enemies: enemy.suspended = session.location == "camp"
		fade.visible = false
		message = "Castle Refuge. Seek the hearth or Quartermaster." if session.location == "camp" else "Returned to the bound field rest point."

func switch_location(target: String, destination: Vector2) -> void:
	for view in views.values():
		view.visible = target == "field"
		for body in view.get_children():
			if body is StaticBody2D: body.collision_layer = (2 if body.get_meta("one_way",false) else 1) if target == "field" else 0
		view.process_mode = Node.PROCESS_MODE_INHERIT if target == "field" else Node.PROCESS_MODE_DISABLED
	for enemy in enemies:
		enemy.visible = target == "field" and (not authored or enemy.alive() or enemy.state_time < 0.4)
		enemy.suspended = true
		enemy.process_mode = Node.PROCESS_MODE_INHERIT if target == "field" else Node.PROCESS_MODE_DISABLED
	if target == "camp":
		if not is_instance_valid(camp):
			camp = CampView.new()
			add_child(camp)
			move_child(camp, 0)
		if session.location != "camp": session.camp_state.visits += 1
	else:
		if is_instance_valid(camp):
			remove_child(camp)
			camp.queue_free()
			camp = null
	if is_instance_valid(loops): loops.set_field(target == "field")
	session.location = target
	player.position = destination
	player.velocity = Vector2.ZERO
	if target == "field":
		refresh_chunks()
		session.active_chunk = chunk_id_at(player.position.x)
		session.last_field_position = [destination.x, destination.y]
	var camera: Camera2D = player.get_node("Camera2D")
	camera.limit_right = int(CampView.WIDTH) if target == "camp" else int(world.dimensions[0])
	camera.force_update_scroll()

func remember_enemies() -> void:
	session.enemy_state = []
	for enemy in enemies:
		if authored:
			session.enemy_state.append(enemy.record())
			continue
		session.enemy_state.append({"health": enemy.health, "position": [enemy.position.x, enemy.position.y], "state": enemy.state, "state_time": enemy.state_time, "dead_time": enemy.dead_time, "attack_cooldown": enemy.attack_cooldown, "facing": enemy.facing, "velocity": [enemy.velocity.x, enemy.velocity.y]})

func apply_enemy_state() -> void:
	for i in range(mini(enemies.size(), session.enemy_state.size())):
		var data: Dictionary = session.enemy_state[i]
		var enemy = enemies[i]
		for key in ["health", "state", "state_time", "dead_time", "attack_cooldown", "facing"]: enemy.set(key, data[key])
		enemy.position = Vector2(data.position[0], data.position[1])
		enemy.velocity = Vector2(data.velocity[0], data.velocity[1])
		enemy.animate()

func _unhandled_key_input(event: InputEvent) -> void:
	if session.transition.target != "": return
	if event is InputEventKey and event.pressed and not event.echo:
		if is_instance_valid(title_layer):
			if event.keycode == KEY_C: launch_campaign()
			elif event.keycode == KEY_B: launch_woodland_baseline()
			elif event.physical_keycode >= KEY_3 and event.physical_keycode <= KEY_6: launch_authored_region(event.physical_keycode - KEY_0)
			elif event.keycode == KEY_V: begin(seed_input.text)
			elif event.keycode == KEY_O: launch_open_world()
			elif event.keycode in [KEY_ENTER, KEY_SPACE]:
				launch_seeded()
		match event.keycode:
			KEY_F5: save_game()
			KEY_F9: load_game()
			KEY_F8: reset_game()

func save_game() -> void:
	if world.is_empty() or session.transition.target != "": return
	if session.location == "field":
		session.active_chunk = chunk_id_at(player.position.x)
		session.last_field_position = [player.position.x, player.position.y]
	remember_enemies()
	var result := SaveStore.write(session.snapshot(player.position))
	message = "Expedition recorded at the Mourning Stone." if result == OK else "Save failed: %s" % error_string(result)

func load_game() -> void:
	var state_data := SaveStore.read()
	if state_data.is_empty():
		message = "No compatible expedition record found."
		return
	var migrated: bool = state_data.generator_version == Generator.VERSION
	if migrated: state_data = SaveStore.migrate_fixture(state_data)
	if state_data.is_empty():
		message = "Legacy record cannot be safely migrated."
		return
	begin(state_data.seed, state_data)
	message = "Legacy procedural record migrated to Verdant Ruins entry; camp history preserved. Original record kept until next save." if migrated else "Expedition returned from its record."

func reset_game() -> void:
	SaveStore.reset()
	begin(seed_input.text)
	message = "Expedition reset; the forest grows back."

func add_live_enemy(actor_name: String, is_boss: bool, spawn_position: Vector2):
	var enemy := LiveMonster.new()
	enemy.actor = actor_name
	enemy.boss = is_boss
	enemy.position = spawn_position
	enemy.reward_key = "%d:%d" % [session.region_progress.wave,session.region_progress.spawned]
	add_child(enemy)
	enemy.died.connect(on_live_enemy_died)
	enemies.append(enemy)
	return enemy

func update_region(delta: float) -> void:
	region_ticks += delta*60
	while region_ticks >= 1:
		region_ticks -= 1
		region_tick()
		visual_ticks += 1
	player.movement_factor = 1
	for water in Authored.WATER:
		if player.position.y >= 559 and player.position.x >= water[0] and player.position.x <= water[0]+water[2]: player.movement_factor = 0.75
	for h in Authored.HAZARDS:
		if Rect2(h[0],h[1],h[2],h[3]).intersects(Rect2(player.position-Vector2(16,64),Vector2(32,64))): player.take_damage(16)
	for view in views.values():
		view.update_visuals(visual_ticks)
	update_climb(delta)

func region_tick() -> void:
	if player.dead:
		sword_source.clear()
		return
	if not sword_source.is_empty():
		on_player_strike(Rect2(sword_source.rect.position-player.position,sword_source.rect.size),sword_source.damage,0)
		sword_source.ticks -= 1
		if sword_source.ticks == 0: sword_source.clear()
	var progress: Dictionary = session.region_progress
	var wave: int = progress.wave
	if progress.phase in ["ready","combat","clear","travel"]:
		player.position.x = minf(player.position.x,Authored.ZONES[wave-1]+340-16)
	for checkpoint in Authored.CHECKPOINTS:
		if player.position.x >= checkpoint: progress.checkpoint = maxi(progress.checkpoint,checkpoint)
	if progress.phase == "travel":
		if player.position.x >= Authored.ZONES[wave-1]-300:
			progress.phase = "ready"
			progress.transition_ticks = 90
		return
	if progress.phase in ["ready","clear"]:
		progress.transition_ticks -= 1
		if progress.transition_ticks <= 0:
			if progress.phase == "clear":
				progress.wave += 1
				progress.phase = "travel"
				progress.spawned = 0
				progress.spawn_ticks = 0
			else:
				progress.phase = "combat"
				progress.spawn_ticks = 85
		return
	if progress.phase != "combat":
		if progress.objective and player.position.x >= 3728:
			reached_exit = true
			message = "Verdant Ruins complete. The sanctuary road opens."
		return
	var alive_count := 0
	for enemy in enemies:
		if enemy.alive() or (enemy.boss and enemy.state_time < 0.4): alive_count += 1
	var wave_size := 1 if wave == 3 else 4+wave
	if progress.spawned == wave_size and alive_count == 0:
		progress.clears.append(wave)
		progress.score += 250*wave
		player.health = mini(player.MAX_HEALTH,player.health+(30 if wave == 3 else 15))
		progress.phase = "objective" if wave == 3 else "clear"
		progress.transition_ticks = 180
		if wave == 3: progress.boss = "defeated"
		message = "SPORE SOVEREIGN fallen. Return to observe the sanctuary gate." if wave == 3 else "Wave cleared — recover and press onward."
		return
	progress.spawn_ticks += 1
	if progress.spawned < wave_size and alive_count < (4 if wave == 3 else 3) and progress.spawn_ticks >= 85:
		progress.spawn_ticks = 0
		progress.spawned += 1
		var center: int = Authored.ZONES[wave-1]
		var x := clampf(center+(240 if player.position.x < center else -240),32,3740)
		add_live_enemy("Mushroom" if wave == 3 else ("Orc" if progress.spawned%2 == 1 else "Armored Orc"),wave == 3,Vector2(x+(32 if wave == 3 else 18),560))
		if wave == 3: progress.boss = "active"

func retry_region() -> void:
	var progress: Dictionary = session.region_progress
	# Cleared waves and permanent claims survive. Only the current incomplete stage renews.
	if progress.phase in ["travel","ready","combat"]:
		for enemy in enemies:
			remove_child(enemy)
			enemy.queue_free()
		enemies.clear()
		progress.spawned = 0
		progress.spawn_ticks = 0
		progress.phase = "travel"
		if progress.boss == "active": progress.boss = "unseen"
	prop_health.clear()
	strike_targets.clear()
	sword_source.clear()
	session.enemy_state.clear()

func region_prompt() -> String:
	var progress: Dictionary = session.region_progress
	if absf(player.position.x-840) <= 70 and player.position.y >= 480 and not progress.claims.has("cache"): return "E: search abandoned cache (+120 / heal 12)"
	if absf(player.position.x-2840) <= 70 and player.position.y >= 480 and not progress.objective:
		return "E: observe sanctuary gate" if progress.boss == "defeated" else "Sanctuary sealed — defeat SPORE SOVEREIGN first"
	if player.position.x >= 3670 and not progress.objective: return "Road sealed — return to the sanctuary gate after defeating the sovereign"
	return ""

func interact_region() -> bool:
	var progress: Dictionary = session.region_progress
	if absf(player.position.x-840) <= 70 and player.position.y >= 480 and not progress.claims.has("cache"):
		progress.claims.append("cache")
		progress.score += 120
		player.health = mini(player.MAX_HEALTH,player.health+12)
		message = "A soaked survey: shallow pools slow steps; the high ledges stay dry."
		dialogue_time = 4.5
		return true
	if absf(player.position.x-2840) <= 70 and player.position.y >= 480:
		if progress.objective: return true
		if progress.boss != "defeated":
			message = "Sanctuary sealed — defeat SPORE SOVEREIGN first."
			return true
		progress.claims.append("sanctuary")
		progress.objective = true
		progress.phase = "exit"
		progress.score += 60
		message = "Roots hold the broken gate together. The silent figure watches the grove. Road opened."
		dialogue_time = 4.5
		return true
	return false

func hit_breakables(area: Rect2, damage: int) -> void:
	var progress: Dictionary = session.region_progress
	for prop in Authored.BREAKABLES:
		var id := str(prop[1])
		if progress.mechanisms.has(id) or strike_targets.get(id,-1) == player.attack_serial: continue
		var rect := Rect2(prop[1],500 if prop[0] == "vine" else 512,40,60 if prop[0] == "vine" else 48)
		if not area.intersects(rect): continue
		strike_targets[id] = player.attack_serial
		prop_health[id] = prop_health.get(id,18)-damage
		if prop_health[id] <= 0:
			progress.mechanisms.append(id)
			progress.score += 25
			player.health = mini(player.MAX_HEALTH,player.health+3)

func update_climb(delta: float) -> void:
	var body := Rect2(player.position-Vector2(16,64),Vector2(32,64))
	var axis := int(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-int(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	if Input.is_physical_key_pressed(KEY_S) and Input.is_action_just_pressed("jump") and player.position.y < 560:
		player.drop_timer = 18.0/60
		player.position.y += 2
		player.velocity.y = 120
		player.climbing = false
		return
	if player.mobility_timer > 0 or Input.get_axis("move_left","move_right") != 0 or Input.is_action_just_pressed("jump"):
		if player.climbing and Input.is_action_just_pressed("jump"): player.velocity.y = -840
		player.climbing = false
		return
	if axis != 0 and not player.climbing:
		for c in Authored.CLIMBS:
			if body.intersects(Rect2(c[0]-5,c[1]-4,34,c[2]+8)):
				player.climbing = true
	if player.climbing:
		for c in Authored.CLIMBS:
			if body.intersects(Rect2(c[0]-5,c[1]-4,34,c[2]+68)):
				player.position.x = c[0]+12
				player.position.y += axis*180*delta
				player.velocity = Vector2.ZERO
				if player.position.y <= c[1]+3:
					player.position.y = c[1]
					player.climbing = false
				elif player.position.y >= c[1]+c[2] and axis > 0:
					player.position.y = c[1]+c[2]
					player.climbing = false
				return
	# Vines are low breakable blockers; the live route also permits jumping over them.
	for prop in Authored.BREAKABLES:
		if prop[0] != "vine" or session.region_progress.mechanisms.has(str(prop[1])): continue
		if body.intersects(Rect2(prop[1],500,40,60)):
			player.position.x = prop[1]-16 if player.facing > 0 else prop[1]+56

func on_live_enemy_died(enemy) -> void:
	var progress: Dictionary = session.region_progress
	if progress.kill_claims.has(enemy.reward_key): return
	progress.kill_claims.append(enemy.reward_key)
	var wave := int(enemy.reward_key.split(":")[0])
	progress.score += (1000 if enemy.boss else 100)*wave

func on_seed_submitted(_text: String) -> void:
	if is_instance_valid(title_layer): launch_seeded()

func launch_seeded() -> void:
	var seeded = load("res://runtime/seeded_expedition.gd").new()
	var chosen_seed := seed_input.text
	dismiss_title()
	hud_layer.visible = false
	add_child(seeded)
	seeded.begin(chosen_seed)
	set_process_unhandled_key_input(false)

func launch_open_world() -> void:
	var continuous = load("res://runtime/open_world_runtime.gd").new()
	continuous.seed_text = seed_input.text
	continuous.resume_on_ready = true
	dismiss_title()
	hud_layer.visible = false
	add_child(continuous)
	set_process_unhandled_key_input(false)

func launch_campaign() -> void:
	get_tree().change_scene_to_file("res://scenes/campaign/campaign.tscn")

func launch_woodland_baseline() -> void:
	get_tree().change_scene_to_file("res://scenes/campaign/areas/set1_set2_transition_standalone.tscn")

func launch_authored_region(region: int) -> void:
	get_tree().change_scene_to_file("res://scenes/campaign/areas/authored_set%d_standalone.tscn" % region)
