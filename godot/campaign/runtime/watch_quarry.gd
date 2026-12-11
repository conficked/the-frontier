extends "res://campaign/runtime/road_warden.gd"

const FLIERS := ["Bat", "Flying Eye", "Hellbat", "Blood Monster_B", "Ghostfire"]
const CASTERS := ["Necromancer", "Warlock", "Demon_B", "Demoness_B", "Eyeball Monster"]
const HEAVIES := ["Werebear", "Minotaur", "Flame Golem", "Black Knight_C"]
const RUNNERS := ["Werewolf", "Hellhound", "Goblin", "Demon_C", "Demoness_A"]
const FLIGHT_SPEEDS := {
	"Bat": 114.0,
	"Flying Eye": 77.0,
	"Hellbat": 123.0,
	"Blood Monster_B": 103.0,
	"Ghostfire": 85.0,
}
const DIVE_TICKS := 37
const DIVE_RETURN_TICKS := 34
const PATTERNS := {
	"Werebear": [
		{"action": "Attack02", "hits": [4, 9], "kind": "rake", "reach": 67},
		{"action": "Attack03", "hits": [5], "kind": "stomp", "reach": 77},
	],
	"Minotaur": [
		{"action": "Attack02", "hits": [4], "kind": "rush", "reach": 112},
		{"action": "Attack03", "hits": [4], "kind": "rising", "reach": 68},
	],
	"Eyeball Monster": [
		{"action": "Attack02", "hits": [5], "kind": "lash", "reach": 66},
		{"action": "Attack03", "hits": [2], "kind": "beam", "reach": 196, "effect": "Beam"},
	],
	"Black Knight_C": [
		{"action": "Attack02", "hits": [4, 5], "kind": "sweep", "reach": 65},
		{"action": "Attack03", "hits": [6], "kind": "pillar", "reach": 134, "effect": "Beam"},
	],
	"Warlock": [
		{"action": "Attack02", "hits": [2], "kind": "storm", "reach": 206, "effect": "Attack02_Effect"},
	],
	"Flame Golem": [
		{"action": "Attack02", "hits": [5], "kind": "stomp", "reach": 77},
		{"action": "Attack03", "hits": [5], "kind": "eruption", "reach": 96},
	],
}
const FRAME_TICKS := 6
const BEAM_HEIGHT := 18.0

var marked := false
var flight_route: Array[Vector2] = []
var flight_index := 0
var blocked_ticks := 0
var dive_goal := Vector2.ZERO
var dive_ticks := 0
var diving := false
var patrol_speed := 54.0
var shielding := false
var pattern: Dictionary = {}
var pattern_clock := 0
var pattern_windup := 0
var effect_origin := Vector2.ZERO
var effect_frames: Array[Texture2D] = []
var rushing_hit := false

func _ready() -> void:
	max_health = 78 if marked else 42
	chase_speed = 154 if actor in RUNNERS else 106
	if actor in RUNNERS:
		patrol_speed = 84.0
		preferred_gap = 29.0
	elif actor in HEAVIES:
		patrol_speed = 47.0
	elif actor in CASTERS:
		patrol_speed = 63.0
	if is_golem_duel():
		max_health = 145
	if actor in HEAVIES:
		max_health += 48
		base_damage = 19
		windup_ticks = 45
	if actor in CASTERS:
		ranged = true
		preferred_gap = 125
		attack_reach = 206
		windup_ticks = 42
	super._ready()
	if marked:
		for attack: Dictionary in PATTERNS.get(actor, []):
			frames[_action_state(attack)] = ActorSheets.sheet_frames(actor, attack.action)
			if attack.has("effect"):
				frames[attack.effect] = ActorSheets.sheet_frames(actor, attack.effect)
	if actor == "Cairn Skeleton":
		frames["shield"] = ActorSheets.sheet_frames(actor, "Shield")
	if actor in FLIERS:
		var collider := get_child(0) as CollisionShape2D
		collider.shape.size = Vector2(20, 20)
		collider.position.y = -10
		flight_index = 1 if flight_route.size() > 1 else 0
	if actor in ActorSheets.LARGE_SHEETS:
		sprite.scale = Vector2.ONE

func is_golem_duel() -> bool:
	return marked and actor == "Flame Golem"

func _action_state(attack: Dictionary) -> String:
	return "attack2" if attack.action == "Attack02" else "attack3"

func animate() -> void:
	super.animate()
	if sprite != null and actor in ActorSheets.LARGE_SHEETS:
		sprite.position *= 0.5
	if sprite != null and state == "attack" and not pattern.is_empty():
		var sequence: Array = frames[_action_state(pattern)]
		sprite.texture = sequence[mini(_attack_frame(), sequence.size() - 1)]

func engage(target: CharacterBody2D) -> void:
	var options: Array = PATTERNS.get(actor, []) if marked else []
	if options.is_empty():
		super.engage(target)
		return
	var index := attack_count % options.size()
	if is_golem_duel() and health > max_health / 2:
		index = 0
	var attack: Dictionary = options[index]
	var gap := target.position - position
	if absf(gap.x) > 1:
		facing = signf(gap.x)
	if attack_timer == 0 and absf(gap.x) <= attack.reach and absf(gap.y) <= (90 if ranged else 44):
		_begin_pattern(attack, target)
	elif absf(gap.x) > minf(preferred_gap, attack.reach - 14):
		walk(signf(gap.x), chase_speed)
	else:
		set_motion_state("idle")

func _begin_pattern(attack: Dictionary, target: CharacterBody2D) -> void:
	pattern = attack
	pattern_clock = 0
	pattern_windup = windup_ticks + (9 if pattern.kind in ["stomp", "eruption", "pillar"] else 0)
	windup = pattern_windup
	attack_count += 1
	attack_timer = attack_interval + 32
	set_motion_state("attack")
	state_time = 0
	rushing_hit = false
	effect_frames.assign(frames.get(pattern.get("effect", ""), []))
	match pattern.kind:
		"beam":
			effect_origin = position + Vector2(10 * facing, -BEAM_HEIGHT)
		"pillar":
			effect_origin = _find_foot(position + Vector2(91 * facing, 0), 35.0)
		"storm":
			effect_origin = _find_foot(target.position, 150.0)
	telegraph = _pattern_hitbox()
	attack_warned.emit()

func _find_foot(foot: Vector2, depth: float) -> Vector2:
	var surface := terrain_ray(foot - Vector2(0, 32), foot + Vector2(0, depth))
	return foot if surface.is_empty() else surface.position

func _attack_frame() -> int:
	var impact: int = pattern.hits[0]
	if windup > 0:
		return mini(impact - 1, int((pattern_windup - windup) * impact / float(pattern_windup)))
	return impact + pattern_clock / FRAME_TICKS

func _pattern_hitbox() -> Rect2:
	match pattern.kind:
		"stomp":
			return Rect2(position - Vector2(pattern.reach, 15), Vector2(pattern.reach * 2, 15))
		"beam":
			var end := effect_origin + Vector2(facing * pattern.reach, 0)
			var wall := terrain_ray(effect_origin, end)
			if not wall.is_empty():
				end = wall.position
			return Rect2(Vector2(minf(end.x, effect_origin.x), effect_origin.y - 10), Vector2(absf(end.x - effect_origin.x), 20))
		"pillar", "storm":
			return Rect2(effect_origin - Vector2(23, 104), Vector2(46, 104))
		"rising":
			return _front_hitbox(pattern.reach, -63, 37)
		"eruption":
			return _front_hitbox(pattern.reach, -67, 67)
		"sweep":
			return _front_hitbox(pattern.reach, -32, 32)
		"rush":
			var advance: float = position.x + facing * pattern.reach
			return _front_hitbox(absf(clampf(advance, patrol_bounds.x, patrol_bounds.y) - position.x), -22, 22)
	return _front_hitbox(pattern.reach, -35, 35)

func _front_hitbox(length: float, height: float, depth: float) -> Rect2:
	return Rect2(position + Vector2(-length if facing < 0 else 0, height), Vector2(length, depth))

func patrol() -> void:
	patrolling = true
	if position.x <= patrol_bounds.x + 2.0:
		patrol_direction = 1.0
	elif position.x >= patrol_bounds.y - 2.0:
		patrol_direction = -1.0
	if not walk(patrol_direction, patrol_speed):
		patrol_direction *= -1.0

func choose_action(target: CharacterBody2D) -> void:
	shielding = false
	if actor == "Cairn Skeleton" and is_instance_valid(target) and not target.dead:
		var gap := target.position - position
		if absf(gap.x) < 92 and absf(gap.y) < 42 and attack_timer > 12:
			facing = signf(gap.x) if absf(gap.x) > 1 else facing
			shielding = true
			set_motion_state("shield")
			return
	super.choose_action(target)

func take_damage(amount: int, knockback: float) -> bool:
	var attacker := get_tree().get_first_node_in_group("warrior") as Node2D
	if shielding and alive() and attacker != null and (attacker.position.x - position.x) * facing > 0:
		return false
	var swing_time := state_time
	var struck := super.take_damage(amount, knockback)
	if struck and alive() and actor in FLIERS and not diving:
		windup = 0
	if struck and alive() and not pattern.is_empty() and (windup > 0 or (pattern.kind == "rush" and pattern_clock < 17)):
		state = "attack"
		state_time = swing_time
		hit_stun = 0
	return struck

func stagger() -> void:
	shielding = false
	diving = false
	dive_ticks = 0
	pattern = {}
	effect_frames.clear()
	super.stagger()

func reset_enemy() -> void:
	pattern = {}
	effect_frames.clear()
	diving = false
	dive_ticks = 0
	blocked_ticks = 0
	flight_index = 1 if flight_route.size() > 1 else 0
	shielding = false
	super.reset_enemy()

func release_attack() -> void:
	if not pattern.is_empty():
		var sequence: Array = frames[_action_state(pattern)]
		recovery = FRAME_TICKS * (sequence.size() - int(pattern.hits[0])) + 26
		if pattern.kind != "rush":
			_release_hit()
		telegraph = Rect2()
		return
	if not actor in CASTERS:
		super.release_attack()
		return
	var target := get_tree().get_first_node_in_group("warrior") as CharacterBody2D
	if target != null:
		var bolt := Cinder.new()
		bolt.position = position + Vector2(facing * 16, -23)
		bolt.motion = promised_aim * 184
		bolt.shooter = self
		bolt.target = target
		get_parent().add_child(bolt)
	recovery = 36
	telegraph = Rect2()

func _release_hit() -> void:
	var hit := _pattern_hitbox()
	if hit.has_area():
		sources.append({"rect": hit, "damage": base_damage + 4, "ticks": 8, "hit": false})

func _advance_pattern() -> void:
	pattern_clock += 1
	if recovery <= 0:
		pattern = {}
		effect_frames.clear()
		return
	if pattern.kind == "rush" and pattern_clock <= 17:
		_rush_step()
	elif pattern_clock % FRAME_TICKS == 0 and _attack_frame() in pattern.hits:
		_release_hit()

func _rush_step() -> void:
	if not is_on_floor() or not walk(facing, 258):
		return
	set_motion_state("attack")
	move_and_slide()
	var victim := get_tree().get_first_node_in_group("warrior") as CharacterBody2D
	if victim != null and not rushing_hit and _front_hitbox(32, -25, 25).intersects(Rect2(victim.position - Vector2(12, 36), Vector2(24, 36))) and terrain_clear(victim):
		victim.take_damage(base_damage + 3, facing)
		rushing_hit = true

func live_tick() -> void:
	if actor not in FLIERS:
		var following_up := not pattern.is_empty() and windup == 0 and recovery > 0
		super.live_tick()
		if alive() and following_up:
			_advance_pattern()
		return
	tick_flight()

func tick_flight() -> void:
	age += 1
	state_time += 1.0 / 60
	if not alive() or flight_route.is_empty():
		return
	var target := get_tree().get_first_node_in_group("warrior") as CharacterBody2D
	if target != null and target != collision_partner:
		add_collision_exception_with(target)
		target.add_collision_exception_with(self)
		collision_partner = target
	attack_timer = maxi(0, attack_timer - 1)
	hit_stun = maxi(0, hit_stun - 1)
	if windup > 0:
		windup -= 1
		if windup == 0:
			diving = true
			dive_ticks = DIVE_TICKS
		return
	if diving:
		dive_at_knight(target)
		return
	if recovery > 0:
		recovery -= 1
		return
	if hit_stun > 0:
		return
	if can_dive(target):
		dive_goal = target.position - Vector2(0, 8)
		facing = signf(dive_goal.x - position.x)
		windup = 30 if actor in ["Ghostfire", "Flying Eye"] else 23
		attack_timer = 132 if actor == "Hellbat" else 165
		set_motion_state("attack")
		attack_warned.emit()
		return
	patrol_flight()

func can_dive(target: CharacterBody2D) -> bool:
	return (target != null and not target.dead and not target.suspended and attack_timer == 0
		and position.distance_to(target.position) < 178
		and absf(target.position.x - home.x) < 166 and terrain_clear(target))

func patrol_flight() -> void:
	var goal := flight_route[flight_index]
	var offset := goal - position
	if offset.length() < 3.0 or blocked_ticks >= 12:
		flight_index = (flight_index + 1) % flight_route.size()
		blocked_ticks = 0
		goal = flight_route[flight_index]
	var prior := position
	velocity = ((goal - position) * 60).limit_length(FLIGHT_SPEEDS[actor])
	if absf(velocity.x) > 1:
		facing = signf(velocity.x)
	set_motion_state("run")
	move_and_slide()
	if position.distance_to(prior) < 0.5:
		blocked_ticks += 1
	else:
		blocked_ticks = 0

func dive_at_knight(target: CharacterBody2D) -> void:
	var advance := (dive_goal - position).limit_length(290.0 / 60)
	var strike_line := Rect2(position - Vector2(12, 21), Vector2(24, 24))
	strike_line = strike_line.merge(Rect2(strike_line.position + advance, strike_line.size))
	var blocked := move_and_collide(advance) != null
	dive_ticks -= 1
	if target != null and not target.dead and strike_line.intersects(
		Rect2(target.position - Vector2(12, 36), Vector2(24, 36))) and terrain_clear(target):
		target.take_damage(base_damage + 3, facing)
		blocked = true
	if blocked or dive_ticks == 0 or position.distance_to(dive_goal) < 2:
		diving = false
		recovery = DIVE_RETURN_TICKS
		set_motion_state("idle")


func _draw() -> void:
	super._draw()
	if actor in FLIERS and windup > 0 and alive():
		var aim := dive_goal - position
		draw_dashed_line(Vector2(0, -8), aim - Vector2(0, 8), Color("#edc38a"), 1.0, 6)
		draw_circle(aim, 4, Color("#edc38a"), false, 1.0)
	if pattern.is_empty() or not alive():
		return
	var hit := _pattern_hitbox()
	hit.position -= position
	var warning := Color("#de8b59")
	if windup > 0:
		if pattern.kind == "beam":
			draw_dashed_line(Vector2(hit.position.x, hit.get_center().y), Vector2(hit.end.x, hit.get_center().y), warning, 2, 7)
		else:
			var shelf := hit.position.y if pattern.kind == "rush" else hit.end.y
			draw_dashed_line(Vector2(hit.position.x, shelf), Vector2(hit.end.x, shelf), warning, 2, 7)
		if pattern.kind in ["pillar", "storm"]:
			draw_line(Vector2(hit.get_center().x, hit.position.y), Vector2(hit.get_center().x, hit.end.y), Color("#b786543d"), 2)
		return
	if effect_frames.is_empty():
		return
	var frame_index := pattern_clock / 5 + (2 if pattern.kind == "storm" else 0)
	if frame_index >= effect_frames.size():
		return
	var frame: Texture2D = effect_frames[frame_index]
	if pattern.kind == "beam":
		if hit.size.x > 0:
			draw_set_transform(Vector2(hit.end.x if facing < 0 else hit.position.x, hit.get_center().y), 0, Vector2(facing, 1))
			draw_texture_rect_region(frame, Rect2(0, -15, hit.size.x, 31), Rect2(0, 37, 100, 25))
			draw_set_transform(Vector2.ZERO)
	else:
		var local := effect_origin - position
		draw_texture_rect(frame, Rect2(local - Vector2(100, 116), Vector2(200, 200)), false)
