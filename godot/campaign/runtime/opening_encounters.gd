extends Node
const Enemy = preload("res://campaign/runtime/campaign_enemy.gd")
const Roster = preload("res://content/campaign/zerie_roster.gd")
const Catalog = preload("res://content/campaign/campaign_catalog.gd")
var router: Node
var state: RefCounted
var enemies: Array = []
var claims := {}
func configure(route: Node, campaign_state: RefCounted, events: Node) -> void:
	router = route
	state = campaign_state
	events.location_changed.connect(location)
	router.player.strike_opened.connect(strike)
	location(state.data.location.area,state.data.location.anchor)
func location(area: String, _anchor: String) -> void:
	enemies.clear()
	claims.clear()
	if area != Catalog.FRONTIER: return
	for entry in Roster.ORCS:
		var enemy := Enemy.new()
		enemy.actor = entry.actor
		enemy.name = entry.actor.replace(" ","")
		enemy.reward_key = entry.id
		enemy.position = entry.position
		enemy.patrol_bounds = entry.bounds
		router.area.add_child(enemy)
		var saved: Dictionary = state.data.encounters.get(entry.id,{})
		if not saved.is_empty():
			enemy.position = Vector2(saved.position[0],saved.position[1])
			enemy.health = saved.health
			if enemy.health == 0:
				enemy.state = "death"
				enemy.state_time = 1
				enemy.collision_layer = 0
		enemies.append(enemy)
func capture_state() -> void:
	for enemy in enemies:
		if is_instance_valid(enemy): state.data.encounters[enemy.reward_key] = {"health":enemy.health,"position":[enemy.position.x,enemy.position.y]}
func strike(rect: Rect2, damage: int, knockback: float) -> void:
	if router.busy: return
	var world := Rect2(router.player.position+rect.position,rect.size)
	for enemy in enemies:
		if not is_instance_valid(enemy) or not enemy.alive(): continue
		var claim: String = "%s:%d" % [enemy.reward_key,router.player.attack_serial]
		if claims.has(claim): continue
		if world.intersects(Rect2(enemy.position-Vector2(14,36),Vector2(28,36))):
			enemy.take_damage(damage,knockback)
			claims[claim] = true
func _exit_tree() -> void:
	router = null
	state = null
	enemies.clear()
