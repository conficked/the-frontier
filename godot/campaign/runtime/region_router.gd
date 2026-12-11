extends Node
const Catalog = preload("res://content/campaign/campaign_catalog.gd")
const ACTOR_Z := 0
var state: RefCounted
var events: Node
var player: CharacterBody2D
var host: Node2D
var area: Node2D
var curtain: ColorRect
var camera: Camera2D
var busy := false
var cooldown := 0.0
var entries: Dictionary
var encounters: Node
func configure(owner_node: Node2D, actor: CharacterBody2D, campaign_state: RefCounted, bus: Node) -> void:
	host = owner_node
	player = actor
	state = campaign_state
	events = bus
	entries = Catalog.index(Catalog.records())
	camera = Camera2D.new()
	camera.name = "Camera2D"
	camera.position.y = -210
	camera.limit_left = 0
	camera.limit_right = 0
	camera.limit_top = -60
	camera.limit_bottom = 540
	player.add_child(camera)
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	curtain = ColorRect.new()
	curtain.color = Color(0.015,0.02,0.025,0)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(curtain)
	install(state.data.location.area, state.data.location.anchor, false)
	player.position = Vector2(state.data.location.position[0],state.data.location.position[1])
	camera.reset_smoothing()
func install(area_id: String, anchor: String, update_state: bool = true) -> bool:
	if not entries.has(area_id) or not entries[area_id].has("anchors") or not entries[area_id].anchors.has(anchor): return false
	var scene: Resource = load(entries[area_id].scene)
	if not scene is PackedScene: return false
	var next_area: Node = scene.instantiate()
	if not next_area is Node2D:
		next_area.free()
		return false
	var p: Array = entries[area_id].anchors[anchor]
	if update_state and not state.locate(area_id,anchor,Vector2(p[0],p[1])):
		next_area.free()
		return false
	if encounters != null: encounters.capture_state()
	if area != null:
		host.remove_child(area)
		area.queue_free()
	area = next_area
	host.add_child(area)
	var bounds: Array = entries[area_id].bounds
	camera.limit_left = int(bounds[0])
	camera.limit_right = int(bounds[0]+bounds[2])
	var world_bounds := Rect2(bounds[0],-60,bounds[2],600)
	if area.get_script().resource_path.ends_with("authored_set1_module.gd") or area.get_script().resource_path.ends_with("original_set1_module.gd"):
		world_bounds = area.WORLD_BOUNDS
	camera.limit_top = int(world_bounds.position.y)
	camera.limit_bottom = int(world_bounds.end.y)
	player.step_height = 20.0 if area.get_script().resource_path.ends_with("authored_set1_module.gd") else 0.0
	player.floor_snap_length = player.step_height + 2 if player.step_height > 0 else 1.0
	player.z_index = ACTOR_Z
	player.position = Vector2(p[0],p[1])
	clear_actions()
	camera.reset_smoothing()
	events.location_changed.emit(area_id,anchor)
	return true
func clear_actions() -> void:
	player.velocity = Vector2.ZERO
	player.combo_buffer = false
	player.combo_timer = 0
	player.combo_stage = 0
	player.attack_time = 0
	player.mobility_timer = 0
	player.rushing = false
	player.climbing = false
	player.secondary_cooldown = 0
	player.roll_cooldown = 0
	player.invulnerable = 0
	player.drop_timer = 0
	player.movement_factor = 1
	player.strike_emitted = false
	player.set_animation("idle",true)
	player.animate(0)
func _physics_process(delta: float) -> void:
	cooldown = maxf(0,cooldown-delta)
	if not busy and Input.is_action_just_pressed("interact"):
		if not request(Catalog.GATE) and not request(Catalog.EAST_GATE): player.secondary()
func request(connection_id: String) -> bool:
	if busy or cooldown > 0 or player.dead or player.suspended or not entries.has(connection_id): return false
	var c: Dictionary = entries[connection_id]
	if not c.has("source"): return false
	var current: String = state.data.location.area
	var reverse: bool = current == c.destination
	if current != c.source and not reverse: return false
	if reverse and c.directionality != "bidirectional": return false
	if not state.satisfies(c.requirements): return false
	var from_anchor: String = c.destination_anchor if reverse else c.source_anchor
	var from: Array = entries[current].anchors[from_anchor]
	if player.position.distance_to(Vector2(from[0],from[1])) > 64: return false
	busy = true
	player.suspended = true
	clear_actions()
	events.transition_started.emit(connection_id)
	cross(connection_id, c.source if reverse else c.destination, c.source_anchor if reverse else c.destination_anchor, current, from_anchor)
	return true
func cross(connection_id: String, destination: String, anchor: String, source: String, source_anchor: String) -> void:
	var fade := create_tween()
	fade.tween_property(curtain,"color:a",1.0,0.18)
	await fade.finished
	var arrived := install(destination,anchor)
	if not arrived:
		install(source,source_anchor)
		events.transition_failed.emit(connection_id,"Destination scene unavailable; returned to departure anchor")
	await get_tree().create_timer(0.06).timeout
	var reveal := create_tween()
	reveal.tween_property(curtain,"color:a",0.0,0.18)
	await reveal.finished
	cooldown = entries[connection_id].cooldown
	player.suspended = false
	busy = false
	if arrived: events.transition_finished.emit(connection_id)
func snapshot() -> Dictionary:
	if busy or player.dead: return {}
	if encounters != null: encounters.capture_state()
	var result: Dictionary = state.data.duplicate(true)
	result.character.health = player.health
	result.character.facing = player.facing
	result.location.position = [player.position.x,player.position.y]
	return result
func _exit_tree() -> void:
	state = null
	events = null
	player = null
	host = null
