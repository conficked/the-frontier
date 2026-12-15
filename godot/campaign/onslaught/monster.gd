extends Node2D

signal died(monster: Node2D)

const Ctx = preload("res://campaign/onslaught/ctx.gd")
const Db = preload("res://campaign/onslaught/db.gd")
const ActorSprite = preload("res://campaign/onslaught/actor_sprite.gd")
const Patterns = preload("res://campaign/onslaught/patterns.gd")
const ARMORED := ["armored_orc", "elite_orc", "lancer", "armored_axeman", "knight", "black_knight_a", "black_knight_b",
	"black_knight_c", "winter_apex", "underfire_apex"]
const SPECTRAL := ["ghostfire", "ghost_alpha", "ghost_hunter"]
const CLASS_ATTACK := {"knight": "blade", "soldier": "pierce", "swordsman": "blade", "armored_axeman": "axe",
	"archer": "pierce", "wizard": "magic", "priest": "magic"}

var arena
var def: Dictionary
var kind_id := ""
var arch := ""
var sprite: ActorSprite
var hp := 10.0
var max_hp := 10.0
var speed := 100.0
var radius := 16.0
var alive := true
var targetable := false
var elite := false
var is_boss := false
var guard_front := false
var vel := Vector2.ZERO
var state := "spawn"
var state_t := 0.0
var spawn_time := 0.75
var attack_cds: Array[float] = []
var busy := 0.0
var pending_attack := {}
var windup := 0.0
var hop_t := 0.0
var orbit_dir := 1.0
var charge_dir := Vector2.ZERO
var charge_left := 0.0
var trail_t := 0.0
var trail_kind := "orb"
var melee_reach := 0.0
var heal_t := 3.0
var wander_target := Vector2.ZERO
var contact_cd := 0.0
var stagger := 0.0
var stun_t := 0.0
var hit_stun := 0.0
var _telegraph_color := Color(1, 0.3, 0.3)
var ground := false
var on_floor := false
var foot := 0.0
var strand_t := 0.0
var threat := {}
var aggro: Node2D
var retarget_t := 0.0
var taunt_lock := 0.0
var taunt_immune := 0.0
var affixes: Array[String] = []
var shield := 0.0
var shield_max := 0.0
var cd_scale := 1.0
var burn_t := 0.0
var vamp_t := 1.0
var incoming_attack := ""
var impact_sounded := false
var goal_pos := Vector2.ZERO
var hover_side := 0.0
var side_lock := 0.0
var descending := false
var descend_dir := 1.0
var stuck_t := 0.0
var unreachable_t := 0.0
var blocked_t := 0.0
var last_x := 0.0
var goal_vel := Vector2.ZERO
var last_goal := Vector2.ZERO
var tactic_t := 0.0
var flank_side := 0.0
var flank_t := 0.0
var fly_mode := ""
var dive_t := 0.0
var pace_t := 0.0
var vault_cd := 0.0
var wall_dir := 0.0
var wall_t := 0.0
static var _sigils := {}
const AGGRO_ARCHS := ["chaser", "brute", "charger", "hopper", "skirmisher"]
# Archetypes that must reach their target to fight; ranged ones may hold a ledge and shoot.
const CLOSERS := ["chaser", "brute", "charger", "hopper"]
const PLAYER_BASE_THREAT := 12.0
const SWITCH_MARGIN := 1.25
const THREAT_DECAY := 0.06
# Ranged monsters sharing a "crew" take turns, so their volleys arrive one at a time instead of stacking.
# The gap runs on scaled game time so slow-motion and pause cannot let turns overlap.
const CREW_GAP := 0.7
const MELEE_GAP := 0.3
const DIVE_GAP := 0.4
const CHARGE_GAP := 0.6
static var _crew_clock := 0.0
static var _crew_frame := -1

const GROUND_ARCHS := ["hopper", "chaser", "brute", "charger", "skirmisher", "archer", "healer", "bomber", "spore"]
const WORLD_SCALE := 0.667
const GRAVITY := 1800.0
# Inside a lock, fighters keep this far from the barriers unless they are closing on their target.
const EDGE_MARGIN := 60.0
const DROP_GAP := 40.0
const VAULT_RISE := 90.0


func setup(a, id: String, def_in: Dictionary, is_elite := false) -> void:
	arena = a
	kind_id = id
	def = def_in
	elite = is_elite or def.has("scale")
	arch = def.get("arch", "brute")
	guard_front = def.get("guard_front", false)
	var tier: int = arena.tier
	var hp_mult: float = 0.75 if def.has("scale") else 1.0 + 0.1 * tier
	max_hp = float(def.hp) * hp_mult
	hp = max_hp
	speed = float(def.get("speed", 100)) * (1.0 + 0.035 * tier)
	var assault: bool = id in ["orc", "orc_rider", "goblin"] and arena.lock_state == "waves" and arena.region.id in ["woodland", "causeway"]
	if assault and id == "orc":
		speed *= 1.16 + 0.06 * arena.wave
	sprite = ActorSprite.new()
	add_child(sprite)
	# The elite scale also selects elite stats. Large common sheets only need a pixel scale.
	sprite.setup(def.actor, def.get("sprite_scale", float(def.get("scale", 3)) * WORLD_SCALE))
	ground = arch in GROUND_ARCHS
	foot = sprite._shadow_y
	sprite.shadow = ground
	radius = sprite.body_radius * Db.ARCH.get(arch, {}).get("radius", 0.4) * 2.0
	if elite:
		radius *= 0.85
	for atk in def.get("atk", []):
		if atk.p == "melee":
			melee_reach = radius + float(atk.get("reach", 46.0))
		var opening := randf_range(0.8, 1.8) + float(atk.cd) * randf_range(0.2, 0.6)
		attack_cds.append(opening * 0.48 if assault else opening)
	orbit_dir = 1.0 if randf() < 0.5 else -1.0
	sprite.modulate.a = 0.0
	wander_target = global_position
	_telegraph_color = arena.region_color
	sprite.set_outline(Color(arena.region_color.lerp(Color.WHITE, 0.3), 0.55 if not elite else 0.85))
	if arena.frostbound:
		sprite.set_tint(Color(0.62, 0.8, 1.15))


func _process(delta: float) -> void:
	if not alive:
		return
	if Engine.get_process_frames() != _crew_frame:
		_crew_frame = Engine.get_process_frames()
		_crew_clock += delta
	state_t += delta
	contact_cd = maxf(0.0, contact_cd - delta)
	hit_stun = maxf(0.0, hit_stun - delta)
	if state == "spawn":
		sprite.modulate.a = clampf(state_t / spawn_time, 0.0, 1.0)
		if state_t >= spawn_time:
			state = "move"
			targetable = true
		return
	var player = arena.player
	var ppos: Vector2 = player.global_position if player else global_position
	_update_aggro(delta)
	if not affixes.is_empty():
		_tick_affixes(delta)
	var tank = null
	if aggro != null:
		tank = aggro
		ppos = tank.core_position()
	goal_pos = ppos
	_track_goal(ppos, delta)
	if stun_t > 0.0:
		stun_t -= delta
		vel.x = lerpf(vel.x, 0.0, clampf(delta * 6.0, 0.0, 1.0))
		if int(state_t * 8.0) % 3 == 0:
			arena.fx.spark(global_position + Vector2(randf_range(-radius, radius), -radius * 1.8), Color(1.0, 0.95, 0.6), 1)
	else:
		_tick_ai(delta, ppos)
	if state != "charge":
		vel = vel.lerp(Vector2.ZERO, clampf(delta * 2.0, 0.0, 1.0)) if hit_stun > 0.0 else vel
	_separate(delta)
	if ground:
		_move_ground(delta)
	else:
		var step := vel * delta
		if not is_boss and in_rock(global_position + step) and not in_rock(global_position):
			if not in_rock(global_position + Vector2(step.x, 0.0)):
				step.y = 0.0
				vel.y = 0.0
			elif absf(step.y) > speed * delta * 0.3 and not in_rock(global_position + Vector2(0.0, step.y)):
				step.x = 0.0
				vel.x = 0.0
			else:
				step = _slide_off_rock(delta)
				vel.x = 0.0
		global_position += step
		var vr: Rect2 = arena.view_rect.grow(-24.0)
		global_position = global_position.clamp(vr.position, vr.end)
	if not is_boss and arena.lock_state != "":
		confine_to_arena()
	if not is_boss and state != "spawn":
		var off := absf(ppos.y - global_position.y) > 170.0 or absf(ppos.x - global_position.x) > 560.0 or unreachable_t > 8.0 or (_locked() and blocked_t > 8.0)
		strand_t = strand_t + delta if off else 0.0
		if strand_t > 5.0:
			# Only leave once a replacement is queued, so the wave keeps its full kill count.
			alive = false
			if arena.respawn_stranded(kind_id, elite):
				queue_free()
				return
			alive = true
			strand_t = 3.0
	if global_position.y > arena.view_rect.end.y + 500.0:
		alive = false
		died.emit(self)
		queue_free()
		return
	# Knockback and stun slides don't turn the body; a target straight overhead doesn't flip it every frame.
	if absf(vel.x) > 8.0 and state != "attack" and hit_stun <= 0.0 and stun_t <= 0.0:
		sprite.set_facing(vel.x < 0.0)
	elif (state == "attack" or windup > 0.0) and absf(ppos.x - global_position.x) > 4.0:
		sprite.set_facing(ppos.x < global_position.x)
	var lethal := state == "charge" or arch == "chaser" or (arch == "hopper" and ground and not on_floor) or (arch == "flyer" and absf(vel.x) + absf(vel.y) > speed * 0.8)
	if lethal and tank != null and contact_cd <= 0.0 and global_position.distance_to(ppos) < radius * 0.8 + 10.0:
		contact_cd = 0.8
		tank.take_contact(global_position)
	elif lethal and player and player.alive and contact_cd <= 0.0 and player.is_vulnerable():
		if global_position.distance_to(ppos) < radius * 0.8 + player.hit_radius:
			contact_cd = 0.8
			arena.damage_player(global_position)


func confine_to_arena() -> void:
	var lr: Rect2 = arena.lock_rect
	var inset := maxf(16.0, sprite.body_radius)
	global_position.x = clampf(global_position.x, lr.position.x + inset, lr.end.x - inset)


func in_rock(p: Vector2) -> bool:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = p
	q.collision_mask = 1
	for hit in get_world_2d().direct_space_state.intersect_point(q, 4):
		if hit.collider is StaticBody2D:
			return true
	return false


# A flier pressed flat against rock climbs (or, under an overhang, sinks) along its face instead of hanging there.
func _slide_off_rock(delta: float) -> Vector2:
	var climb := speed * 0.6 * delta
	for dy in [-climb, climb]:
		if not in_rock(global_position + Vector2(0.0, dy)):
			return Vector2(0.0, dy)
	return Vector2.ZERO


func _ray(from: Vector2, to: Vector2) -> Dictionary:
	var q := PhysicsRayQueryParameters2D.create(from, to, 3)
	q.collide_with_areas = false
	return get_world_2d().direct_space_state.intersect_ray(q)


func _move_ground(delta: float) -> void:
	vel.y = minf(vel.y + GRAVITY * delta, 900.0)
	wall_t = maxf(0.0, wall_t - delta)
	vault_cd = maxf(0.0, vault_cd - delta)
	var dx := vel.x * delta
	var blocked := false
	if absf(dx) > 0.01:
		var sx := signf(dx)
		var chest := global_position.y
		var toward := arch in CLOSERS and sx == signf(goal_pos.x - global_position.x)
		if not _ray(Vector2(global_position.x, chest), Vector2(global_position.x + dx + sx * radius * 0.6, chest)).is_empty():
			dx = 0.0
			vel.x = 0.0
			blocked = toward
			wall_dir = sx
			wall_t = 0.6
			if arch == "hopper" and on_floor:
				vel.y = -520.0
			elif toward and on_floor and state != "charge":
				_try_vault(sx)
		elif on_floor and state != "charge":
			# A low overhang can clear the chest ray but trap a fighter under its lip.
			if toward and goal_pos.y < global_position.y + foot - 30.0:
				_try_vault(sx)
			var probe := global_position.x + dx + sx * radius * 0.5
			var below: bool = goal_pos.y > global_position.y + foot + 30.0
			var reach := minf(goal_pos.y + 48.0, arena._fall_limit(probe) - 24.0) if below else global_position.y + foot + 70.0
			if on_floor and _ray(Vector2(probe, global_position.y + foot - 16.0), Vector2(probe, reach)).is_empty():
				dx = 0.0
				vel.x = -vel.x * 0.2
				blocked = toward
				wall_dir = sx
				wall_t = 0.6
	# Pressing toward the target against a wall or gap it cannot cross feeds the stranded respawn inside a lock.
	# The small bounce off a ledge does not count as progress; only real travel clears it.
	if blocked:
		blocked_t += delta
	elif absf(dx) > speed * delta * 0.3:
		blocked_t = 0.0
	global_position.x += dx
	var feet := global_position.y + foot
	var dy := vel.y * delta
	if vel.y >= 0.0:
		var hit := _ray(Vector2(global_position.x, feet - 18.0), Vector2(global_position.x, feet + dy + 2.0))
		if not hit.is_empty():
			global_position.y = hit.position.y - foot
			vel.y = 0.0
			on_floor = true
			return
	global_position.y += dy
	on_floor = false


# A closer walled by a low step, with its target level or higher, hops onto it instead of pressing into the face.
func _try_vault(sx: float) -> void:
	var feet := global_position.y + foot
	if vault_cd > 0.0 or goal_pos.y > feet + DROP_GAP:
		return
	var x := global_position.x + sx * (radius * 0.6 + 24.0)
	if _locked() and (x < arena.lock_rect.position.x or x > arena.lock_rect.end.x):
		return
	var top := _ray(Vector2(x, feet - VAULT_RISE - 20.0), Vector2(x, feet - 8.0))
	if top.is_empty():
		return
	var rise: float = feet - top.position.y
	if rise > VAULT_RISE:
		return
	var chest := global_position.y
	if not _ray(Vector2(global_position.x, chest), Vector2(global_position.x, chest - rise - 30.0)).is_empty():
		return
	vault_cd = 1.2
	vel.y = -sqrt(2.0 * GRAVITY * (rise + 30.0))
	on_floor = false


func _separate(delta: float) -> void:
	for other in arena.monsters:
		if other == self or not other.alive:
			continue
		var d: Vector2 = global_position - other.global_position
		var min_d: float = (radius + other.radius) * 0.75 * maxf(float(def.get("spacing", 1.0)), float(other.def.get("spacing", 1.0)))
		var l := d.length()
		if l < min_d and l > 0.01:
			var push := d / l * (min_d - l) * clampf(delta * 8.0, 0.0, 1.0) * (0.3 if elite else 1.0)
			if ground:
				push.y = 0.0
				# Crowding never shoves a walker into the rock it is standing against.
				if absf(push.x) > 0.01 and not _ray(global_position, global_position + Vector2(push.x + signf(push.x) * radius * 0.6, 0.0)).is_empty():
					continue
			global_position += push


func _tick_ai(delta: float, ppos: Vector2) -> void:
	if windup > 0.0:
		windup -= delta
		vel = vel.lerp(Vector2.ZERO, clampf(delta * 6.0, 0.0, 1.0))
		if windup <= 0.0:
			_release_attack()
		return
	if busy > 0.0:
		busy -= delta
		vel = vel.lerp(Vector2.ZERO, clampf(delta * 4.0, 0.0, 1.0))
		if busy <= 0.0:
			state = "move"
			sprite.play("move")
		return
	if state == "charge":
		_tick_charge(delta)
		return
	for i in attack_cds.size():
		attack_cds[i] -= delta
	tactic_t -= delta
	if tactic_t <= 0.0:
		tactic_t = randf_range(0.4, 0.6)
		_tactics(ppos)
	flank_t = maxf(0.0, flank_t - delta)
	var to_p := ppos - global_position
	var dist := to_p.length()
	var dir := to_p / maxf(dist, 0.01)
	var desired := Vector2.ZERO
	var range_pref: float = Db.ARCH.get(arch, {}).get("range", 0.0)
	match arch:
		"hopper":
			hop_t -= delta
			if hop_t <= 0.0:
				hop_t = randf_range(0.9, 1.4)
				if ground and on_floor:
					vel = Vector2(signf(_lead(0.4).x - global_position.x) * speed * randf_range(1.6, 2.4), -randf_range(420.0, 620.0))
				sprite.play("move", true)
			if on_floor:
				vel.x = lerpf(vel.x, 0.0, clampf(delta * 6.0, 0.0, 1.0))
			_try_attack(dist)
			return
		"spore":
			if global_position.distance_to(wander_target) < 20.0 or state_t > 3.0:
				state_t = 0.0
				var vr: Rect2 = arena.view_rect.grow(-60.0)
				var base := global_position
				if _locked():
					var b := _fight_bounds()
					vr = Rect2(b.x, vr.position.y, maxf(1.0, b.y - b.x), vr.size.y)
					base = global_position.lerp(ppos, 0.3)
				wander_target = (base + Vector2(randf_range(-200, 200), randf_range(-150, 150))).clamp(vr.position, vr.end)
			desired = (wander_target - global_position).normalized() * speed
		"chaser", "brute":
			var aim := _lead(0.3)
			if flank_t > 0.0:
				aim.x = ppos.x + flank_side * maxf(melee_reach * 0.7, 30.0)
				if signf(global_position.x - ppos.x) == flank_side and absf(to_p.x) < maxf(melee_reach, 60.0):
					flank_t = 0.0
			if ground:
				var ax := aim.x - global_position.x
				desired = Vector2(signf(ax) * speed if absf(ax) > 10.0 else 0.0, 0.0)
			else:
				desired = (aim - global_position).normalized() * speed
			if arch == "brute" and melee_reach > 0.0:
				if absf(to_p.x) < melee_reach * 0.55 and flank_t <= 0.0:
					desired = Vector2.ZERO
			elif arch == "brute" and dist < 110.0:
				desired = -dir * speed * 0.3
		"skirmisher", "hover", "archer", "healer", "bomber":
			if ground:
				var gap := absf(to_p.x)
				var push := 0.0
				if gap > range_pref * 0.7 + 30.0:
					push = signf(to_p.x)
				elif gap < range_pref * 0.5:
					push = -signf(to_p.x)
				else:
					# Inside its band a shooter keeps stepping instead of planting, so it is never a still target.
					pace_t -= delta
					if pace_t <= 0.0:
						pace_t = randf_range(0.7, 1.4)
						orbit_dir = -orbit_dir
					push = orbit_dir * 0.3
				desired = Vector2(push * speed, 0.0)
			else:
				side_lock = maxf(0.0, side_lock - delta)
				# Holds its side while the target passes underneath instead of swinging across each time.
				if (side_lock <= 0.0 and absf(to_p.x) > 24.0) or hover_side == 0.0:
					hover_side = -signf(to_p.x) if absf(to_p.x) > 1.0 else orbit_dir
				var reach := range_pref * 0.75
				var bob := sin(Time.get_ticks_msec() / 700.0 + get_instance_id() % 11) * 30.0
				var anchor := Vector2(_lead(0.25).x, ppos.y) + Vector2(hover_side * reach, -70.0 + bob)
				if _locked():
					# A firing spot behind a barrier pins the flier to the wall; cross over the target instead.
					var b := _fight_bounds()
					var other := ppos.x - hover_side * reach
					if (anchor.x < b.x or anchor.x > b.y) and other >= b.x and other <= b.y:
						hover_side = -hover_side
						side_lock = 1.5
						anchor.x = other
					anchor.x = clampf(anchor.x, b.x, b.y)
				desired = (anchor - global_position).limit_length(speed * 1.5)
				if desired.length() < 20.0:
					desired = Vector2(0.0, orbit_dir * speed * 0.3)
			if randf() < delta * 0.25:
				orbit_dir = -orbit_dir
		"flyer":
			# Weave in, hitch back for a beat, commit one straight dive through the target's path, then peel off.
			dive_t -= delta
			match fly_mode:
				"tell":
					desired = -charge_dir * speed * 0.25
					if dive_t <= 0.0:
						fly_mode = "commit"
						dive_t = clampf(dist / (speed * 1.25) + 0.2, 0.35, 0.9)
				"commit":
					desired = charge_dir * speed * 1.25
					if dive_t <= 0.0:
						fly_mode = "peel"
						dive_t = randf_range(0.7, 1.2)
				"peel":
					desired = (-charge_dir + Vector2(0.0, -0.7) + charge_dir.orthogonal() * orbit_dir * 0.5).normalized() * speed
					if dive_t <= 0.0:
						fly_mode = ""
						dive_t = randf_range(0.3, 0.8)
				_:
					var to_l := (_lead(0.35) - global_position).normalized()
					var weave := to_l.orthogonal() * sin(Time.get_ticks_msec() / 300.0 + get_instance_id() % 7) * (1.2 if dist > 220.0 else 0.4)
					desired = (to_l + weave).normalized() * speed
					if dist < 120.0:
						desired = (dir.orthogonal() * orbit_dir + -dir * 0.6).normalized() * speed
					elif dist < 230.0 and dive_t <= 0.0 and _pressure_turn("dive", DIVE_GAP):
						fly_mode = "tell"
						dive_t = 0.2
						charge_dir = to_l
						sprite.flash(0.7, _telegraph_color, 1.4)
		"charger":
			if ground:
				# Hold a run-up lane, close enough to threaten and far enough to read the charge coming.
				var gap := absf(to_p.x)
				if gap > 340.0:
					desired.x = signf(to_p.x) * speed * 0.8
				elif gap < 200.0:
					desired.x = (-signf(to_p.x) if gap > 1.0 else orbit_dir) * speed * 0.7
				else:
					desired.x = orbit_dir * speed * 0.25
			elif dist > 340.0:
				desired = dir * speed * 0.7
			else:
				desired = dir.orthogonal() * orbit_dir * speed * 0.6
	if ground and wall_t > 0.0:
		# A pace or backstep that just met a wall or drop turns around instead of pressing into it.
		if signf(orbit_dir) == wall_dir:
			orbit_dir = -orbit_dir
		if desired.x != 0.0 and signf(desired.x) == wall_dir and signf(desired.x) != signf(to_p.x):
			desired.x = -wall_dir * speed * 0.3
	if _locked():
		desired.x = _hold_inside(desired.x, to_p, dist)
		if ground:
			desired.x = _descend(desired.x, to_p, delta)
	else:
		descending = false
		unreachable_t = 0.0
		blocked_t = 0.0
	if ground:
		vel.x = lerpf(vel.x, desired.x if absf(to_p.x) > 12.0 or descending or flank_t > 0.0 else 0.0, clampf(delta * 5.0, 0.0, 1.0))
	else:
		vel = vel.lerp(desired, clampf(delta * 5.0, 0.0, 1.0))
	if arch == "healer":
		heal_t -= delta
		if heal_t <= 0.0:
			heal_t = 4.5
			_heal_allies()
	if absf(vel.x) + (0.0 if ground else absf(vel.y)) > 10.0:
		sprite.play("move")
	else:
		sprite.play("idle")
	if fly_mode != "tell" and fly_mode != "commit":
		_try_attack(dist)


# Smoothed target velocity for a short lead; a retarget jump resets it instead of flinging the estimate.
func _track_goal(p: Vector2, delta: float) -> void:
	var step := (p - last_goal) / maxf(delta, 0.001)
	last_goal = p
	if step.length() > 1500.0:
		goal_vel = Vector2.ZERO
	else:
		goal_vel = goal_vel.lerp(step, clampf(delta * 5.0, 0.0, 1.0))


# Where the target will be in t seconds. The lead never turns a pursuer away from its target.
func _lead(t: float) -> Vector2:
	var p := goal_pos + Vector2(clampf(goal_vel.x * t, -110.0, 110.0), clampf(goal_vel.y * t, -60.0, 60.0))
	if signf(p.x - global_position.x) != signf(goal_pos.x - global_position.x):
		p.x = goal_pos.x
	return p


func _tactics(ppos: Vector2) -> void:
	if arch == "brute" and ground and not elite and on_floor and melee_reach > 0.0 and flank_t <= 0.0 and not descending:
		_pick_flank(ppos)
	elif arch == "hover" and not ground and side_lock <= 0.0 and hover_side != 0.0:
		_spread_hover(ppos)


# A blade fighter queued behind an ally on the same side walks around to the target's open back,
# but only along a walkable floor with no wall between and a spot inside the barriers.
func _pick_flank(ppos: Vector2) -> void:
	var feet := global_position.y + foot
	var my_side := signf(global_position.x - ppos.x)
	if my_side == 0.0 or absf(ppos.y - feet) > 80.0 or absf(ppos.x - global_position.x) > 300.0:
		return
	var ahead := 0
	for m in arena.monsters:
		if m == self or not is_instance_valid(m) or not m.alive or m.is_boss or not m.ground or not (m.arch in CLOSERS):
			continue
		var dx: float = m.global_position.x - ppos.x
		if absf(dx) > 260.0 or absf(m.global_position.y + m.foot - feet) > 60.0:
			continue
		if signf(dx) != my_side:
			return
		if absf(dx) < absf(global_position.x - ppos.x):
			ahead += 1
	if ahead == 0:
		return
	var spot := ppos.x - my_side * maxf(melee_reach * 0.7, 30.0)
	if _locked():
		var b := _fight_bounds()
		if spot < b.x or spot > b.y:
			return
	if not _ray(global_position, Vector2(spot, global_position.y)).is_empty():
		return
	if _ray(Vector2(spot, feet - 20.0), Vector2(spot, feet + 40.0)).is_empty():
		return
	flank_side = -my_side
	flank_t = 2.5


# Casters crowding one side of the target split, so their fire comes from both sides.
func _spread_hover(ppos: Vector2) -> void:
	var same := 0
	for m in arena.monsters:
		if m == self or not is_instance_valid(m) or not m.alive or m.is_boss or m.arch != "hover":
			continue
		if absf(m.global_position.x - ppos.x) > 500.0:
			continue
		if signf(m.global_position.x - ppos.x) != hover_side:
			return
		same += 1
	if same == 0:
		return
	var other := ppos.x - hover_side * float(Db.ARCH.hover.range) * 0.75
	if _locked():
		var b := _fight_bounds()
		if other < b.x or other > b.y:
			return
	hover_side = -hover_side
	side_lock = 2.5


# Melee swings, dives and charges on one target take turns, so pressure arrives as a rhythm instead of one stacked hit.
func _pressure_turn(tag: String, gap: float) -> bool:
	var key := "%s:%d" % [tag, aggro.get_instance_id() if aggro != null else 0]
	var turns: Dictionary = arena.get_meta("pressure_turns") if arena.has_meta("pressure_turns") else {}
	if _crew_clock < float(turns.get(key, -1.0)):
		return false
	turns[key] = _crew_clock + gap
	arena.set_meta("pressure_turns", turns)
	return true


func _locked() -> bool:
	return not is_boss and arena.lock_state != ""


func _fight_bounds() -> Vector2:
	var r: Rect2 = arena.lock_rect
	var m := minf(EDGE_MARGIN + radius, r.size.x * 0.25)
	return Vector2(r.position.x + m, r.end.x - m)


# Backing away from the target never ends against a barrier. A fighter left out at an edge
# with its target away from it walks back in. The 24px band between the hold and drift lines stops jitter.
func _hold_inside(dx: float, to_p: Vector2, dist: float) -> float:
	var b := _fight_bounds()
	var x := global_position.x
	var away := dx != 0.0 and signf(dx) != signf(to_p.x)
	if away and ((dx < 0.0 and x <= b.x + 24.0) or (dx > 0.0 and x >= b.y - 24.0)):
		orbit_dir = -orbit_dir
		dx = 0.0
	if absf(dx) < speed * 0.2 and dist > 140.0 and (x < b.x or x > b.y):
		dx = signf(clampf(x, b.x, b.y) - x) * speed * 0.6
	return dx


# A ground fighter above its target leaves the ledge, whatever its preferred range. If the path toward
# the target is walled off, it tries the other edge.
func _descend(dx: float, to_p: Vector2, delta: float) -> float:
	var moved := absf(global_position.x - last_x)
	last_x = global_position.x
	if not on_floor:
		unreachable_t = 0.0
		return dx
	if goal_pos.y <= global_position.y + foot + DROP_GAP:
		descending = false
		unreachable_t = 0.0
		return dx
	if not descending:
		descending = true
		descend_dir = signf(to_p.x) if absf(to_p.x) > 1.0 else orbit_dir
		stuck_t = 0.0
	unreachable_t += delta
	if moved < speed * delta * 0.15:
		stuck_t += delta
		if stuck_t > 0.5:
			stuck_t = 0.0
			descend_dir = -descend_dir
	else:
		stuck_t = 0.0
	return descend_dir * speed


func _try_attack(dist: float) -> void:
	var atks: Array = def.get("atk", [])
	for i in atks.size():
		if attack_cds[i] <= 0.0:
			var a: Dictionary = atks[i]
			# A swing or ground charge at a target on another level cannot connect; it waits instead of
			# spending its turn and cooldown on a certain miss.
			var rise := absf(goal_pos.y - global_position.y)
			if a.p == "melee" and (dist > radius + float(a.get("reach", 46.0)) + 10.0 or rise > radius + 60.0 or not _pressure_turn("melee", MELEE_GAP)):
				continue
			if a.p == "trail" and ground and (dist > 560.0 or rise > 150.0 or not _pressure_turn("charge", CHARGE_GAP)):
				continue
			if a.p == "lob" and dist > float(a.get("range", 560.0)):
				continue
			if a.p != "melee" and a.p != "trail" and dist <= 900.0 and not _crew_turn():
				continue
			attack_cds[i] = float(a.cd) * randf_range(0.85, 1.2) * arena.cooldown_mult * cd_scale
			if a.p == "trail":
				_begin_charge(a)
				return
			if dist > 900.0:
				return
			_begin_attack(a, i)
			return


func _crew_turn() -> bool:
	var crew := String(def.get("crew", ""))
	if crew == "":
		return true
	var turns: Dictionary = arena.get_meta("crew_turns") if arena.has_meta("crew_turns") else {}
	if _crew_clock < float(turns.get(crew, -1.0)):
		return false
	turns[crew] = _crew_clock + CREW_GAP
	arena.set_meta("crew_turns", turns)
	return true


func _begin_attack(a: Dictionary, index: int) -> void:
	pending_attack = a
	if kind_id == "goblin" and a.p == "lob" and arena.lock_state == "waves" and arena.region.id in ["woodland", "causeway"]:
		# Commit to a lane on the windup. Reversing or jumping can beat the volley.
		var bridge: bool = arena.region.id == "causeway"
		pending_attack = a.duplicate()
		pending_attack.n = 5 if bridge or arena.wave == 2 else 3
		pending_attack.spread = 264.0 if pending_attack.n == 5 else 144.0
		pending_attack.landing = Vector2(_lead(0.55 if bridge else 0.38).x, goal_pos.y)
	state = "attack"
	windup = float(a.get("windup", 0.42 if not elite else 0.55))
	var anim := "attack%d" % (index % 3 + 1)
	if a.p == "summon" and sprite.has_anim("summon"):
		anim = "summon"
	if not sprite.has_anim(anim):
		anim = "attack1"
	var anim_len := sprite.anim_length(anim)
	sprite.play(anim, true, maxf(1.0, anim_len / (windup + 0.25)))
	sprite.flash(0.65, _telegraph_color, 1.6)


func _release_attack() -> void:
	busy = Patterns.fire(arena, pending_attack, self) * 0.6 + 0.2
	pending_attack = {}


func _begin_charge(a: Dictionary) -> void:
	state = "charge"
	charge_left = -0.55
	trail_kind = a.get("kind", "orb")
	# Aim at whoever holds aggro, the same target it was closing on, a step ahead of where it is heading.
	var ppos: Vector2 = _lead(0.3)
	charge_dir = (ppos - global_position).normalized()
	if ground:
		charge_dir = Vector2(signf(ppos.x - global_position.x), 0.0)
	arena.telegraph_line(global_position, charge_dir.angle(), 700.0, 0.55, _telegraph_color)
	sprite.flash(0.8, _telegraph_color, 1.5)
	sprite.play("attack1", true)
	sprite.set_facing(charge_dir.x < 0.0)


func _tick_charge(delta: float) -> void:
	charge_left += delta
	if charge_left < 0.0:
		vel = Vector2.ZERO
		return
	if charge_left > 0.62:
		state = "move"
		busy = 0.5
		return
	if ground:
		vel.x = charge_dir.x * speed * 4.6
	else:
		vel = charge_dir * speed * 4.6
	sprite.play("move")
	trail_t -= delta
	if trail_t <= 0.0 and trail_kind != "":
		trail_t = 0.06
		var b = arena.enemy_bullets.spawn(global_position, charge_dir.angle() + PI * 0.5 * (1 if randi() % 2 == 0 else -1), 40.0, trail_kind, arena.bullet_colors[0])
		b.accel = 30.0


# A close swing: lands on whoever stands in front of the blade when the windup ends, so stepping back dodges it.
func melee(a: Dictionary) -> float:
	var reach := radius + float(a.get("reach", 46.0))
	var dir := -1.0 if sprite.facing_left else 1.0
	var origin := global_position + Vector2(0, (foot if ground else 0.0) * 0.35)
	arena.fx.slash(origin, 0.0 if dir > 0.0 else PI, reach, 120.0, _telegraph_color.lerp(Color.WHITE, 0.4), elite)
	Ctx.audio.sfx("slash2" if elite else "slash1", -9.0, randf_range(0.75, 0.9))
	var in_arc := func(p: Vector2) -> bool:
		var d := p - global_position
		return d.x * dir > -radius * 0.4 and absf(d.x) < reach and absf(d.y) < radius + 44.0
	if aggro != null and is_instance_valid(aggro) and in_arc.call(aggro.core_position()):
		aggro.take_contact(global_position)
	elif arena.player and arena.player.alive and arena.player.is_vulnerable() and in_arc.call(arena.player.global_position):
		arena.damage_player(global_position)
	if elite:
		arena.shake(3.0)
	return float(a.get("recover", 0.45))


func _heal_allies() -> void:
	var best = null
	for m in arena.monsters:
		if m != self and m.alive and m.hp < m.max_hp and global_position.distance_to(m.global_position) < 360.0:
			if best == null or m.hp / m.max_hp < best.hp / best.max_hp:
				best = m
	if best:
		best.hp = minf(best.max_hp, best.hp + best.max_hp * 0.35)
		arena.fx.anim_fx(best.global_position, "priest_heal", 2.0)
		sprite.play("heal", true)
		busy = 0.5
		Ctx.audio.sfx("heal", -10.0, 1.3)


func stun(t: float) -> void:
	if is_boss:
		return
	stun_t = maxf(stun_t, t)
	windup = 0.0
	fly_mode = ""
	flank_t = 0.0
	if state == "attack" or state == "charge":
		state = "move"


func add_affix(a: String) -> void:
	if affixes.has(a):
		return
	affixes.append(a)
	max_hp *= 1.12
	hp = max_hp
	match a:
		"hasted":
			speed *= 1.4
			cd_scale *= 0.7
		"warded":
			shield_max = max_hp * 0.45
			shield = shield_max
	sprite.set_outline(Color(Db.AFFIXES[a].color, 0.9))


func affix_names() -> String:
	var out: Array = []
	for a in affixes:
		out.append(String(Db.AFFIXES[a].name).to_upper())
	return "  ".join(out)


func _tick_affixes(delta: float) -> void:
	if affixes.has("burning"):
		burn_t -= delta
		if burn_t <= 0.0:
			burn_t = 0.3
			var b
			if ground:
				b = arena.enemy_bullets.spawn(global_position + Vector2(randf_range(-6, 6), foot - 6.0), -PI * 0.5, 10.0, "fire", Color(1.0, 0.5, 0.15))
				b.life = 2.4
			else:
				b = arena.enemy_bullets.spawn(global_position, PI * 0.5, 80.0, "fire", Color(1.0, 0.5, 0.15))
				b.life = 4.0
	if affixes.has("vampiric"):
		vamp_t -= delta
		if vamp_t <= 0.0:
			vamp_t = 1.0
			for o in arena.monsters:
				if is_instance_valid(o) and o.alive and o != self and not o.is_boss and o.global_position.distance_to(global_position) < 180.0 and o.hp < o.max_hp:
					o.hp = minf(o.max_hp, o.hp + o.max_hp * 0.05)
					arena.fx.spark(o.global_position + Vector2(0, -o.radius), Color(1.0, 0.25, 0.3), 3)
	if not affixes.is_empty():
		queue_redraw()


func _draw() -> void:
	if affixes.is_empty() or not alive:
		return
	var t := Time.get_ticks_msec() / 1000.0
	var fy: float = foot if ground else radius * 0.6
	for i in affixes.size():
		var col: Color = Db.AFFIXES[affixes[i]].color
		var w := radius * (1.25 + 0.12 * sin(t * 4.0 + i * 2.0)) + i * 4.0
		draw_set_transform(Vector2(0, fy), 0.0, Vector2(1.0, 0.32))
		draw_arc(Vector2.ZERO, w, 0, TAU, 32, Color(col, 0.55), 2.0)
		draw_circle(Vector2.ZERO, w * 0.8, Color(col, 0.08))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if shield > 0.0:
		var a := 0.25 + 0.25 * shield / maxf(1.0, shield_max)
		draw_arc(Vector2(0, -radius * 0.3), radius * 1.35, 0, TAU, 40, Color(0.65, 0.85, 1.0, a + 0.2), 2.0)
		draw_circle(Vector2(0, -radius * 0.3), radius * 1.35, Color(0.6, 0.8, 1.0, a * 0.35))
	var n := affixes.size()
	for i in n:
		var tex := _sigil(affixes[i])
		var p := Vector2((i - (n - 1) * 0.5) * 13.0 - 6.0, -radius * 2.0 - 26.0)
		if tex != null:
			draw_texture(tex, p)
		else:
			draw_circle(p + Vector2(6, 6), 4.0, Db.AFFIXES[affixes[i]].color)


static func _sigil(a: String) -> Texture2D:
	if not _sigils.has(a):
		var path := "res://assets/onslaught/affixes/%s.png" % a
		_sigils[a] = load(path) if ResourceLoader.exists(path) else null
	return _sigils[a]


static func shot_attack(kind: String) -> String:
	return "pierce" if kind in ["arrow", "spear", "heart_arrow"] else "magic"


func hit_material() -> String:
	if "skeleton" in kind_id:
		return ""
	if kind_id in SPECTRAL:
		return "spectral"
	if kind_id in ARMORED:
		return "armor"
	return "flesh"


func hit(dmg: float, from: Vector2, knock := 0.0) -> bool:
	impact_sounded = false
	if not alive or not targetable:
		return false
	if shield > 0.0:
		var soak := minf(shield, dmg)
		shield -= soak
		dmg -= soak
		arena.fx.spark(global_position + (from - global_position).normalized() * radius, Color(0.7, 0.85, 1.0), 3)
		if shield <= 0.0:
			arena.fx.shockwave(global_position, radius * 2.5, Color(0.7, 0.85, 1.0))
			Ctx.audio.sfx("deflect", -6.0, 0.7)
		if dmg <= 0.0:
			sprite.flash(0.4, Color(0.7, 0.85, 1.0))
			return false
	var guarded := false
	if guard_front and state != "attack" and windup <= 0.0:
		var facing := Vector2.LEFT if sprite.facing_left else Vector2.RIGHT
		if (from - global_position).dot(facing) > 0.0:
			guarded = true
			dmg *= 0.35
			arena.fx.spark(global_position + (from - global_position).normalized() * radius, Color(0.8, 0.9, 1.0), 4)
			Ctx.audio.sfx("iron_clash", -8.0, 0.94, 0.09, 0.12)
	if "skeleton" in kind_id:
		Ctx.audio.sfx("bone_crack", -10.0, 0.92, 0.15, 0.11)
	elif incoming_attack != "" and not guarded:
		impact_sounded = Ctx.audio.impact(hit_material(), incoming_attack)
	hp -= dmg
	sprite.flash(0.9)
	arena.fx.damage_number(global_position + Vector2(randf_range(-10, 10), -radius - 10.0), dmg, elite)
	if knock > 0.0 and not elite:
		var kv := (global_position - from).normalized() * knock
		if ground:
			kv = Vector2(signf(kv.x) * knock, -knock * 0.4)
		vel += kv
		hit_stun = 0.12
	if hp <= 0.0:
		_die()
		return true
	if not elite and windup <= 0.0 and busy <= 0.0 and state != "charge" and sprite.anim != "hurt":
		sprite.play("hurt", true)
	return false


func _die() -> void:
	alive = false
	targetable = false
	queue_redraw()
	if affixes.has("splitting"):
		for i in 2:
			arena.spawn_minion.call_deferred(global_position)
		arena.fx.burst(global_position, Color(0.75, 0.45, 1.0), 30.0)
	if affixes.has("volatile"):
		for i in 16:
			arena.enemy_bullets.spawn(global_position, TAU * i / 16.0, 140.0, "arcane", Color(1.0, 0.9, 0.6))
		arena.fx.shockwave(global_position, 60.0, Color(1.0, 0.9, 0.6))
		Ctx.audio.sfx("explosion", -6.0)
	var death: Dictionary = def.get("death", {})
	if not death.is_empty():
		Patterns.fire(arena, death, self)
	sprite.play("death", true)
	sprite.flash(1.0, Color.WHITE, 3.0)
	died.emit(self)
	var tw := create_tween()
	tw.tween_interval(maxf(0.35, sprite.anim_length("death")))
	tw.tween_method(sprite.set_dissolve, 0.0, 1.0, 0.45)
	tw.tween_callback(queue_free)


func follows_aggro() -> bool:
	return not is_boss and arch in AGGRO_ARCHS


func add_threat(src, amount: float) -> void:
	if not follows_aggro():
		return
	var key = src if src != null else "player"
	threat[key] = float(threat.get(key, 0.0)) + amount


func threat_of(key) -> float:
	if key == null or (key is String and key == "player"):
		return float(threat.get("player", 0.0)) + PLAYER_BASE_THREAT
	return float(threat.get(key, 0.0))


func top_threat() -> float:
	var best := threat_of("player")
	for k in threat:
		if not (k is String) and is_instance_valid(k):
			best = maxf(best, float(threat[k]))
	return best


func _update_aggro(delta: float) -> void:
	taunt_lock = maxf(0.0, taunt_lock - delta)
	taunt_immune = maxf(0.0, taunt_immune - delta)
	if aggro != null and (not is_instance_valid(aggro) or aggro.downed):
		if is_instance_valid(aggro):
			threat.erase(aggro)
		aggro = null
		taunt_lock = 0.0
	if not follows_aggro():
		aggro = null
		return
	for k in threat.keys():
		if not (k is String) and not is_instance_valid(k):
			threat.erase(k)
		else:
			threat[k] = float(threat[k]) * (1.0 - THREAT_DECAY * delta)
	if taunt_lock > 0.0:
		return
	retarget_t -= delta
	if retarget_t > 0.0:
		return
	retarget_t = 0.5
	var current_val := threat_of(aggro if aggro != null else "player")
	var best = aggro
	var best_val := current_val
	if aggro != null and threat_of("player") > best_val * SWITCH_MARGIN:
		best = null
		best_val = threat_of("player")
	for k in threat:
		if k is String or k == aggro or k.downed:
			continue
		if float(threat[k]) > best_val * SWITCH_MARGIN:
			best = k
			best_val = float(threat[k])
	aggro = best


func taunted_by(tank: Node2D) -> bool:
	if not follows_aggro() or taunt_immune > 0.0:
		return false
	threat[tank] = top_threat() * 1.3 + 30.0
	aggro = tank
	taunt_lock = 3.0
	taunt_immune = 9.0
	return true
