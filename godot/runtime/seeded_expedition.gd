extends "res://runtime/expedition.gd"
const Graph = preload("res://model/seeded_world.gd")
const SpaceView = preload("res://runtime/seeded_view.gd")
const RECORD := "user://seeded_expedition.json"
var world_json := ""
var current := "gate"
var progress := {"discovered":[],"landmarks":[],"opened":[],"rewards":[],"mutations":[],"encounters":{},"shortcut":false,"sigil":false,"boss":"unseen","complete":false}
var pending_arrival := Vector2.ZERO
var pending_space := ""
var field_space := "gate"
var bound_space := "gate"
var completion_time := 0.0

func _ready() -> void:
	build_hud()
	seed_input.visible = false
	for node in hud_layer.get_children():
		if node is Button: node.visible = false

func begin(seed_text: String, state_data: Dictionary = {}, _use_authored: bool = true) -> void:
	authored = false
	dismiss_title()
	dispose_field()
	clear_runtime()
	world = Graph.generate(seed_text)
	world_json = Graph.canonical(world)
	assert(Graph.validate(world).is_empty())
	current = state_data.get("active_id",world.entry)
	field_space = state_data.get("field_space",current)
	bound_space = state_data.get("bound_space",world.entry)
	progress = state_data.get("progress",{"discovered":[],"landmarks":[],"opened":[],"rewards":[],"mutations":[],"encounters":{},"shortcut":false,"sigil":false,"boss":"unseen","complete":false}).duplicate(true)
	death_time = -1.0
	death_transition = false
	strike_targets.clear()
	sword_source.clear()
	region_ticks = 0
	reached_exit = progress.complete
	session = Session.new()
	session.seed = world.seed
	session.generator_version = Graph.VERSION
	session.field_rest = state_data.get("field_rest",[96,560]).duplicate()
	session.bound_rest = state_data.get("bound_rest",{"location":"field","position":[96,560],"id":"gate_stone"}).duplicate(true)
	session.camp_state = state_data.get("camp_state",{"visits":0,"rests":0,"conversations":0}).duplicate(true)
	player = Player.new()
	player.add_to_group("warrior")
	player.position = Vector2(96,560)
	add_child(player)
	player.strike_opened.connect(on_player_strike)
	player.died.connect(on_player_died)
	var camera := Camera2D.new()
	camera.name = "Camera2D"
	camera.position = Vector2(0,-150)
	player.add_child(camera)
	present_space(current)
	if state_data.has("player_position"): player.position = Vector2(state_data.player_position[0],state_data.player_position[1])
	if state_data.get("location","field") == "camp":
		session.location = "camp"
		switch_location("camp",player.position)
	message = "Explore below Hollowroot. Break the amber seal, raise the lift, then defeat the Sovereign."

func room() -> Dictionary:
	return Graph.space(world,current)

func dispose_field() -> void:
	for enemy in enemies: enemy.suspended = true
	for view in views.values():
		remove_child(view)
		view.queue_free()
	views.clear()
	for enemy in enemies:
		remove_child(enemy)
		enemy.queue_free()
	enemies.clear()

func remember_enemies() -> void:
	if session.location != "field": return
	var records := []
	for enemy in enemies: records.append(enemy.record())
	progress.encounters[current] = records

func present_space(id: String) -> void:
	dispose_field()
	current = id
	world.dimensions = room().dimensions
	session.active_chunk = id
	if not progress.discovered.has(id): progress.discovered.append(id)
	if not progress.landmarks.has(id+"_stone"): progress.landmarks.append(id+"_stone")
	var view := SpaceView.new()
	view.setup(room(),world.seed)
	add_child(view)
	move_child(view,0)
	views[id] = view
	view.apply_mutations(progress)
	# Only the active isolated space is instantiated. Neighbor data stays compact.
	if progress.encounters.has(id):
		for data in progress.encounters[id]:
			var enemy = create_enemy(data.actor,data.boss,Vector2(data.position[0],data.position[1]),data.reward_key)
			enemy.restore(data)
	else:
		for slot in room().encounters: create_enemy(slot.actor,slot.boss,Vector2(slot.position[0],slot.position[1]),slot.id)
	var camera: Camera2D = player.get_node("Camera2D")
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = room().dimensions[0]
	camera.limit_bottom = room().dimensions[1]
	camera.force_update_scroll()

func create_enemy(actor_name: String, is_boss: bool, point: Vector2, id: String):
	var enemy = LiveMonster.new() if is_boss else preload("res://runtime/seeded_monster.gd").new()
	enemy.actor = actor_name
	enemy.boss = is_boss
	enemy.reward_key = id
	enemy.position = point
	if not is_boss:
		for slot in room().encounters:
			if slot.id == id: enemy.configure(slot)
	add_child(enemy)
	enemies.append(enemy)
	enemy.died.connect(on_live_enemy_died)
	return enemy

func on_live_enemy_died(enemy) -> void:
	if not progress.rewards.has(enemy.reward_key):
		progress.rewards.append(enemy.reward_key)
		player.health = mini(player.MAX_HEALTH,player.health+30)
	if enemy.boss:
		progress.boss = "defeated"
		message = "Sovereign fallen. E at the eastern memorial to complete your expedition."

func on_player_strike(local_area: Rect2, damage: int, knockback: float) -> void:
	if session.location != "field" or player.suspended: return
	var area := Rect2(player.position+local_area.position,local_area.size)
	if damage != 35 and sword_source.get("serial",-1) != player.attack_serial:
		sword_source = {"serial":player.attack_serial,"rect":area,"ticks":10,"damage":damage}
	if current == "crypt" and not progress.sigil and area.intersects(Rect2(270,480,64,80)):
		progress.sigil = true
		progress.mutations.append("crypt:amber_seal")
		message = "Amber seal broken. Watchtower road unlocked. E at the lift to open a permanent return."
	for enemy in enemies:
		if strike_targets.get(enemy.get_instance_id(),-1) == player.attack_serial: continue
		if enemy.alive() and area.intersects(Rect2(enemy.position-Vector2(32,84),Vector2(64,84))):
			enemy.take_damage(damage,knockback)
			strike_targets[enemy.get_instance_id()] = player.attack_serial

func chunk_id_at(_x: float) -> String:
	return current

func refresh_chunks() -> void:
	pass

func stone() -> Dictionary:
	if nearby(Vector2(room().landmark_slot,560)): return {"id":current+"_stone","position":[room().landmark_slot,560]}
	return {}

func passage() -> Dictionary:
	for p in room().passages:
		if nearby(Vector2(p.anchor[0],p.anchor[1])): return p
	return {}

func interaction_prompt() -> String:
	if session.location == "camp": return super.interaction_prompt()
	if progress.complete and current == "boss" and player.position.x > room().dimensions[0]-190: return "SEEDED WORLD COMPLETE — all return routes remain open"
	var p := passage()
	if not p.is_empty():
		if p.lock == "sigil" and (not progress.sigil or not progress.shortcut): return "Road sealed — break the catacomb seal and activate its lift"
		if p.lock == "shortcut" and not progress.shortcut: return "E: activate Rootbound lift" if current == "crypt" else "Lift dormant — activate from the catacomb"
		return "E: "+p.title+" → "+Graph.space(world,p.target).title
	if current == "boss" and player.position.x > room().dimensions[0]-190:
		return "E: dedicate the memorial" if progress.boss == "defeated" else "Defeat the Sovereign"
	if current == "crypt" and absf(player.position.x-300)<90 and not progress.sigil: return "F: break amber seal — unlock Sovereign road"
	if absf(player.position.x-room().reward_slot)<42 and not progress.rewards.has(current+":cache"): return "E: claim wayfarer cache — heal 12 (once)"
	return super.interaction_prompt()

func interact() -> void:
	if player.dead or session.transition.target != "" or session.transition.cooldown > 0: return
	if session.location == "camp":
		if nearby(CampView.HEARTH):
			session.bound_rest = {"location":"camp","position":[CampView.HEARTH_APPROACH.x,CampView.HEARTH_APPROACH.y],"id":"camp_hearth"}
			session.camp_state.rests += 1
			player.retry()
			for id in progress.encounters.keys():
				var records: Array = progress.encounters[id]
				if records.any(func(r): return r.health>0 and not r.boss): progress.encounters.erase(id)
			message = "Hearth bound. Unfinished encounters renewed."
		else: super.interact()
		return
	var p := passage()
	if not p.is_empty():
		if p.lock == "sigil" and (not progress.sigil or not progress.shortcut): return
		if p.lock == "shortcut" and not progress.shortcut:
			if current != "crypt": return
			progress.shortcut = true
			progress.mutations.append("crypt:rootbound_lift")
			message = "Rootbound lift activated. Catacomb ↔ Mourning Approach now open."
			return
		if not progress.opened.has(p.id): progress.opened.append(p.id)
		if not progress.opened.has(p.reverse): progress.opened.append(p.reverse)
		var destination := Graph.space(world,p.target)
		for reverse in destination.passages:
			if reverse.id == p.reverse:
				pending_space = p.target
				pending_arrival = Vector2(reverse.arrival[0],reverse.arrival[1])
		start_transition("passage")
		return
	if current == "boss" and player.position.x > room().dimensions[0]-190 and progress.boss == "defeated":
		progress.complete = true
		reached_exit = true
		message = "SEEDED WORLD COMPLETE — Sovereign fallen. Your world and return routes remain open."
		return
	if absf(player.position.x-room().reward_slot)<42 and not progress.rewards.has(current+":cache"):
		progress.rewards.append(current+":cache")
		player.health = mini(player.MAX_HEALTH,player.health+12)
		message = "Wayfarer cache claimed. The supplies will not return."
		return
	var point := stone()
	if not point.is_empty() and session.bound_rest.id != point.id:
		bound_space = current
		field_space = current
		session.bound_rest = {"location":"field","position":point.position.duplicate(),"id":point.id}
		session.field_rest = point.position.duplicate()
		player.health = player.MAX_HEALTH
		message = "Stone bound. E again: Castle Refuge."
		return
	if not point.is_empty(): field_space = current
	super.interact()

func start_transition(target: String, from_death: bool = false) -> void:
	super.start_transition(target,from_death)
	if session.transition.target != "": sword_source.clear()

func switch_location(target: String, destination: Vector2) -> void:
	if target == "passage":
		present_space(pending_space)
		session.location = "field"
		player.position = pending_arrival
		player.velocity = Vector2.ZERO
		for enemy in enemies: enemy.suspended = true
	elif target == "camp":
		super.switch_location(target,destination)
		dispose_field()
	else:
		present_space(bound_space if death_transition and session.bound_rest.location == "field" else field_space)
		super.switch_location("field",destination)
	player.get_node("Camera2D").force_update_scroll()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player): return
	if death_time>=0:
		death_time -= delta
		if death_time<=0:
			death_time = -1
			start_transition(session.bound_rest.location,true)
	update_transition(delta)
	if session.transition.target == "":
		if session.location == "field" and not player.dead:
			region_ticks += delta*60
			while region_ticks >= 1:
				region_ticks -= 1
				if not sword_source.is_empty():
					on_player_strike(Rect2(sword_source.rect.position-player.position,sword_source.rect.size),sword_source.damage,0)
					sword_source.ticks -= 1
					if sword_source.ticks <= 0: sword_source.clear()
		player.position.x = clampf(player.position.x,32,(CampView.WIDTH if session.location == "camp" else room().dimensions[0])-32)
		if Input.is_action_just_pressed("interact"): interact()
		var prompt := interaction_prompt()
		if prompt != "": message = prompt
	hud.text = "WARRIOR %d / 150 HP · Seed %s\n%s\nF sword · E passage/rest · F5 save / F9 load\n%s" % [player.health,world.seed,"Castle Refuge" if session.location == "camp" else room().title,objective_text()]
	message_label.text = message
	for view in views.values(): view.apply_mutations(progress)
	boss_bar.visible = false
	boss_label.visible = false
	for enemy in enemies:
		if enemy.boss and enemy.alive():
			progress.boss = "active"
			boss_bar.visible = true
			boss_label.visible = true
			boss_bar.value = enemy.health

func record() -> Dictionary:
	remember_enemies()
	return {"schema_version":1,"seed":world.seed,"generator_version":Graph.VERSION,"content_version":Graph.CONTENT,"world_hash":Graph.canonical(world).sha256_text(),"active_id":current,"player_position":[player.position.x,player.position.y],"location":session.location,"bound_rest":session.bound_rest,"bound_space":bound_space,"field_space":field_space,"field_rest":session.field_rest,"camp_state":session.camp_state,"progress":progress.duplicate(true)}

func numeric_array(value: Variant, size: int) -> bool:
	if not value is Array or value.size()!=size: return false
	for n in value:
		if not (n is int or n is float) or not is_finite(float(n)): return false
	return true

func valid_record(data: Dictionary) -> bool:
	if data.get("schema_version") != 1 or data.get("generator_version") != Graph.VERSION or data.get("content_version") != Graph.CONTENT or not data.get("seed") is String: return false
	var rebuilt := Graph.generate(data.seed)
	if data.get("world_hash") != Graph.canonical(rebuilt).sha256_text(): return false
	for name in ["active_id","field_space","bound_space"]:
		if not data.get(name) is String or Graph.space(rebuilt,data[name]).is_empty(): return false
	if data.get("location") not in ["field","camp"] or not numeric_array(data.get("player_position"),2) or not numeric_array(data.get("field_rest"),2): return false
	if not data.get("bound_rest") is Dictionary or not data.get("camp_state") is Dictionary or not data.get("progress") is Dictionary: return false
	if data.bound_rest.get("location") not in ["field","camp"] or not numeric_array(data.bound_rest.get("position"),2) or not data.bound_rest.get("id") is String: return false
	if not Graph.safe(data.field_rest,Graph.space(rebuilt,data.field_space)): return false
	if data.bound_rest.location == "field" and not Graph.safe(data.bound_rest.position,Graph.space(rebuilt,data.bound_space)): return false
	for name in ["visits","rests","conversations"]:
		if not (data.camp_state.get(name) is int or data.camp_state.get(name) is float) or data.camp_state[name]<0: return false
	var state: Dictionary = data.progress
	for name in ["discovered","landmarks","opened","rewards","mutations"]:
		if not state.get(name) is Array: return false
		for id in state[name]:
			if not id is String: return false
	for name in ["sigil","shortcut","complete"]:
		if not state.get(name) is bool: return false
	if state.get("boss") not in ["unseen","active","defeated"] or not state.get("encounters") is Dictionary: return false
	if state.complete and (state.boss!="defeated" or not state.sigil or not state.shortcut or not state.rewards.has("sovereign")): return false
	if state.boss == "defeated" and state.encounters.has("boss"):
		if not state.encounters.boss is Array: return false
		for enemy in state.encounters.boss:
			if not enemy is Dictionary or enemy.get("health",-1) != 0: return false
	if state.sigil != state.mutations.has("crypt:amber_seal") or state.shortcut != state.mutations.has("crypt:rootbound_lift"): return false
	for id in state.mutations:
		if id not in ["crypt:amber_seal","crypt:rootbound_lift"]: return false
	var reward_ids := []
	for space in rebuilt.spaces:
		reward_ids.append(space.id+":cache")
		for slot in space.encounters: reward_ids.append(slot.id)
	for id in state.rewards:
		if not reward_ids.has(id): return false
	for id in state.discovered:
		if Graph.space(rebuilt,id).is_empty(): return false
	for id in state.landmarks:
		if not id.ends_with("_stone") or Graph.space(rebuilt,id.trim_suffix("_stone")).is_empty(): return false
	for id in state.opened:
		var found := false
		for space in rebuilt.spaces:
			for p in space.passages:
				if p.id == id: found = true
		if not found: return false
	for id in state.encounters:
		var space := Graph.space(rebuilt,id)
		if space.is_empty() or not state.encounters[id] is Array: return false
		for enemy in state.encounters[id]:
			if not enemy is Dictionary or not enemy.get("actor") is String or not enemy.get("boss") is bool or not enemy.get("reward_key") is String: return false
			var slot_found := false
			for slot in space.encounters:
				if slot.id == enemy.reward_key and slot.actor == enemy.actor and slot.boss == enemy.boss: slot_found = true
			if not enemy.boss:
				if enemy.get("ecology","local") not in ["local","aggro","returning"]: return false
				for key in ["patrol_direction","tick_accumulator"]:
					if enemy.has(key) and (not (enemy[key] is int or enemy[key] is float) or not is_finite(float(enemy[key]))): return false
			if not slot_found or enemy.get("state") not in ["idle","run","attack","hurt","death"]: return false
			for key in ["health","state_time","dead_time","attack_cooldown","facing","windup","recovery","hit_stun","attack_timer","attack_count","age"]:
				if not (enemy.get(key) is int or enemy.get(key) is float) or not is_finite(float(enemy[key])): return false
			if enemy.health<0 or enemy.health>(240 if enemy.boss else 44): return false
			for key in ["position","home","velocity"]:
				if not numeric_array(enemy.get(key),2): return false
			if not numeric_array(enemy.get("telegraph"),4) or not enemy.get("sources") is Array: return false
			for source in enemy.sources:
				if not source is Dictionary or not numeric_array(source.get("rect"),4) or not numeric_array(source.get("velocity"),2) or not source.get("hit") is bool: return false
				for key in ["damage","ticks"]:
					if not (source.get(key) is int or source.get(key) is float) or not is_finite(float(source[key])) or source[key]<0: return false
	var p: Array = data.player_position
	var bounds := Rect2(16,0,2200-32,600) if data.location == "camp" else Rect2(16,0,Graph.space(rebuilt,data.active_id).dimensions[0]-32,720)
	if not bounds.has_point(Vector2(p[0],p[1])): return false
	if data.location == "field":
		var body := Rect2(p[0]-16,p[1]-64,32,64)
		for solid in Graph.space(rebuilt,data.active_id).collision:
			if solid.get("one_way",false): continue
			var r: Array = solid.rect
			if body.intersects(Rect2(r[0],r[1],r[2],r[3])): return false
	return true

func save_game() -> void:
	save_to(RECORD)

func save_to(path: String) -> void:
	if session.transition.target != "": return
	if FileAccess.file_exists(path):
		var json := JSON.new()
		var old: Variant = null
		if json.parse(FileAccess.get_file_as_string(path)) == OK: old = json.data
		if old is Dictionary and valid_record(old): DirAccess.copy_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path(path+".bak"))
	message = "Seeded expedition saved." if SaveStore.write(record(),path) == OK else "Save failed."

func load_game() -> void:
	load_from(RECORD)

func load_from(source: String) -> void:
	for path in [source,source+".bak"]:
		if not FileAccess.file_exists(path): continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) != OK: continue
		var data = json.data
		if data is Dictionary and valid_record(data):
			begin(data.seed,data)
			message = "Seeded expedition restored."
			return
	message = "No compatible seeded expedition record."

func reset_game() -> void:
	SaveStore.reset(RECORD)
	begin(world.seed)

func objective_text() -> String:
	if progress.complete: return "Expedition complete"
	if not progress.sigil: return "Find and break the catacomb amber seal"
	if not progress.shortcut: return "Activate the catacomb Rootbound lift"
	if progress.boss != "defeated": return "Watchtower → defeat the Sovereign"
	return "Dedicate the eastern Sovereign memorial"

func update_transition(delta: float) -> void:
	var target: String = session.transition.target
	super.update_transition(delta)
	if target == "passage" and session.transition.target == "": message = "Arrived: "+room().title
