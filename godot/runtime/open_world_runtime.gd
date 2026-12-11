extends Node2D
const Descriptor = preload("res://model/open_world_descriptor.gd")
const Generator = preload("res://model/open_world_generator.gd")
const Validator = preload("res://model/world_validator.gd")
const Streamer = preload("res://runtime/world_streamer.gd")
const Player = preload("res://runtime/player.gd")
var descriptor: Dictionary
var streamer: Node2D
var player: CharacterBody2D
var encounters: Node2D
var camera: Camera2D
const Save = preload("res://runtime/open_world_save.gd")
var save_path := Save.PATH
var last_save_result := {}
var bound_rest := {}
var camp_counters := {"visits":0,"rests":0}
var applying_save := false
var begun := false
var seed_text := "cruel-world"
var discoveries: Dictionary[String, bool] = {}
var field_rest_armed := false
var transition := ""
var transition_time := 0.0
var transition_midpoint := false
var travel_cooldown := 0.0
var fade: ColorRect
const TRAVEL_DURATION := 0.6
const TRAVEL_COOLDOWN := 0.75

var resume_on_ready := false
func _ready() -> void:
	get_tree().auto_accept_quit = false
	# Scripted test/verifier runs never read or overwrite the player's real save.
	if OS.get_cmdline_args().has("--script") or OS.get_cmdline_args().has("-s"):
		resume_on_ready = false
		if save_path==Save.PATH: save_path = "user://scripted_open_world_expedition.json"
	if not begun: begin(seed_text)
	# Title launches resume the matching seed's save; tests and fixtures start fresh.
	if resume_on_ready: resume_matching_save()

func resume_matching_save() -> Dictionary:
	var found := Save.read(save_path)
	if found.reason=="":
		if found.data.seed!=Descriptor.normalize_seed(seed_text): return {"reason":"seed-mismatch"}
		apply_save(found)
	elif found.reason!="missing" or found.get("backup_reason","missing")!="missing":
		push_warning("Open world save not resumed: primary=%s backup=%s" % [found.reason,found.get("backup_reason","missing")])
	return found

func begin(seed_value: String = "cruel-world") -> void:
	if begun: return
	descriptor = Generator.generate(seed_value)
	var validation = Validator.validate(descriptor)
	if (validation is Array and not validation.is_empty()) or (validation is Dictionary and not validation.get("valid", validation.get("ok", false))):
		push_error("Open world rejected: %s" % str(validation))
		return
	Descriptor.seal(descriptor)
	begun = true
	bound_rest = {"location":"field","id":"continuous-v1:field-stone","position":[float(descriptor.entry.position[0]),float(descriptor.entry.position[1])]}
	build_boundaries()
	mutation_overlay=preload("res://model/world_mutations.gd").empty(descriptor)
	streamer = Streamer.new()
	streamer.name = "WorldStreamer"
	add_child(streamer)
	streamer.setup(descriptor)
	streamer.mutation_overlay=mutation_overlay
	var entry: Array = descriptor.entry.position
	streamer.update_windows(Vector2(entry[0], entry[1]))
	player = Player.new()
	player.name = "Player"
	player.position = Vector2(entry[0], entry[1]-2)
	add_child(player)
	player.add_to_group("warrior")
	encounters = preload("res://runtime/world_encounters.gd").new()
	add_child(encounters)
	encounters.setup(descriptor)
	player.strike_opened.connect(on_player_strike)
	camera = Camera2D.new()
	camera.name = "GlobalCamera"
	camera.position = Vector2(0,-110)
	camera.position_smoothing_enabled = false
	camera.limit_left = int(descriptor.world_bounds[0])
	camera.limit_top = int(descriptor.world_bounds[1])-540
	camera.limit_right = int(descriptor.world_bounds[0]+descriptor.world_bounds[2])
	camera.limit_bottom = int(descriptor.world_bounds[1]+descriptor.world_bounds[3])+270
	player.add_child(camera)
	camera.make_current()

func _physics_process(_delta: float) -> void:
	travel_cooldown=maxf(0.0,travel_cooldown-_delta)
	if transition!="":
		advance_transition(_delta)
		return
	if begun and not in_camp and player.position.distance_to(Vector2(descriptor.entry.position[0],descriptor.entry.position[1]))>72: field_rest_armed=false
	if begun and player != null and player.dead: respawn_at_bound_rest()
	if begun and player != null: update_ecology_hud()
	if begun and player != null and not in_camp:
		streamer.update_windows(player.global_position, player.velocity, streamer.current_supports(player))
		encounters.update_windows(player.global_position,streamer.simulation_ids)

func _input(event: InputEvent) -> void:
	if player == null: return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE:
		quit_with_save()
		return
	if player.dead or transition!="" or travel_cooldown>0: return
	if event.is_action_pressed("interact"):
		if in_camp:
			if player.position.distance_to(camp.position+Camp.DEPARTURE)<72: request_travel("field")
			else: hearth_rest()
		elif player.position.distance_to(Vector2(descriptor.entry.position[0],descriptor.entry.position[1]))<72:
			if not field_rest_armed: bind_field_rest()
			else: request_travel("camp")
		else:
			activate_shortcut()
			interact_world()
	if event.is_action_pressed("jump") and Input.is_physical_key_pressed(KEY_S):
		player.drop_timer = 0.3
		player.velocity.y = maxf(player.velocity.y,120)
		get_viewport().set_input_as_handled()

func build_boundaries() -> void:
	for x in [-32.0, float(descriptor.world_bounds[2])+32.0]:
		var body := StaticBody2D.new()
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(64,4096)
		shape.shape = box
		body.position = Vector2(x,1024)
		body.add_child(shape)
		add_child(body)
	var floor_body := StaticBody2D.new()
	var floor_shape := CollisionShape2D.new()
	var floor_box := RectangleShape2D.new()
	floor_box.size = Vector2(descriptor.world_bounds[2]+128,64)
	floor_shape.shape = floor_box
	floor_body.position = Vector2(descriptor.world_bounds[2]/2.0,descriptor.world_bounds[3]+32)
	floor_body.add_child(floor_shape)
	add_child(floor_body)

var mutation_overlay: Dictionary
var shortcut_gate: StaticBody2D:
	get:
		return streamer.shortcut_gate() if streamer != null else null

func activate_shortcut() -> void:
	var link: Dictionary=descriptor.links[0]
	if player.position.distance_to(Vector2(link.position[0],link.position[1]))>72 or not player.is_on_floor(): return
	var proposed: Dictionary=mutation_overlay.duplicate(true)
	proposed.records[link.id]={"kind":"opened_shortcut","open":true}
	if not preload("res://model/world_mutations.gd").validate(proposed,descriptor).is_empty(): return
	mutation_overlay=proposed
	streamer.mutation_overlay=mutation_overlay
	streamer.update_windows(player.global_position,player.velocity,streamer.current_supports(player))

const Camp = preload("res://runtime/camp_view.gd")
var camp: Node2D
var field_position := Vector2.ZERO
var in_camp := false
func visit_camp() -> void:
	if in_camp: return
	field_position = player.position
	encounters.visit_camp()
	streamer.visible = false
	streamer.process_mode = Node.PROCESS_MODE_DISABLED
	for chunk in streamer.loaded.values():
		chunk.set_windows(false,false,false)
		chunk.update_modules(false,false,mutation_overlay)
	camp = Camp.new()
	camp.z_index = -1
	camp.position = Vector2(-4096,0)
	add_child(camp)
	player.position = camp.position + Camp.DEPARTURE + Vector2(32,0)
	player.velocity = Vector2.ZERO
	camera.limit_left = -4096
	camera.limit_right = -4096+int(Camp.WIDTH)
	in_camp = true
	camp_counters.visits += 1
	if not applying_save: save_world()
func leave_camp() -> void:
	if not in_camp: return
	remove_child(camp)
	camp.queue_free()
	camp = null
	player.position = field_position
	player.velocity = Vector2.ZERO
	camera.limit_left = 0
	camera.limit_right = int(descriptor.world_bounds[2])
	streamer.process_mode = Node.PROCESS_MODE_INHERIT
	streamer.visible = true
	encounters.leave_camp()
	in_camp = false
	streamer.update_windows(player.position,player.velocity,streamer.current_supports(player))
	if not applying_save: save_world()
func hearth_rest() -> void:
	if not in_camp or player.position.distance_to(camp.position+Camp.HEARTH_APPROACH)>72: return
	encounters.hearth_rest()
	player.retry()
	bound_rest = {"location":"camp","id":"camp_hearth","position":[float(camp.position.x+Camp.HEARTH_APPROACH.x),float(Camp.HEARTH_APPROACH.y)]}
	camp_counters.rests += 1
	save_world()

var ecology_hud: Label
func update_ecology_hud() -> void:
	if ecology_hud == null:
		var layer := CanvasLayer.new()
		add_child(layer)
		ecology_hud = Label.new()
		ecology_hud.position = Vector2(16,16)
		layer.add_child(ecology_hud)
	var prompt := "A/D move · Space jump · F sword"
	if in_camp:
		prompt = "Castle Refuge · E at hearth to rest · E at cart to return"
	elif player.position.distance_to(Vector2(descriptor.entry.position[0],descriptor.entry.position[1]))<72:
		prompt = "Field stone · E travel to Castle Refuge" if field_rest_armed else "Field stone · E bind and heal"
	if not in_camp:
		var earth: Dictionary=preload("res://model/world_mutations.gd").earth(descriptor)
		if not mutation_overlay.records.has(earth.id) and absf(player.position.x-320)<96: prompt="Cracked earth · E break this slab"
		for marker in descriptor.markers:
			if player.position.distance_to(Vector2(marker.position[0],marker.position[1]))<72: prompt="Cave landmark · E record discovery"
	var boss_id: String = descriptor.encounters[-1].id
	var defeated: bool = encounters.states[boss_id].health==0
	ecology_hud.text = "WARRIOR %d / 150 HP · %s\n%s"%[player.health,"Keep guardian defeated" if defeated else "Keep guardian awaits",prompt]

func on_player_strike(area: Rect2, damage: int, knockback: float) -> void:
	area.position += player.position
	encounters.strike(area,damage,knockback)

func interact_world() -> void:
	for marker in descriptor.markers:
		if marker.kind=="cave-landmark" and player.position.distance_to(Vector2(marker.position[0],marker.position[1]))<72:
			discoveries[marker.id]=true
			save_world()
	var earth: Dictionary=preload("res://model/world_mutations.gd").earth(descriptor)
	if earth.is_empty(): return
	var edge: Array=earth.top_edge
	var point := Vector2((edge[0][0]+edge[1][0])/2.0,(edge[0][1]+edge[1][1])/2.0)
	if player.position.distance_to(point)>96 or not player.is_on_floor(): return
	var proposed: Dictionary=mutation_overlay.duplicate(true)
	proposed.records[earth.id]={"kind":"broken_blocker","broken":true}
	if not preload("res://model/world_mutations.gd").validate(proposed,descriptor).is_empty(): return
	mutation_overlay=proposed
	streamer.mutation_overlay=mutation_overlay
	streamer.update_windows(player.position)
	save_world()

func enemy_pressure() -> bool:
	var snapshot: Dictionary=encounters.snapshot()
	for record in snapshot.records.values():
		if record.health>0 and (player.position.distance_to(Vector2(record.position[0],record.position[1]))<600 or (record.ecology=="aggro" and player.position.distance_to(Vector2(record.position[0],record.position[1]))<1000)): return true
	for enemy in encounters.live.values():
		if not enemy.sources.is_empty(): return true
	return false

func request_travel(destination: String) -> bool:
	if transition!="" or travel_cooldown>0 or destination not in ["camp","field"]: return false
	if destination=="camp" and (in_camp or not field_rest_armed or enemy_pressure()): return false
	if destination=="field" and not in_camp: return false
	transition=destination
	transition_time=0.0
	transition_midpoint=false
	player.suspended=true
	player.velocity=Vector2.ZERO
	player.mobility_timer=0.0
	player.rushing=false
	player.climbing=false
	player.attack_time=0.0
	player.combo_buffer=false
	player.state="idle"
	encounters.visit_camp()
	encounters.process_mode=Node.PROCESS_MODE_DISABLED
	if fade==null:
		var layer := CanvasLayer.new()
		layer.layer=100
		add_child(layer)
		fade=ColorRect.new()
		fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		fade.mouse_filter=Control.MOUSE_FILTER_IGNORE
		fade.color=Color(0,0,0,0)
		layer.add_child(fade)
	fade.visible=true
	return true

func advance_transition(delta: float) -> void:
	transition_time=minf(TRAVEL_DURATION,transition_time+delta)
	fade.color.a=minf(1.0,transition_time/(TRAVEL_DURATION/2.0)) if not transition_midpoint else maxf(0.0,(TRAVEL_DURATION-transition_time)/(TRAVEL_DURATION/2.0))
	if not transition_midpoint and transition_time>=TRAVEL_DURATION/2.0:
		fade.color.a=1.0
		applying_save=true
		if transition=="camp": visit_camp()
		else: leave_camp()
		applying_save=false
		transition_midpoint=true
		# Return gets one concealed frame before any movement resumes.
		player.suspended=true
		encounters.paused=true
		return
	if transition_time>=TRAVEL_DURATION:
		transition=""
		fade.visible=false
		player.suspended=false
		encounters.process_mode=Node.PROCESS_MODE_INHERIT
		encounters.paused=in_camp
		travel_cooldown=TRAVEL_COOLDOWN
		save_world()

func bind_field_rest() -> void:
	if in_camp or player.position.distance_to(Vector2(descriptor.entry.position[0],descriptor.entry.position[1]))>72: return
	bound_rest = {"location":"field","id":"continuous-v1:field-stone","position":[float(descriptor.entry.position[0]),float(descriptor.entry.position[1])]}
	player.retry()
	field_rest_armed=true
	save_world()

func save_world(path: String = "") -> Dictionary:
	if transition!="": return {"reason":"transition-in-progress"}
	last_save_result = Save.write(self,save_path if path.is_empty() else path)
	return last_save_result

func load_world(path: String = "") -> Dictionary:
	var result := Save.read(save_path if path.is_empty() else path)
	if result.reason!="": return result
	apply_save(result)
	return {"reason":"","source":result.source}

func apply_save(result: Dictionary) -> void:
	applying_save = true
	var data: Dictionary = result.data
	if in_camp: leave_camp()
	# Replace world nodes only after all validation has succeeded.
	for child in get_children():
		remove_child(child)
		child.queue_free()
	begun = false
	ecology_hud = null
	begin(data.seed)
	discoveries.assign(data.discoveries)
	field_rest_armed=false
	transition=""
	fade=null
	travel_cooldown=0.0
	mutation_overlay = data.mutations.duplicate(true)
	streamer.mutation_overlay = mutation_overlay
	encounters.restore(data.ecology)
	field_position = Vector2(data.last_field_position[0],data.last_field_position[1])
	player.position = field_position
	streamer.update_windows(field_position)
	if data.location=="camp": visit_camp()
	player.position = Vector2(data.player_position[0],data.player_position[1])
	bound_rest = {"location":data.bound_rest.location,"id":data.bound_rest.id,"position":[float(data.bound_rest.position[0]),float(data.bound_rest.position[1])]}
	camp_counters = {"visits":int(data.camp_counters.visits),"rests":int(data.camp_counters.rests)}
	if not in_camp:
		streamer.update_windows(player.position)
		encounters.update_windows(player.position,streamer.simulation_ids)
	applying_save = false

func respawn_at_bound_rest() -> void:
	applying_save = true
	# Retain compact encounter state while retiring transient damage sources.
	for id in encounters.live.keys(): encounters.retire(id)
	if bound_rest.location=="camp" and not in_camp: visit_camp()
	elif bound_rest.location=="field" and in_camp: leave_camp()
	player.position = Vector2(bound_rest.position[0],bound_rest.position[1])
	if bound_rest.location=="field": player.position.y -= 2
	player.retry()
	if not in_camp: streamer.update_windows(player.position)
	applying_save = false

func quit_with_save() -> void:
	# Never trap the player in the game: a refused save keeps the prior file and still quits.
	var result := save_world()
	if result.reason!="": push_warning("Open world save refused on quit: %s" % result.reason)
	get_tree().quit()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and begun: quit_with_save()

func _exit_tree() -> void:
	if is_inside_tree(): get_tree().auto_accept_quit = true
