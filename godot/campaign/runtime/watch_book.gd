extends Node

const Orders = preload("res://content/campaign/watch_orders.gd")
const Quarry = preload("res://campaign/runtime/watch_quarry.gd")
const Store = preload("res://model/save_store.gd")
const BOOK := "Harl’s watch book"

var world: Node2D
var selected := 0
var signed_order := -1
var finished: Array = []
var fallen: Array = []
var creatures: Array[CharacterBody2D] = []
var browsing := false
var golem: CharacterBody2D
var golem_challenged := false

func available() -> bool:
	return world.camp != null and world.camp.reported_signal and world.hunt.turned_in

func notice() -> String:
	if not available():
		return ""
	if signed_order < 0:
		return "Harl keeps hunting orders at the west gate." if finished.size() < Orders.ORDERS.size() else "All eight seals hang in the Refuge watchroom."
	var order: Dictionary = Orders.ORDERS[signed_order]
	if fallen.has(order.tracks.size() - 1):
		return "Take %s to Harl at Castle Refuge." % order.proof
	return "%s • %s\n%s" % [order.name, order.area, order.trail]

func entry() -> String:
	var line := notice()
	if line == "":
		return ""
	for index in finished:
		var order: Dictionary = Orders.ORDERS[index]
		line += "\n\n" + str(order.name) + " — " + str(order.ending)
	return line

func harl() -> Node2D:
	if not world.in_camp or not available():
		return null
	var speaker: Node2D = world.camp.nearest_villager(world.player)
	if speaker != null and speaker.identity.anchor == "watch":
		return speaker
	return null

func show_page(speaker: Node2D) -> void:
	var order: Dictionary = Orders.ORDERS[selected]
	world.camp.show_dialogue(speaker, "%s · %s\n%s\n[Tab] Next writ     [E] Take this hunt" % [order.name, order.area, order.trail])
	# Harl reads the orders sent by the Templar who rode the winter road.
	var portrait: AtlasTexture = world.camp.dialogue_portrait.texture
	portrait.atlas = load("res://assets/vendor-runtime/relief-crews/Knight Templar/Knight Templar_Idle.png")
	portrait.region = Rect2(43, 39, 15, 15)
	world.camp.dialogue_name.text = "Winter Watch"
	world.camp.dialogue_role.text = "Signed hunting writ"

func cycle() -> bool:
	var speaker := harl()
	if not browsing or speaker == null or world.camp.active_speaker != speaker:
		return false
	next_available()
	show_page(speaker)
	return true

func next_available() -> void:
	for index in Orders.ORDERS.size():
		selected = (selected + 1) % Orders.ORDERS.size()
		if not finished.has(selected):
			return

func interact() -> bool:
	var speaker := harl()
	if speaker == null:
		browsing = false
		return false
	if signed_order >= 0:
		var order: Dictionary = Orders.ORDERS[signed_order]
		if fallen.has(order.tracks.size() - 1):
			finished.append(signed_order)
			signed_order = -1
			fallen.clear()
			world.camp.has_dressing = true
			world.player.health = world.player.MAX_HEALTH
			world.sound.cue("rest")
			world.camp.show_dialogue(speaker, str(order.ending) + " I put your seal in the book. Take fresh linen.")
		else:
			world.camp.show_dialogue(speaker, order.trail)
	elif finished.size() == Orders.ORDERS.size():
		world.camp.show_dialogue(speaker, "Eight seals. Sit a while. There's room by the stove.")
	elif browsing and world.camp.active_speaker == speaker:
		signed_order = selected
		browsing = false
		world.camp.show_dialogue(speaker, "Bring me %s. The trail is in your journal." % Orders.ORDERS[selected].proof)
	else:
		if finished.has(selected):
			next_available()
		browsing = true
		show_page(speaker)
	return true

func enter_field() -> void:
	browsing = false
	clear_field()
	if signed_order < 0:
		return
	var order: Dictionary = Orders.ORDERS[signed_order]
	if fallen.has(order.tracks.size() - 1):
		return
	var origin := Vector2.ZERO
	if order.area == "Dusk Ruins":
		origin = world.DUSK_ORIGIN
	elif order.area != "Frontier Woodland":
		origin = world.extension.areas[world.extension.titles.find(order.area)].global_position
	for i in order.tracks.size():
		if fallen.has(i):
			continue
		var track: Array = order.tracks[i]
		var creature := Quarry.new()
		creature.process_mode = Node.PROCESS_MODE_PAUSABLE
		creature.actor = track[0]
		creature.position = origin + Vector2(track[1], track[2])
		creature.marked = i == order.tracks.size() - 1
		if creature.actor in Quarry.FLIERS:
			creature.flight_route.append(creature.position)
			for waypoint: Array in track[3]:
				creature.flight_route.append(origin + Vector2(waypoint[0], waypoint[1]))
		else:
			creature.patrol_bounds = Vector2(track[3][0], track[3][1]) + Vector2.ONE * origin.x
		creature.died.connect(record_quarry.bind(i))
		creature.attack_warned.connect(func(): world.sound.cue("enemy_tell"))
		if creature.is_golem_duel():
			golem = creature
		world.add_child(creature)
		creatures.append(creature)

func record_quarry(_enemy: Node, index: int) -> void:
	if fallen.has(index):
		return
	fallen.append(index)
	var order: Dictionary = Orders.ORDERS[signed_order]
	if index == order.tracks.size() - 1:
		world.latest_clue = "Recovered %s. Return to Harl." % order.proof
		world.message_time = 6
		world.sound.cue("checkpoint")

func update_golem() -> void:
	if not is_instance_valid(golem) or world.in_camp or world.player.dead or not golem.alive():
		golem_challenged = false
		return
	var distance: float = golem.position.distance_to(world.player.position)
	if golem_challenged:
		golem_challenged = distance < 410
	elif distance < 345 and (golem.tracking_ticks > 0 or golem.windup > 0 or golem.health < golem.max_health):
		golem_challenged = true

func clear_field() -> void:
	golem_challenged = false
	golem = null
	for creature in creatures:
		creature.set_physics_process(false)
		creature.hide()
		creature.collision_layer = 0
		creature.queue_free()
	creatures.clear()

func snapshot() -> Dictionary:
	return {"signed": signed_order, "finished": finished.duplicate(), "fallen": fallen.duplicate()}

static func indices(value: Variant, limit: int) -> bool:
	if not value is Array or value.size() > limit:
		return false
	var seen := {}
	for index in value:
		if not Store.integer(index, 0, limit - 1) or seen.has(int(index)):
			return false
		seen[int(index)] = true
	return true

static func valid(data: Variant) -> bool:
	if not data is Dictionary or not Store.integer(data.get("signed"), -1, Orders.ORDERS.size() - 1):
		return false
	var current := int(data.signed)
	if not indices(data.get("finished"), Orders.ORDERS.size()) or current in data.finished:
		return false
	return indices(data.get("fallen"), 0 if current < 0 else Orders.ORDERS[current].tracks.size())

func restore(data: Dictionary) -> void:
	clear_field()
	signed_order = int(data.get("signed", -1))
	finished = data.get("finished", []).map(func(i): return int(i))
	fallen = data.get("fallen", []).map(func(i): return int(i))
	browsing = false
	if not world.in_camp:
		enter_field()
