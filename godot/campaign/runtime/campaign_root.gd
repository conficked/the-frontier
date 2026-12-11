extends Node2D
const Player = preload("res://campaign/runtime/campaign_player.gd")
const Catalog = preload("res://content/campaign/campaign_catalog.gd")
const State = preload("res://campaign/runtime/campaign_state.gd")
const Save = preload("res://campaign/runtime/campaign_save.gd")
const Events = preload("res://campaign/runtime/campaign_events.gd")
const Router = preload("res://campaign/runtime/region_router.gd")
const UI = preload("res://campaign/runtime/campaign_ui.gd")
const Audio = preload("res://campaign/runtime/campaign_audio.gd")
const SAVE_FAMILY := Catalog.SAVE_FAMILY
const LOCATION := "Castle Refuge"
const FRONTIER := "Frontier"
const WIDTH := 2200.0
var player: CharacterBody2D
var state: RefCounted
var events: Node
var router: Node
var ui: CanvasLayer
var audio: Node
var encounters: Node
var recovering := false
var resume := true
var save_path := Save.PATH
func _ready() -> void:
	assert(Catalog.validate(Catalog.records()).is_empty(), "Invalid campaign catalog")
	state = State.new()
	if resume:
		var saved := Save.read(save_path)
		if not saved.is_empty(): state.replace(saved)
	events = Events.new()
	add_child(events)
	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.health = int(state.data.character.health)
	player.facing = float(state.data.character.facing)
	router = Router.new()
	add_child(router)
	ui = UI.new()
	add_child(ui)
	ui.save_path = save_path
	ui.configure(router,state,events)
	audio = Audio.new()
	add_child(audio)
	audio.configure(events)
	router.configure(self,player,state,events)
	encounters = preload("res://campaign/runtime/opening_encounters.gd").new()
	add_child(encounters)
	encounters.configure(router,state,events)
	router.encounters = encounters
	player.died.connect(recover)
	events.state_loaded.emit(state.data.location.area)

func _physics_process(_delta: float) -> void:
	if player == null or router == null or router.busy or recovering:
		return
	var bounds: Array = router.entries[state.data.location.area].bounds
	if player.position.y > float(bounds[1] + bounds[3]) + 48:
		recover()

func recover() -> void:
	if recovering or router.busy:
		return
	recovering = true
	player.suspended = true
	await get_tree().create_timer(0.8).timeout
	encounters.capture_state()
	player.retry()
	router.install(Catalog.REFUGE,"hearth")
	player.suspended = false
	recovering = false
