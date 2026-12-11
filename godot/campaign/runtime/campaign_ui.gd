extends CanvasLayer
const Catalog = preload("res://content/campaign/campaign_catalog.gd")
const Save = preload("res://campaign/runtime/campaign_save.gd")
var router: Node
var state: RefCounted
var events: Node
var label: Label
var health_label: Label
var save_path := Save.PATH
func configure(route: Node, campaign_state: RefCounted, bus: Node) -> void:
	router = route
	state = campaign_state
	events = bus
	label = Label.new()
	label.position = Vector2(18,16)
	label.add_theme_color_override("font_shadow_color",Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x",2)
	label.add_theme_constant_override("shadow_offset_y",2)
	add_child(label)
	health_label = Label.new()
	health_label.position = Vector2(18,92)
	health_label.add_theme_color_override("font_shadow_color",Color.BLACK)
	health_label.add_theme_constant_override("shadow_offset_y",2)
	add_child(health_label)
	events.location_changed.connect(location)
	events.transition_failed.connect(func(_id: String, reason: String): label.text += "\n" + reason)
	events.saved.connect(func(_path: String): label.text += "\nCampaign saved")
	events.save_failed.connect(func(reason: String): label.text += "\n" + reason)
	location(state.data.location.area,state.data.location.anchor)
func location(area_id: String, _anchor: String) -> void:
	label.text = "CAMPAIGN · " + ("CASTLE REFUGE" if area_id == Catalog.REFUGE else "FRONTIER · WOODLAND ROAD") + "\nA/D move · Space jump · F sword · Q roll · E gate · F5 save · Esc title\nExplore the woodland ridge. Deep routes and quests are still to come."
func save_campaign() -> Error:
	var outcome := Save.commit(router.snapshot(), save_path)
	if outcome.kind == Save.Kind.WRITTEN:
		state.replace(outcome.snapshot)
		events.saved.emit(save_path)
	else:
		events.save_failed.emit(outcome.message)
	return outcome.error
func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("save"):
		save_campaign()
	elif event.is_action_pressed("pause") and not router.busy:
		if save_campaign() == OK: get_tree().change_scene_to_file("res://main.tscn")
func _exit_tree() -> void:
	router = null
	state = null
	events = null
func _process(_delta: float) -> void:
	if router != null and is_instance_valid(router.player): health_label.text = "Knight · %d / 150 HP" % router.player.health
