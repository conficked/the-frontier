extends Node2D
const Catalog = preload("res://content/open_world/encounter_catalog.gd")
const Monster = preload("res://runtime/world_monster.gd")
class EncounterState extends RefCounted:
	var health: int
	var position: Vector2
	var home: Vector2
	var ecology: String = "local"
	var direction: float = -1.0
	var facing: float = -1.0
	var velocity: Vector2 = Vector2.ZERO
	var state: String = "idle"
	var state_time: float = 0.0
	var dead_time: float = 0.0
	var attack_cooldown: float = 0.0
	var windup: int = 0
	var recovery: int = 0
	var hit_stun: int = 0
	var attack_timer: int = 60
	var attack_count: int = 0
	var age: int = 0
	var tick_accumulator: float = 0.0
	var telegraph: Rect2 = Rect2()
	func record() -> Dictionary:
		return {"health":health,"position":[position.x,position.y],"home":[home.x,home.y],"ecology":ecology,"direction":direction,"facing":facing,"velocity":[velocity.x,velocity.y],"state":state,"state_time":state_time,"dead_time":dead_time,"attack_cooldown":attack_cooldown,"windup":windup,"recovery":recovery,"hit_stun":hit_stun,"attack_timer":attack_timer,"attack_count":attack_count,"age":age,"tick_accumulator":tick_accumulator,"telegraph":[telegraph.position.x,telegraph.position.y,telegraph.size.x,telegraph.size.y]}
var descriptor: Dictionary
var states: Dictionary = {}
var live: Dictionary = {}
var peak_live := 0
var spawns := 0
var retirements := 0
var paused := false
func setup(world: Dictionary) -> void:
	descriptor = world
	for slot in world.encounters:
		var overlay := EncounterState.new()
		overlay.health = slot.health
		overlay.home = Vector2(slot.position[0],slot.position[1])
		overlay.position = overlay.home
		overlay.facing = slot.facing
		overlay.direction = slot.facing
		states[slot.id] = overlay
func capture(id: String) -> void:
	var enemy = live[id]
	var overlay: EncounterState = states[id]
	overlay.health = enemy.health
	overlay.position = enemy.position
	overlay.home = enemy.home
	overlay.ecology = enemy.ecology
	overlay.direction = enemy.patrol_direction
	overlay.facing = enemy.facing
	overlay.velocity = enemy.velocity
	overlay.state = enemy.state
	overlay.state_time = enemy.state_time
	overlay.dead_time = enemy.dead_time
	overlay.attack_cooldown = enemy.attack_cooldown
	overlay.windup = enemy.windup
	overlay.recovery = enemy.recovery
	overlay.hit_stun = enemy.hit_stun
	overlay.attack_timer = enemy.attack_timer
	overlay.attack_count = enemy.attack_count
	overlay.age = enemy.age
	overlay.tick_accumulator = enemy.tick_accumulator
	overlay.telegraph = enemy.telegraph
func retire(id: String) -> void:
	capture(id)
	var enemy = live[id]
	enemy.suspended = true
	enemy.sources.clear()
	remove_child(enemy)
	enemy.queue_free()
	live.erase(id)
	retirements += 1
func update_windows(point: Vector2, simulation: Array[String]) -> void:
	for slot in descriptor.encounters:
		if live.has(slot.id): capture(slot.id)
		var overlay: EncounterState = states[slot.id]
		var active: bool = not paused and slot.owner in simulation and absf(point.x-overlay.home.x)<=600 and absf(point.y-overlay.home.y)<=320 and overlay.health>0
		if live.has(slot.id):
			if not active: retire(slot.id)
			continue
		if not active: continue
		var enemy := Monster.new()
		enemy.slot = slot
		enemy.actor = slot.actor
		enemy.position = overlay.position
		enemy.configure(slot)
		add_child(enemy)
		enemy.health = overlay.health
		enemy.home = overlay.home
		enemy.ecology = overlay.ecology
		enemy.patrol_direction = overlay.direction
		enemy.facing = overlay.facing
		enemy.velocity = overlay.velocity
		enemy.state = overlay.state
		enemy.state_time = overlay.state_time
		enemy.dead_time = overlay.dead_time
		enemy.attack_cooldown = overlay.attack_cooldown
		enemy.windup = overlay.windup
		enemy.recovery = overlay.recovery
		enemy.hit_stun = overlay.hit_stun
		enemy.attack_timer = overlay.attack_timer
		enemy.attack_count = overlay.attack_count
		enemy.age = overlay.age
		enemy.tick_accumulator = overlay.tick_accumulator
		enemy.telegraph = overlay.telegraph
		enemy.animate()
		live[slot.id] = enemy
		spawns += 1
	peak_live = maxi(peak_live,live.size())
func strike(area: Rect2, damage: int, knockback: float) -> void:
	for enemy in live.values():
		if area.intersects(Rect2(enemy.position-Vector2(18,56),Vector2(36,56))): enemy.take_damage(damage,knockback)
func snapshot() -> Dictionary:
	for id in live: capture(id)
	var records := {}
	for id in states: records[id] = states[id].record()
	return {"version":1,"descriptor_hash":descriptor.canonical_hash,"records":records}
static func pair(value: Variant) -> bool:
	if not value is Array or value.size()!=2: return false
	for number in value:
		if not (number is int or number is float) or not is_finite(float(number)): return false
	return true
static func integer(value: Variant, maximum: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value>=0 and value<=maximum and value==floor(value)
func validate(data: Variant) -> bool:
	if not data is Dictionary or data.size()!=3 or not data.has_all(["version","descriptor_hash","records"]): return false
	if not integer(data.version,1) or data.version!=1 or data.descriptor_hash!=descriptor.canonical_hash or not data.records is Dictionary or data.records.size()!=states.size(): return false
	for slot in descriptor.encounters:
		var record: Variant = data.records.get(slot.id)
		if not record is Dictionary or record.size()!=19 or not record.has_all(["health","position","home","ecology","direction","facing","velocity","state","state_time","dead_time","attack_cooldown","windup","recovery","hit_stun","attack_timer","attack_count","age","tick_accumulator","telegraph"]): return false
		if not integer(record.health,slot.health): return false
		if not pair(record.position) or not pair(record.home) or Vector2(record.home[0],record.home[1])!=Vector2(slot.position[0],slot.position[1]): return false
		if record.position[0]<slot.bounds[0] or record.position[0]>slot.bounds[1] or absf(record.position[1]-record.home[1])>48: return false
		if not record.ecology is String or record.ecology not in ["local","aggro","returning"]: return false
		if not (record.direction is float or record.direction is int) or (record.direction!=-1.0 and record.direction!=1.0): return false
		if not (record.facing is float or record.facing is int) or (record.facing!=-1.0 and record.facing!=1.0): return false
		if not pair(record.velocity) or absf(record.velocity[0])>120 or absf(record.velocity[1])>960: return false
		if not record.state is String or record.state not in ["idle","run","attack","hurt","death"]: return false
		if (record.health==0)!=(record.state=="death"): return false
		for key in ["state_time","dead_time","attack_cooldown","tick_accumulator"]:
			var value: Variant = record[key]
			if not (value is float or value is int) or not is_finite(float(value)) or value<0 or value>1000000000: return false
		if record.tick_accumulator>=1: return false
		for key in ["windup","recovery","hit_stun","attack_timer","attack_count","age"]:
			if not integer(record[key],1000000000): return false
		if record.windup>32 or record.recovery>1000 or record.hit_stun>10 or record.attack_timer>90: return false
		if not record.telegraph is Array or record.telegraph.size()!=4: return false
		for value in record.telegraph:
			if not (value is float or value is int) or not is_finite(float(value)) or absf(value)>100000: return false
		if record.telegraph[2]<0 or record.telegraph[2]>344 or record.telegraph[3]<0 or record.telegraph[3]>148: return false
	return true
func restore(data: Variant) -> bool:
	if not validate(data): return false
	for id in live.keys(): retire(id)
	for id in states:
		var record: Dictionary = data.records[id]
		var overlay: EncounterState = states[id]
		overlay.health = int(record.health)
		overlay.position = Vector2(record.position[0],record.position[1])
		overlay.home = Vector2(record.home[0],record.home[1])
		overlay.ecology = record.ecology
		overlay.direction = record.direction
		overlay.facing = record.facing
		overlay.velocity = Vector2(record.velocity[0],record.velocity[1])
		overlay.state = record.state
		overlay.state_time = record.state_time
		overlay.dead_time = record.dead_time
		overlay.attack_cooldown = record.attack_cooldown
		overlay.windup = record.windup
		overlay.recovery = record.recovery
		overlay.hit_stun = record.hit_stun
		overlay.attack_timer = record.attack_timer
		overlay.attack_count = record.attack_count
		overlay.age = record.age
		overlay.tick_accumulator = record.tick_accumulator
		overlay.telegraph = Rect2(record.telegraph[0],record.telegraph[1],record.telegraph[2],record.telegraph[3])
	return true
func visit_camp() -> void:
	paused = true
	for id in live.keys(): retire(id)
func leave_camp() -> void:
	paused = false
func hearth_rest() -> void:
	for id in live.keys(): retire(id)
	for slot in descriptor.encounters:
		if not slot.renewable: continue
		var overlay: EncounterState = states[slot.id]
		overlay.health = slot.health
		overlay.position = overlay.home
		overlay.ecology = "local"
		var renewed := EncounterState.new()
		renewed.health = slot.health
		renewed.home = overlay.home
		renewed.position = overlay.home
		renewed.direction = slot.facing
		renewed.facing = slot.facing
		states[slot.id] = renewed
func metrics() -> Dictionary:
	return {"live":live.size(),"peak_live":peak_live,"spawns":spawns,"retirements":retirements,"compact_bytes":JSON.stringify(snapshot()).length()}
