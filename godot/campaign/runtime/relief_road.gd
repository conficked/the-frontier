extends Node2D

const Courier = preload("res://campaign/runtime/relief_courier.gd")
const Raider = preload("res://campaign/runtime/relief_raider.gd")
const Store = preload("res://model/save_store.gd")
const ATLAS := "res://assets/vendor-runtime/frontier-bundle/SSW_VP1_v1.0/_PNG/VP2_Main.png"
const WEST := Vector2(1330, 254)
const EAST := Vector2(1605, 254)
const LEGACY_POST_COUNT := 6
const REST_RANGE := 64.0
const ESCORT_RANGE := 150.0

enum { OFFER, ACCEPTED, DELIVERED, REWARDED }

var world: Node2D
var courier: Node2D
var scout: CharacterBody2D
var raiders: Array[CharacterBody2D] = []
var job_state := OFFER
var scout_defeated := false
var legacy_posts := [0, 0, 0, 0, 0, 0]
var rest_sites: Array[Node2D] = []
var supplies := 3
var retreating := false
var shot_cooldown := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	scout = Raider.new()
	scout.camp_suspended = world.in_camp
	scout.suspended = world.in_camp
	scout.died.connect(_scout_died)
	scout.attack_warned.connect(func(): world.sound.cue("enemy_tell"))
	scout.attack_released.connect(_check_load_hit)
	add_child(scout)
	raiders.append(scout)
	for i in LEGACY_POST_COUNT:
		var site := Node2D.new()
		site.name = "RefugeCausewayCache" if i == 0 else "ReliefCache%d" % i
		if i == 0:
			site.position = WEST - Vector2(28, 0)
		else:
			var region: Dictionary = world.extension.REGIONS[i - 1]
			var left: float = world.WORLD_WIDTH + region.offset.x - world.extension.CONNECTOR_WIDTH
			var floor_y: float = lerpf(252 if i == 1 else world.extension.REGIONS[i - 2].exit, region.entry, 25.0 / world.extension.CONNECTOR_WIDTH)
			site.position = Vector2(left + 25, floor_y)
		add_child(site)
		_add_cache_art(site)
		var label := Label.new()
		label.name = "RestPrompt"
		label.text = "[E]  Rest at the cache"
		label.position = Vector2(-72, -48)
		label.hide()
		site.add_child(label)
		site.hide()
		rest_sites.append(site)

func _add_cache_art(site: Node2D) -> void:
	var cache := Sprite2D.new()
	cache.texture = load(ATLAS)
	cache.region_enabled = true
	cache.region_rect = Rect2(583, 395, 17, 21)
	cache.centered = false
	cache.position = Vector2(5, -21)
	site.add_child(cache)
	var bedroll := Polygon2D.new()
	bedroll.color = Color("#85694d")
	bedroll.polygon = PackedVector2Array([Vector2(-23, -2), Vector2(-24, -7), Vector2(-21, -10), Vector2(1, -10), Vector2(4, -7), Vector2(3, -2)])
	site.add_child(bedroll)
	var ties := Line2D.new()
	ties.width = 2
	ties.default_color = Color("#4e3c31")
	ties.points = PackedVector2Array([Vector2(-17, -9), Vector2(-17, -3)])
	bedroll.add_child(ties)
	var second_tie := ties.duplicate() as Line2D
	second_tie.position.x = 15
	bedroll.add_child(second_tie)

func _physics_process(delta: float) -> void:
	scout.suspend_at_camp(world.in_camp)
	visible = not world.in_camp
	if world.in_camp:
		world.camp.set_flour_delivered(job_state >= DELIVERED)
		return
	shot_cooldown = maxf(0, shot_cooldown - delta)
	for site in rest_sites:
		site.get_node("RestPrompt").visible = site.visible and world.player.position.distance_to(site.position) < REST_RANGE
	if job_state >= DELIVERED:
		if is_instance_valid(courier) and (_nell_escorting() or absf(world.player.position.x - courier.position.x) > 560):
			cancel()
		return
	if job_state != ACCEPTED:
		return
	if world.player.dead or _nell_escorting():
		cancel()
		return
	if not is_instance_valid(courier):
		_begin_crossing()
		return
	if retreating:
		if courier.position.x <= WEST.x + 1:
			retreating = false
			supplies = 3
			scout.courier = courier
		return
	var distance: float = world.player.position.distance_to(courier.position)
	if scout_defeated or absf(scout.position.x - courier.position.x) > 115:
		courier.destination_x = EAST.x if distance < ESCORT_RANGE else courier.position.x
		if courier.position.x >= EAST.x - 1:
			job_state = DELIVERED
			courier.unload()
			courier.destination_x = WEST.x - 42
			scout.courier = null
			_refresh_caches()
			_notice("The flour is across. Meet the porter back at Mara's stores.")
	else:
		courier.destination_x = courier.position.x

func _nell_escorting() -> bool:
	return world.lantern.lit and (world.camp == null or not world.camp.reported_signal)

func _begin_crossing() -> void:
	courier = Courier.new()
	courier.position = WEST
	courier.destination_x = WEST.x
	add_child(courier)
	supplies = 3
	scout.courier = courier

func _check_load_hit(hit: Rect2) -> void:
	if job_state != ACCEPTED or retreating:
		return
	if not is_instance_valid(courier) or not hit.intersects(Rect2(courier.position - Vector2(12, 32), Vector2(24, 32))):
		return
	supplies -= 1
	world.sound.cue("block")
	if supplies == 0:
		retreating = true
		courier.destination_x = WEST.x
		scout.courier = null
		_notice("The load was scattered. The porter is returning to the west end.")

func _scout_died(_enemy: Node) -> void:
	scout_defeated = true

func cancel() -> void:
	retreating = false
	if is_instance_valid(courier):
		courier.hide()
		courier.queue_free()
	courier = null
	scout.courier = null

func accept() -> void:
	job_state = ACCEPTED

func claim_reward() -> void:
	job_state = REWARDED
	_replenish()

func objective() -> String:
	if job_state != ACCEPTED or world.in_camp or not is_instance_valid(courier) or world.player.position.distance_to(courier.position) >= ESCORT_RANGE:
		return ""
	if retreating:
		return "Flour for the Refuge • Regroup at the west end."
	return "Flour for the Refuge • Cross the ravine with the porter (%d/3 sacks)." % supplies

func journal_entry() -> String:
	match job_state:
		ACCEPTED:
			return "Meet the flour porter at the west end of Ravine Causeway. Get the load over the bridge." + (" The mounted scout is down." if scout_defeated else "")
		DELIVERED:
			return "The flour made it across Ravine Causeway. Return to Mara in Castle Refuge."
		REWARDED:
			return "The flour is stocked at Mara’s stores. Press X in the field to fire her signal bolt. A cache at the west end of Ravine Causeway holds a bedroll and dressing."
	return "Mara at Castle Refuge has flour to send across Ravine Causeway." if world.has_shutter() else ""

func interact() -> bool:
	if world.in_camp:
		return false
	for site in rest_sites:
		if site.visible and world.player.position.distance_to(site.position) < REST_RANGE:
			rest()
			_notice("Rested at the cache. Health and field dressing restored.")
			return true
	return false

func rest() -> void:
	_replenish()
	world.sound.cue("rest")

func _replenish() -> void:
	world.player.health = world.player.MAX_HEALTH
	if world.camp != null:
		world.camp.has_dressing = true

func _refresh_caches() -> void:
	for i in rest_sites.size():
		rest_sites[i].visible = legacy_posts[i] >= 2 or (i == 0 and job_state >= DELIVERED)

func _notice(line: String) -> void:
	world.latest_clue = line
	world.message_time = 5

func bolt_unlocked() -> bool:
	return job_state == REWARDED or legacy_posts.any(func(count): return count > 0)

func fire() -> bool:
	if not bolt_unlocked() or shot_cooldown > 0 or world.in_camp or world.player.dead:
		return false
	var bolt = preload("res://campaign/runtime/signal_bolt.gd").new()
	bolt.world = world
	bolt.direction = world.player.facing
	bolt.position = world.player.position + Vector2(bolt.direction * 16, -21)
	world.add_child(bolt)
	world.sound.cue("signal_bolt")
	shot_cooldown = 3.0
	return true

func snapshot() -> Dictionary:
	return {
		"job_state": job_state,
		"scout_defeated": scout_defeated,
		"scout_x": scout.position.x,
		"beat_direction": int(scout.beat_direction),
		"legacy_posts": legacy_posts.duplicate(),
	}

static func valid_legacy(posts: Variant) -> bool:
	return posts is Array and posts.size() == LEGACY_POST_COUNT and posts.all(func(count): return Store.integer(count, 0, 2))

static func valid(data: Variant) -> bool:
	if not data is Dictionary or not Store.integer(data.get("job_state"), OFFER, REWARDED) or not data.get("scout_defeated") is bool:
		return false
	if data.has("beat_direction") and (not Store.integer(data.beat_direction, -1, 1) or int(data.beat_direction) == 0):
		return false
	var x: Variant = data.get("scout_x")
	return (x is float or x is int) and x >= Raider.BOUNDS.x and x <= Raider.BOUNDS.y and valid_legacy(data.get("legacy_posts"))

func restore(data: Dictionary, old_deliveries: Array = []) -> void:
	cancel()
	job_state = OFFER
	scout_defeated = false
	legacy_posts.fill(0)
	if data.is_empty():
		if valid_legacy(old_deliveries):
			legacy_posts.assign(old_deliveries.map(func(count): return int(count)))
			if legacy_posts[0] > 0:
				job_state = REWARDED
				scout_defeated = true
	else:
		job_state = int(data.job_state)
		scout_defeated = data.scout_defeated
		legacy_posts.assign(data.legacy_posts.map(func(count): return int(count)))
	scout.restore_scout(float(data.get("scout_x", Raider.APPROACH.x)), scout_defeated, int(data.get("beat_direction", -1)))
	shot_cooldown = 0
	_refresh_caches()
	if world.camp != null:
		world.camp.set_flour_delivered(job_state >= DELIVERED)
