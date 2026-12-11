extends Node2D

const MAX_HEALTH := 164
const FIRST_WOUND := 100
const SAMPLE := Vector2(110, 373)
const OVERLOOK := Vector2(104, 219)
const LAIR := Vector2(214, 382)
const HOLLOW := Vector2(288, 383)
const ARENA := Rect2(39, 276, 343, 157)
const APPROACH := Rect2(138, 360, 172, 45)
const SAVE_FIELDS := ["discovered", "observed", "accepted", "victory", "turned_in"]
const MUSHROOM := "res://assets/ported/mushroom/"
const CLIPS := {
	"idle": [preload(MUSHROOM + "Idle.png"), 4, 8.0],
	"run": [preload(MUSHROOM + "Run.png"), 8, 13.0],
	"attack": [preload(MUSHROOM + "Attack.png"), 8, 10.0],
	"hurt": [preload(MUSHROOM + "Take Hit.png"), 4, 16.0],
	"death": [preload(MUSHROOM + "Death.png"), 4, 9.0],
}
const SPORE := Color("#e0ce82")
const WARNING := Color("#f5e6a0")
const CLOUD_RADIUS := 13.0
const FLOOR_Y := 383.0
const SCAFFOLD_WEST := 182.0
const SCAFFOLD_EAST := 293.0
const DEATH_DURATION := 0.72

var world: Node2D
var boss: Node2D
var pace := 0.0
var sprite: Sprite2D
var discovered := false
var observed := false
var accepted := false
var victory := false
var turned_in := false
var offering := false
var health := MAX_HEALTH
var phase := "feeding"
var phase_time := 0.0
var animation := ""
var animation_time := 0.0
var facing := -1.0
var fled := false
var attempt := false
var last_strike := -1
var end_x := LAIR.x
var clouds: Array[float] = []
var cloud_time := 0.0
var cloud_hit := false
var lunge_hit := false
var teaching_time := 0.0

func _ready() -> void:
	name = "SporeHunt"
	boss = Node2D.new()
	boss.name = "SporeSovereign"
	sprite = Sprite2D.new()
	sprite.position = Vector2(-1, -41.6)
	sprite.scale = Vector2.ONE * 1.6
	sprite.texture_filter = TEXTURE_FILTER_NEAREST
	sprite.hframes = 4
	boss.add_child(sprite)
	add_child(boss)
	reset_attempt()

static func valid(data: Variant) -> bool:
	if not data is Dictionary or data.size() != SAVE_FIELDS.size():
		return false
	for field: String in SAVE_FIELDS:
		if not data.get(field) is bool:
			return false
	return ((data.discovered or not (data.observed or data.accepted))
		and (data.accepted or not data.victory)
		and (data.victory or not data.turned_in))

func snapshot() -> Dictionary:
	return {
		"discovered": discovered,
		"observed": observed,
		"accepted": accepted,
		"victory": victory,
		"turned_in": turned_in,
	}

func restore(data: Dictionary) -> void:
	discovered = data.get("discovered", false)
	observed = data.get("observed", false)
	accepted = data.get("accepted", false)
	victory = data.get("victory", false)
	turned_in = data.get("turned_in", false)
	offering = false
	reset_attempt()

func active() -> bool:
	return attempt and not world.in_camp and not world.player.dead

func vitals() -> Vector2i:
	return Vector2i(health, MAX_HEALTH) if active() else Vector2i.ZERO

func near_sample(feet: Vector2) -> bool:
	return feet.distance_to(SAMPLE) < 42

func journal_entry() -> String:
	if turned_in:
		return "Ossa sealed the lower braces with the Sovereign’s shed cap. The timber ladder is sound."
	if victory:
		return "The Sovereign shed its cap. Bring it to Ossa at Castle Refuge."
	if accepted:
		return "Ossa packed a field dressing. Follow the gnawed braces to the lower scaffold in Root Caverns. Its cap drops before it lunges. Step between the clouds and strike while it recovers."
	if observed:
		return "Something feeds under the roots. Its cap lowers before it sheds spores. Tell Ossa at Refuge what you saw."
	if discovered:
		return "Gold spores cling to the ladder above fresh tooth marks. Show the sample to Ossa at Castle Refuge."
	return ""

func overlook_camera_drop() -> float:
	if world.in_camp or victory or active():
		return 0.0
	var distance := to_local(world.player.global_position).distance_to(OVERLOOK)
	return 120.0 * (1.0 - smoothstep(12, 46, distance))

func objective() -> String:
	if world.in_camp:
		return ""
	var feet := to_local(world.player.global_position)
	if active():
		return "Follow the wounded Sovereign along the lower scaffold." if phase == "flee" else "Spore Sovereign • Read the cap, dodge the lunge, strike in recovery."
	if not discovered and near_sample(feet):
		if not world.road_notes.has("Return ladder released"):
			return "E   Unlash the ladder and inspect the timber."
		return "E   Collect spores from the timber."
	if not observed and not victory and feet.distance_to(OVERLOOK) < 45:
		return "E   Watch the creature below the ledge."
	return ""

func interact() -> bool:
	if world.in_camp:
		return talk_to_ossa()
	var feet := to_local(world.player.global_position)
	if not discovered and near_sample(feet):
		discovered = true
		report("Gold spores cling to the gnawed timber. Ossa will know the sign.")
		return true
	if not observed and not victory and feet.distance_to(OVERLOOK) < 45:
		discover_lair()
		return true
	return false

func discover_lair() -> void:
	observed = true
	discovered = true
	report("The creature lowers its cap before shedding spores. There is room between the clouds.")

func talk_to_ossa() -> bool:
	if not discovered:
		return false
	var camp: Node2D = world.camp
	var npc: Node2D = camp.nearest_villager(world.player)
	if npc == null or npc.identity.anchor != "woodcutter":
		offering = false
		return false
	var line: String
	if turned_in:
		line = "The new bands will hold. Tell the woodcutters they can trust that ladder again."
	elif victory:
		turned_in = true
		queue_redraw()
		world.sound.cue("checkpoint")
		line = "That shed cap makes a good seal. I packed the bite marks with it and bound the braces. The ladder is sound."
	elif accepted:
		line = "Take the ledge first if you need to watch it. The lower scaffold puts you close enough to punish a lunge."
	elif offering and camp.active_speaker == npc:
		accepted = true
		offering = false
		camp.has_dressing = true
		world.sound.cue("rest")
		line = "A dressing for the road. Keep clear when the cap drops, then strike after the lunge."
	else:
		offering = true
		line = "That was the Spore Sovereign." if observed else "Those spores belong to the Spore Sovereign."
		line += " It is chewing through the ladder braces. Drive it off before the woodcutters go down. Press E to accept, or leave."
	camp.show_dialogue(npc, line)
	return true

func reset_attempt() -> void:
	attempt = false
	health = 0 if victory else MAX_HEALTH
	fled = false
	facing = -1.0
	last_strike = -1
	teaching_time = 0
	clouds.clear()
	cloud_time = 0
	cloud_hit = false
	lunge_hit = false
	if boss == null:
		return
	boss.position = LAIR
	pace = 0
	boss.visible = not victory
	change_phase("feeding", "idle")
	queue_redraw()

func vulnerable_rect() -> Rect2:
	if not active() or phase == "flee":
		return Rect2()
	return Rect2(boss.global_position - Vector2(18, 55), Vector2(36, 55))

func strike(hit: Rect2, amount: int, serial: int) -> bool:
	if serial == last_strike or not hit.intersects(vulnerable_rect()):
		return false
	if not damage(amount):
		return false
	last_strike = serial
	return true

func damage(amount: int) -> bool:
	if vulnerable_rect() == Rect2() or amount <= 0:
		return false
	var dealt := amount if phase == "recovery" else maxi(1, int(amount * 0.38))
	health = maxi(0, health - dealt)
	if not fled and health <= FIRST_WOUND:
		health = FIRST_WOUND
		fled = true
		facing = 1
		clouds.clear()
		cloud_time = 0
		change_phase("flee", "run")
		report("The wounded Sovereign runs toward the root hollow.")
	elif health == 0:
		attempt = false
		victory = true
		clouds.clear()
		cloud_time = 0
		change_phase("fallen", "death")
		world.sound.cue("checkpoint")
		report("Shed cap recovered. Bring it back to Ossa.")
	elif phase == "recovery" or phase == "stalk":
		set_animation("hurt")
	return true

func _physics_process(delta: float) -> void:
	if world.in_camp:
		return
	var feet := to_local(world.player.global_position)
	phase_time += delta
	animation_time += delta
	if victory:
		boss.visible = phase == "fallen" and phase_time < DEATH_DURATION
		update_sprite()
		queue_redraw()
		return
	if attempt and (world.player.dead or not ARENA.has_point(feet)):
		reset_attempt()
	if world.player.dead:
		return
	if accepted and not attempt and APPROACH.has_point(feet):
		attempt = true
		clouds.clear()
		cloud_time = 0
		change_phase("stalk", "idle")
		world.sound.cue("enemy_tell")
		report("The Spore Sovereign turns away from the timber.")
	if attempt:
		fight(feet, delta)
	else:
		feed(feet)
	update_clouds(feet, delta)
	walk_scaffold(delta)
	update_sprite()
	queue_redraw()

func walk_scaffold(delta: float) -> void:
	var next_x := clampf(boss.position.x + pace * delta, SCAFFOLD_WEST, SCAFFOLD_EAST)
	var upper := to_global(Vector2(next_x, FLOOR_Y - 8))
	var lower := to_global(Vector2(next_x, FLOOR_Y + 8))
	var query := PhysicsRayQueryParameters2D.create(upper, lower, 3)
	var contact := get_world_2d().direct_space_state.intersect_ray(query)
	if not contact.is_empty():
		boss.position = to_local(contact.position)

func feed(feet: Vector2) -> void:
	if feet.distance_to(OVERLOOK) < 28 or (APPROACH.has_point(feet) and not accepted):
		if not observed:
			discover_lair()
	var preview := feet.distance_to(OVERLOOK) < 65 or APPROACH.has_point(feet)
	if phase == "feeding" and phase_time > 2.2 and preview:
		end_x = boss.position.x
		make_clouds(false)
		change_phase("feeding_tell", "attack")
	elif phase == "feeding_tell" and phase_time >= 0.65:
		cloud_time = 1.0
		change_phase("feeding_rest", "idle")
	elif phase == "feeding_rest" and phase_time >= 1.5:
		change_phase("feeding", "idle")

func fight(feet: Vector2, delta: float) -> void:
	pace = 0
	match phase:
		"stalk":
			if phase_time < 0.4:
				return
			var gap := feet.x - boss.position.x
			if absf(gap) > 78:
				facing = signf(gap)
				pace = facing * 79
				if animation != "hurt" or animation_time >= 0.25:
					set_animation("run", false)
			else:
				if absf(gap) > 6:
					facing = signf(gap)
				end_x = clampf(boss.position.x + facing * (62 if health > MAX_HEALTH / 2 else 78), SCAFFOLD_WEST, SCAFFOLD_EAST)
				make_clouds(health <= MAX_HEALTH / 2)
				lunge_hit = false
				change_phase("tell", "attack")
				world.sound.cue("enemy_tell")
		"tell":
			if phase_time >= (0.76 if health <= MAX_HEALTH / 2 else 0.65):
				cloud_time = 1.1
				cloud_hit = false
				change_phase("lunge")
		"lunge":
			pace = clampf((end_x - boss.position.x) / delta, -325, 325)
			if not lunge_hit:
				var reach := Rect2(boss.position - Vector2(21, 44), Vector2(42, 44)).grow(4)
				reach = reach.merge(Rect2(reach.position + Vector2(pace * delta, 0), reach.size))
				if reach.intersects(player_rect(feet)):
					world.player.take_damage(22 if health > MAX_HEALTH / 2 else 29, facing)
					lunge_hit = true
			if phase_time >= 0.23 or absf(end_x - boss.position.x) < 2:
				change_phase("recovery")
		"recovery":
			if phase_time >= (1.17 if health <= MAX_HEALTH / 2 else 1.45):
				change_phase("stalk", "idle")
		"flee":
			pace = clampf((HOLLOW.x - boss.position.x) / delta, -210, 210)
			facing = signf(pace) if not is_zero_approx(pace) else facing
			if absf(HOLLOW.x - boss.position.x) < 2:
				pace = 0
				change_phase("recovery", "idle")

func make_clouds(strong: bool) -> void:
	clouds.clear()
	var center := clampf(end_x, 177, 247)
	clouds.append(center - 60)
	clouds.append(center + 60)
	if strong:
		clouds.append(center)

func player_rect(feet: Vector2) -> Rect2:
	return Rect2(feet - Vector2(12, 36), Vector2(24, 36))

func update_clouds(feet: Vector2, delta: float) -> void:
	if cloud_time <= 0:
		return
	cloud_time = maxf(0, cloud_time - delta)
	if active() and not cloud_hit:
		for x: float in clouds:
			var cloud := Rect2(x - CLOUD_RADIUS, FLOOR_Y - 31, CLOUD_RADIUS * 2, 31)
			if cloud.intersects(player_rect(feet)):
				world.player.take_damage(13, signf(feet.x - x))
				cloud_hit = true
				break
	if cloud_time == 0:
		clouds.clear()

func change_phase(next: String, clip := "") -> void:
	phase = next
	phase_time = 0
	if not clip.is_empty():
		set_animation(clip)

func set_animation(clip: String, restart := true) -> void:
	if animation != clip or restart:
		animation = clip
		animation_time = 0

func update_sprite() -> void:
	var clip: Array = CLIPS[animation]
	sprite.flip_h = facing < 0
	sprite.texture = clip[0]
	sprite.hframes = clip[1]
	var frame := int(animation_time * clip[2])
	sprite.frame = frame % sprite.hframes if animation in ["idle", "run"] else mini(frame, sprite.hframes - 1)

func report(line: String) -> void:
	world.latest_clue = line
	world.message_time = 7.0

func _draw() -> void:
	if phase == "tell":
		var start := Vector2(boss.position.x, boss.position.y - 8)
		var end := Vector2(end_x, start.y)
		draw_dashed_line(start, end, Color(WARNING, 0.6), 2, 7)
	if turned_in:
		if not world.road_notes.has("Return ladder released"):
			return
		for y in [257, 304, 355]:
			draw_rect(Rect2(SAMPLE.x - 11, y - 4, 22, 8), Color("#b48b5b"))
			draw_line(Vector2(SAMPLE.x - 10, y), Vector2(SAMPLE.x + 10, y), Color("#d9b77d"), 2)
			draw_circle(Vector2(SAMPLE.x - 8, y), 1.5, Color("#6e5040"))
			draw_circle(Vector2(SAMPLE.x + 8, y), 1.5, Color("#6e5040"))
		return
	if not victory:
		for index in 5:
			var nick := Vector2(SAMPLE.x - 10 + index * 4, SAMPLE.y + 3 - absi(index - 2))
			draw_line(nick, nick + Vector2(3, -7), Color("#d0a474"), 1.5)
		for index in 14:
			var base := SAMPLE if index < 7 else LAIR + Vector2(-30, -7)
			var drift := Vector2(sin(phase_time * 1.8 + index) * 12 + index % 3 * 7, -fposmod(phase_time * 10 + index * 7, 43))
			draw_circle(base + drift, 1 + index % 2 * 0.5, Color(SPORE, 0.68))
	for x: float in clouds:
		if phase in ["tell", "feeding_tell"]:
			draw_rect(Rect2(x - CLOUD_RADIUS, FLOOR_Y - 2, CLOUD_RADIUS * 2, 2), Color(WARNING, 0.7))
			for index in 4:
				var offset := Vector2((index - 1.5) * 7, -6 - fposmod(phase_time * 23 + index * 4, 16))
				draw_circle(Vector2(x, FLOOR_Y) + offset, 1.4, WARNING)
		elif cloud_time > 0:
			for index in 10:
				var drift := Vector2(sin(index * 2.27 + cloud_time) * 8, -4 - fposmod(index * 7.1 + cloud_time * 13, 23))
				draw_circle(Vector2(x, FLOOR_Y) + drift, 3.0 + index % 3, Color(SPORE, minf(0.4, cloud_time)))
