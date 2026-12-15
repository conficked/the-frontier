extends "res://campaign/runtime/expedition_knight.gd"

const Ctx = preload("res://campaign/onslaught/ctx.gd")
const Db = preload("res://campaign/onslaught/db.gd")

const SPRITE_SCALE := 2.0
const RUNNING_ATTACK := preload("res://campaign/onslaught/running_attack.gdshader")
const STRIDE_BOB := [0, -1, 0, 1, 0, -1, 0, 1]
const RELEASE_FRAME := {"archer": 6, "wizard": 2, "priest": 4}
# Melee classes whose third combo pose is a bow: the arrow leaves on this attack3 frame instead of a melee strike.
const FINISHER_RELEASE := {"soldier": 7}
# Zerie poses where the feet are airborne or hidden behind a weapon sweep.
const COVERED_FEET := {
	"knight": {"attack2": [1, 2]},
	"soldier": {"attack": [3, 4, 5], "attack2": [1, 2, 3, 4, 5]},
	"swordsman": {"attack": [3, 4, 5], "attack2": [1, 2, 6, 7, 8, 9]},
	"armored_axeman": {"attack2": [5, 6], "attack3": [1, 2, 3, 4]},
}
# The manifest foot is the idle bbox bottom; the Swordsman's lowered sabre tip reaches three rows below the boots.
const SOLE_ROW := {"swordsman": 57}
const ANIM_MAP := {"idle": ["idle"], "run": ["move"], "jump": ["move"], "fall": ["move"],
	"attack": ["attack1"], "attack2": ["attack2", "attack1"], "attack3": ["attack3", "attack2", "attack1"],
	"hurt": ["hurt"], "death": ["death"], "roll": ["move"], "block": ["block", "idle"], "block_idle": ["block", "idle"],
	"wall_slide": ["move"], "ledge_grab": ["idle"], "cast": ["attack1"], "heal": ["heal", "attack1"]}
const GUARD_MAX := 100.0
const GUARD_PER_SHOT := 5.0
const GUARD_PER_BLOW := 25.0
const GUARD_RECOVER := 45.0
const GUARD_RECOVER_DELAY := 0.35
# m_knight block.png: frame 0 is the sword-out start, 1-2 lift the shield, 3 is the settled raised guard.
const BLOCK_RAISE_FROM := 1
const BLOCK_HOLD_FRAME := 3
const BLOCK_RAISE_STEP := 0.04

var world
var class_id := "knight"
var cdef: Dictionary
var hearts := 5
var max_hearts := 5
var mercy := 1.3
var meter := 0.0
var potions := 2
var max_potions := 2
var hit_radius := 4.5
var graze_radius := 26.0
var hits_taken := 0
var weapon_mult := 1.0
var meter_gain := 1.0
var art_mult := 1.0
var art_invuln := 1.0
var skill_cd := 0.0
var fire_cd := 0.0
var cast_time := 0.0
var _cast_duration := 0.0
var _stride_time := 0.0
var _run_attack := ShaderMaterial.new()
var drink_t := 0.0
var guarding := false
var brace_t := 0.0
var guard := GUARD_MAX
var guard_broken := false
var _guard_held := false
var _guard_latched := false
var _guard_rest := 0.0
var _guard_raise_t := 0.0
var sanctuary := 0.0
var rain_t := 0.0
var rain_x := 0.0
var rain_acc := 0.0
var step_t := 0.0
var perfect_cd := 0.0
var sheet: Dictionary
var body: Dictionary
var core_offset := Vector2(0, -15)
var threat := 0.0
var bloodrush := 0
var special_cd := 0.0
var buff_t := 0.0
var buff_mult := 1.0
var bloodlust_t := 0.0
var whirl_t := 0.0
var whirl_acc := 0.0
var cd_mult := 1.0
var special_unlocked := false
var awakened := false
var materialize := 0.0
var overlay: Node2D
var oath_ready := false
var bell_ready := false
var graze_count := 0
var flask_heal := 2
var _was_rolling := false
var _base_factor := 1.0


func setup(w, cid: String) -> void:
	world = w
	class_id = cid
	cdef = Db.CLASSES[cid]
	mobile_attacks = cdef.primary.kind == "melee"
	responsive = true
	hurt_time = 0.2
	sheet = Ctx.assets.actor(cdef.actor)
	body = sheet.body
	core_offset = Vector2(0, -roundf(float(body.h) * 0.38 * SPRITE_SCALE))
	var save: Dictionary = Ctx.save.data
	var armor := Db.gear("armor", class_id, int(save.upgrades.armor))
	var relics_on: Array = save.get("relics_on", [])
	max_hearts = int(cdef.hearts) + int(armor.hearts) + (1 if relics_on.has("thornhide_mantle") else 0)
	hearts = max_hearts
	mercy = armor.mercy
	weapon_mult = Db.gear("weapon", class_id, int(save.upgrades.weapon)).damage
	meter_gain = 1.0 + 0.3 * int(save.upgrades.graze)
	art_mult = 1.0 + 0.6 * int(save.upgrades.seal)
	var cleared: int = Db.story_count(save.cleared)
	special_unlocked = cleared >= int(Db.UNLOCKS.special)
	awakened = cleared >= int(Db.UNLOCKS.awakened)
	if awakened:
		art_mult *= 1.5
	cd_mult = 0.75 if cleared >= int(Db.UNLOCKS.mastery) else 1.0
	art_invuln = 1.0 + 0.5 * int(save.upgrades.seal)
	max_potions = 3 + int(save.upgrades.flask)
	potions = max_potions
	_base_factor = float(cdef.speed) / MOVE_SPEED * (1.0 + 0.1 * int(save.upgrades.step))
	if relics_on.has("hare_charm"):
		_base_factor *= 1.12
	movement_factor = _base_factor
	if relics_on.has("lantern_shard"):
		meter_gain += 0.35
	flask_heal = 3 if relics_on.has("iron_bandage") else 2
	if cdef.primary.kind == "melee":
		swing_sizes = cdef.primary.reach


func _ready() -> void:
	super._ready()
	sprite.scale = Vector2.ONE * SPRITE_SCALE
	overlay = Node2D.new()
	overlay.z_index = 40
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)


func load_frames() -> void:
	frames = {}
	for state_key in ANIM_MAP:
		for anim_name in ANIM_MAP[state_key]:
			if sheet.anims.has(anim_name):
				frames[state_key] = _strip(sheet.anims[anim_name])
				break
	_run_attack.shader = RUNNING_ATTACK
	_run_attack.set_shader_parameter("walk", frames.run[0].atlas)
	_run_attack.set_shader_parameter("baked_shadow", class_id == "soldier")
	_run_attack.set_shader_parameter("shadow_ink", Color8(83, 69, 69))
	animate(0.0)


func _strip(a: Dictionary) -> Array[Texture2D]:
	var tex: Texture2D = Ctx.assets.tex(a.path)
	var out: Array[Texture2D] = []
	for i in int(a.frames):
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(i * int(a.fw), 0, int(a.fw), int(a.fh))
		out.append(at)
	return out


func core_position() -> Vector2:
	return global_position + core_offset


func is_vulnerable() -> bool:
	return not dead and not suspended and invulnerable <= 0.0 and step_t <= 0.0


func gain_meter(v: float) -> void:
	var before := meter
	meter = minf(100.0, meter + v * meter_gain)
	if before < 100.0 and meter >= 100.0:
		Ctx.audio.sfx("meter_full", -4.0)


func _unhandled_input(event: InputEvent) -> void:
	if suspended or dead:
		return
	if event.is_action_pressed("hunt_potion"):
		_drink()
	elif event.is_action_pressed("hunt_art"):
		_art()
	elif event.is_action_pressed("hunt_skill") and cdef.skill.id != "aegis":
		_skill()
	elif event.is_action_pressed("hunt_special"):
		_special()
	else:
		super._unhandled_input(event)


func ladder_direction() -> int:
	var keys := super.ladder_direction()
	return keys if keys != 0 else int(Input.is_action_pressed("climb_down")) - int(Input.is_action_pressed("climb_up"))


func attack() -> bool:
	if cdef.primary.kind == "ranged" or drink_t > 0.0 or guarding or brace_t > 0.0:
		return false
	return super.attack()


func roll() -> bool:
	if drink_t > 0.0:
		return false
	if not super.roll():
		return false
	guarding = false
	invulnerable = maxf(invulnerable, 0.36)
	roll_cooldown = 0.85 * pow(0.85, int(Ctx.save.data.upgrades.step))
	return true


func take_damage(_amount: int, direction: float = 0.0) -> bool:
	return take_hit(global_position - Vector2(direction, 0))


func refresh_relics() -> void:
	var h := hearts
	var old_max := max_hearts
	var p := potions
	setup(world, class_id)
	hearts = clampi(h + maxi(0, max_hearts - old_max), 1, max_hearts)
	potions = mini(p, max_potions)


func take_hit(from: Vector2) -> bool:
	if not is_vulnerable():
		return false
	if oath_ready:
		oath_ready = false
		invulnerable = 0.7
		world.enemy_bullets.cancel_circle(core_position(), 70.0)
		world.fx.shockwave(core_position(), 70.0, Color(0.85, 0.9, 1.0))
		world.fx.text_pop(core_position() + Vector2(0, -40), "OATH HOLDS", Color(0.9, 0.95, 1.0), 1.0)
		Ctx.audio.sfx("deflect", 0.0, 0.8)
		return false
	if hearts <= 1 and bell_ready:
		bell_ready = false
		hearts = 2
		invulnerable = 2.2
		world.bell_toll(core_position())
		state = "hurt"
		state_time = 0.0
		return true
	hearts -= 1
	bloodrush = 0
	hits_taken += 1
	invulnerable = mercy
	drink_t = 0.0
	guarding = false
	combo_buffer = false
	mobility_timer = 0.0
	velocity.x = signf(global_position.x - from.x) * 210.0
	wounded.emit()
	if hearts <= 0:
		dead = true
		state = "death"
		state_time = 0.0
		died.emit()
	else:
		state = "hurt"
		state_time = 0.0
	return true


func retry() -> void:
	super.retry()
	materialize = 0.6
	hearts = max_hearts
	guarding = false
	guard = GUARD_MAX
	guard_broken = false
	_guard_latched = false
	_guard_rest = 0.0
	_guard_raise_t = 0.0
	brace_t = 0.0
	drink_t = 0.0
	whirl_t = 0.0
	whirl_acc = 0.0
	sanctuary = 0.0
	rain_t = 0.0
	cast_time = 0.0
	fire_cd = 0.0
	step_t = 0.0
	skill_cd = 0.0
	invulnerable = 1.5


var _step_t := 0.0


func _physics_process(delta: float) -> void:
	materialize = maxf(0.0, materialize - delta)
	var near := 9999.0
	var cp := core_position()
	if world != null and world.enemy_bullets != null:
		for b in world.enemy_bullets.bullets:
			near = minf(near, absf(b.pos.x - cp.x) + absf(b.pos.y - cp.y))
	threat = move_toward(threat, clampf(1.0 - (near - 50.0) / 130.0, 0.0, 1.0), delta * 6.0)
	if is_on_floor() and absf(velocity.x) > 60.0 and not dead and not suspended:
		_step_t -= delta
		if _step_t <= 0.0:
			_step_t = 0.3
			Ctx.audio.sfx("step1" if randf() < 0.5 else "step2", -24.0, randf_range(0.9, 1.1))
	overlay.queue_redraw()
	skill_cd = maxf(0.0, skill_cd - delta)
	special_cd = maxf(0.0, special_cd - delta)
	buff_t = maxf(0.0, buff_t - delta)
	bloodlust_t = maxf(0.0, bloodlust_t - delta)
	if buff_t <= 0.0 and bloodlust_t <= 0.0:
		buff_mult = 1.0
	if whirl_t > 0.0 and not dead and not suspended:
		whirl_t -= delta
		whirl_acc += delta
		while whirl_acc > 0.12:
			whirl_acc -= 0.12
			for b in world.enemy_bullets.cancel_circle(core_position(), 72.0):
				world.fx.spark(b, Color(1, 0.4, 0.35), 1)
			world.strike_circle(core_position(), 90.0, 14.0 * weapon_mult, self)
			world.fx.shockwave(core_position(), 90.0, Color(1, 0.4, 0.35, 0.5))
			Ctx.audio.hero(class_id, "whirlwind", 1, -4.0)
	fire_cd = maxf(0.0, fire_cd - delta)
	brace_t = maxf(0.0, brace_t - delta)
	cast_time = maxf(0.0, cast_time - delta)
	perfect_cd = maxf(0.0, perfect_cd - delta)
	if suspended or dead:
		guarding = false
		super._physics_process(delta)
		return
	if step_t > 0.0:
		step_t -= delta
	var rolling := mobility_timer > 0.0
	if rolling and not _was_rolling and world.relic("ford_tusk"):
		world.enemy_bullets.cancel_circle(core_position(), 80.0)
		world.fx.shockwave(core_position(), 80.0, Color(0.55, 0.85, 0.8))
		Ctx.audio.sfx("deflect", -8.0, 1.2)
	_was_rolling = rolling
	if world.relic("pyre_ember"):
		gain_meter(2.0 * delta)
	if drink_t > 0.0:
		drink_t -= delta
		if drink_t <= 0.0 and hearts < max_hearts:
			hearts = mini(max_hearts, hearts + flask_heal)
			Ctx.audio.sfx("heal", -2.0)
			world.fx.burst(core_position(), Color(1, 0.35, 0.4), 26.0)
	var slow := 0.45 if drink_t > 0.0 else 1.0
	_tick_guard(delta)
	if guarding:
		slow = minf(slow, 0.4)
	elif brace_t > 0.0:
		slow = minf(slow, 0.75)
	movement_factor = _base_factor * slow
	if Input.is_action_pressed("attack") and state != "attack" and state != "hurt" and drink_t <= 0.0:
		if cdef.primary.kind == "ranged":
			_shoot()
		elif not guarding:
			attack()
	_tick_sanctuary(delta)
	_tick_rain(delta)
	var serial := attack_serial
	var drawing := state == "attack" and combo_stage == 3 and FINISHER_RELEASE.has(class_id) and not strike_emitted
	if drawing:
		strike_emitted = true # Withholds the base melee strike while the bow is drawn.
	var was_attacking := state == "attack"
	super._physics_process(delta)
	if drawing and attack_serial == serial:
		if attack_time >= _finisher_release() and state != "hurt" and not dead:
			_loose_finisher()
		elif state == "attack":
			strike_emitted = false
	# A held swing re-arms on the frame it ends (the same instant the next frame's held check would),
	# so the idle pose never flashes between strikes.
	if was_attacking and state == "idle" and not dead and cdef.primary.kind == "melee" \
			and Input.is_action_pressed("attack") and attack():
		animate(0.0)


func _tick_guard(delta: float) -> void:
	if cdef.skill.id != "aegis":
		return
	var held := Input.is_action_pressed("hunt_skill")
	var pressed := held and not _guard_held
	_guard_held = held
	if not held:
		_guard_latched = false
	var can := held and not guard_broken and not _guard_latched and mobility_timer <= 0.0 and brace_t <= 0.0 \
		and drink_t <= 0.0 and state != "hurt"
	if can and state == "attack":
		# Aegis overrides a swing so the shield still comes up while J is held.
		state = "idle"
		combo_buffer = false
	if can and not guarding:
		_guard_raise_t = 0.0
		if pressed:
			Ctx.audio.hero(class_id, "aegis", 1, -4.0)
	guarding = can
	if not guarding:
		_guard_rest -= delta
		if _guard_rest <= 0.0 and guard < GUARD_MAX:
			guard = minf(GUARD_MAX, guard + GUARD_RECOVER * delta)
			if guard >= GUARD_MAX and guard_broken:
				guard_broken = false
				world.fx.text_pop(core_position() + Vector2(0, -40), "AEGIS REARMED", Color(0.7, 0.88, 1.0), 0.8)
				Ctx.audio.sfx("block", -6.0, 1.25, 0.0)
		return
	_guard_raise_t += delta
	_guard_rest = GUARD_RECOVER_DELAY
	var room := ceili(guard / GUARD_PER_SHOT)
	var center := core_position() + Vector2(facing * 14.0, 0)
	var gone: Array = world.enemy_bullets.cancel_arc(center, 0.0 if facing > 0 else PI, 46.0, 150.0, false, room)
	if gone.is_empty():
		return
	gain_meter(1.3 * gone.size())
	for p in gone:
		world.fx.spark(p, Color(0.7, 0.85, 1.0), 2)
	Ctx.audio.sfx("deflect", -10.0, randf_range(0.9, 1.1), 0.06, 0.08)
	_spend_guard(GUARD_PER_SHOT * gone.size(), center)


func block_contact(from: Vector2) -> bool:
	if not guarding or (from.x - global_position.x) * facing <= 0.0:
		return false
	var center := core_position() + Vector2(facing * 20.0, 0)
	world.fx.spark(center, Color(0.8, 0.9, 1.0), 6)
	gain_meter(3.0)
	_spend_guard(GUARD_PER_BLOW, center)
	if not guard_broken:
		Ctx.audio.sfx("iron_clash", -5.0, 1.08, 0.05)
	return true


func _spend_guard(cost: float, center: Vector2) -> void:
	guard = maxf(0.0, guard - cost)
	if guard <= 0.0:
		guard_broken = true
		_guard_latched = true
		guarding = false
		world.fx.shockwave(center, 40.0, Color(1.0, 0.4, 0.35))
		world.fx.text_pop(core_position() + Vector2(0, -40), "GUARD BROKEN", Color(1.0, 0.4, 0.35), 1.0)
		Ctx.audio.sfx("iron_clash", -2.0, 0.8, 0.0)


func guard_fraction() -> float:
	return clampf(guard / GUARD_MAX, 0.0, 1.0)


func _shoot() -> void:
	if fire_cd > 0.0:
		return
	var p: Dictionary = cdef.primary
	fire_cd = float(p.rate)
	var origin := core_position() + Vector2(facing * 18.0, -2.0)
	var ang := 0.0 if facing > 0 else PI
	var target = world.nearest_monster(origin, 620.0)
	if target != null:
		var to: Vector2 = target.global_position - origin
		if signf(to.x) == facing or absf(to.x) < 40.0:
			ang += clampf(wrapf(to.angle() - ang, -PI, PI), -1.22, 1.22)
	var dmg := float(p.damage) * weapon_mult
	var color: Color = world.class_color()
	var kind: String = p.shot
	var spread := float(p.get("spread", 0.0))
	world.player_shots.spawn(origin, ang + randf_range(-spread, spread), float(p.speed), dmg, kind, color,
		int(p.get("pierce", 0)), float(p.get("homing", 0.0)), 14.0 if kind == "big" else 7.0, bool(p.get("cancels", false)))
	if Ctx.audio.hero(class_id, "attack", 1, -8.0):
		return
	match class_id:
		"archer":
			Ctx.audio.sfx("bow1", -14.0, 1.02, 0.07)
		"wizard":
			Ctx.audio.sfx("fireball1", -16.0, 1.1, 0.09)
		_:
			Ctx.audio.sfx("shot_ring", -14.0, 1.4)


func _finisher_release() -> float:
	return float(FINISHER_RELEASE[class_id]) / frames["attack3"].size() * ATTACK_DURATION


func _loose_finisher() -> void:
	strike_emitted = true
	if world.mode != "field" and not (world.mode == "camp" and position.x < 1500):
		return
	var dmg := float(cdef.primary.damage[2]) * weapon_mult
	if counter_time > 0.0:
		dmg *= 1.8
		counter_time = 0.0
	var origin := core_position() + Vector2(facing * 22.0, -3.0)
	var ang := 0.0 if facing > 0 else PI
	var target = world.nearest_monster(origin, 620.0)
	if target != null and signf(target.global_position.x - origin.x) == facing:
		ang += clampf(wrapf((target.global_position - origin).angle() - ang, -PI, PI), -0.35, 0.35)
	var s: Dictionary = world.player_shots.spawn(origin, ang, 860.0, dmg, "arrow", world.class_color(), 2, 0.0, 8.0)
	s.knock = 160.0
	world.fx.spark(origin, Color(1.0, 0.95, 0.8), 2)
	if not Ctx.audio.hero(class_id, "attack", 3, -2.0):
		Ctx.audio.hero("archer", "attack", 1, -1.0, 0.9)


func _skill() -> void:
	if skill_cd > 0.0 or drink_t > 0.0 or state == "hurt":
		return
	skill_cd = float(cdef.skill.get("cd", 4.0)) * cd_mult
	_cast_duration = 0.35
	cast_time = _cast_duration
	var core := core_position()
	match cdef.skill.id:
		"javelins":
			for i in 3:
				world.player_shots.spawn(core + Vector2(0, -6 + i * 6), (0.0 if facing > 0 else PI) + (i - 1) * 0.06, 900.0,
					34.0 * weapon_mult, "spear", world.class_color(), 6, 0.0, 10.0, true)
			Ctx.audio.hero(class_id, cdef.skill.id, 1, -2.0)
		"flash_step":
			var start := core
			var travel := Vector2(facing * 210.0, 0)
			var col := move_and_collide(travel, true)
			if col:
				travel = col.get_travel()
			global_position += travel
			step_t = 0.3
			invulnerable = maxf(invulnerable, 0.3)
			var steps := 8
			for k in steps + 1:
				var p := start.lerp(start + travel, float(k) / steps)
				for b in world.enemy_bullets.cancel_circle(p, 34.0):
					world.fx.spark(b, Color(1, 0.4, 0.35), 1)
				world.strike_circle(p, 34.0, 38.0 * weapon_mult, self)
			world.fx.slash_line(start, start + travel, Color(1, 0.35, 0.3))
			Ctx.audio.hero(class_id, cdef.skill.id, 1, -2.0)
		"earthbreaker":
			for b in world.enemy_bullets.cancel_circle(core, 160.0):
				world.fx.spark(b, Color(1, 0.8, 0.5), 1)
			world.strike_circle(global_position, 170.0, 60.0 * weapon_mult, self, "blunt")
			world.fx.shockwave(global_position, 170.0, Color(1, 0.8, 0.5))
			world.shake(10.0)
			if not Ctx.audio.hero(class_id, cdef.skill.id, 1, 0.0):
				Ctx.audio.sfx("maul_impact", -1.0, 0.85)
		"arrow_rain":
			rain_t = 2.0
			rain_x = global_position.x + facing * 200.0
			Ctx.audio.hero(class_id, cdef.skill.id, 1, -2.0)
		"cinder_nova":
			for b in world.enemy_bullets.cancel_circle(core, 120.0):
				world.fx.spark(b, Color(1, 0.6, 0.2), 1)
			for i in 18:
				world.player_shots.spawn(core, TAU * i / 18.0, 420.0, 16.0 * weapon_mult, "fire", Color(1, 0.55, 0.2), 1, 0.0, 8.0, true)
			world.fx.shockwave(core, 120.0, Color(1, 0.55, 0.2))
			Ctx.audio.hero(class_id, cdef.skill.id, 1, -2.0)
		"sanctuary":
			sanctuary = 3.0
			Ctx.audio.hero(class_id, cdef.skill.id, 1, -2.0)


func _tick_sanctuary(delta: float) -> void:
	if sanctuary <= 0.0:
		return
	sanctuary -= delta
	for b in world.enemy_bullets.cancel_circle(core_position(), 92.0, true):
		world.fx.spark(b, Color(1, 0.95, 0.6), 1)
		gain_meter(0.5)


func _tick_rain(delta: float) -> void:
	if rain_t <= 0.0:
		return
	rain_t -= delta
	rain_acc += delta
	var top: float = world.view_rect.position.y - 10.0
	while rain_acc > 0.04:
		rain_acc -= 0.04
		var x := rain_x + randf_range(-170.0, 170.0)
		world.player_shots.spawn(Vector2(x, top), PI * 0.5 + randf_range(-0.08, 0.08), 900.0, 11.0 * weapon_mult, "arrow",
			Color(0.5, 1.0, 0.6), 0, 0.0, 8.0, true)


func _drink() -> void:
	if potions <= 0 or drink_t > 0.0 or hearts >= max_hearts or state == "hurt":
		return
	potions -= 1
	drink_t = 0.9
	guarding = false
	Ctx.audio.sfx("pickup", -6.0, 0.7)


func _art() -> void:
	# Art damage callbacks only resolve in the field; outside it the meter would be spent for nothing.
	if meter < 100.0 or world.mode != "field":
		return
	meter = 0.0
	invulnerable = maxf(invulnerable, art_invuln)
	world.hunters_art(self, 140.0 * art_mult)
	if awakened:
		world.heal(1, "AWAKENED")


func damage_scale() -> float:
	return buff_mult


func _special() -> void:
	if not special_unlocked:
		world.fx.text_pop(core_position() + Vector2(0, -40), "SPECIAL LOCKED", Color(0.7, 0.7, 0.75), 0.8)
		Ctx.audio.sfx("ui_deny", -8.0)
		return
	if special_cd > 0.0 or drink_t > 0.0 or state == "hurt":
		return
	var sp: Dictionary = cdef.special
	special_cd = float(sp.cd) * cd_mult
	_cast_duration = 0.3
	cast_time = _cast_duration
	var core := core_position()
	var fwd := 0.0 if facing > 0 else PI
	world.fx.text_pop(core + Vector2(0, -44), String(sp.name).to_upper(), world.class_color().lerp(Color.WHITE, 0.4), 0.7)
	match sp.id:
		"shield_bash":
			var travel := Vector2(facing * 150.0, 0)
			var col := move_and_collide(travel, true)
			if col:
				travel = col.get_travel()
			global_position += travel
			invulnerable = maxf(invulnerable, 0.25)
			var end := core_position()
			for b in world.enemy_bullets.cancel_arc(end, fwd, 80.0, 160.0):
				world.fx.spark(b, Color(0.7, 0.85, 1.0), 1)
			for m in world.monsters.duplicate():
				if is_instance_valid(m) and m.alive and m.targetable and m.global_position.distance_to(end + Vector2(facing * 30.0, 0)) < 70.0 + m.radius:
					world.deal_damage(m, 45.0 * weapon_mult, core, 420.0, null, false, "blunt")
			world.fx.shockwave(end + Vector2(facing * 30.0, 0), 70.0, Color(0.7, 0.85, 1.0))
			world.shake(8.0)
			Ctx.audio.hero(class_id, sp.id, 1, -2.0)
		"war_cry":
			buff_t = 5.0
			buff_mult = 1.4
			for b in world.enemy_bullets.cancel_circle(core, 90.0):
				world.fx.spark(b, Color(1, 0.8, 0.4), 1)
			for m in world.monsters.duplicate():
				if is_instance_valid(m) and m.alive and not m.is_boss and m.global_position.distance_to(core) < 220.0:
					m.hit(1.0, core, 420.0)
			world.fx.shockwave(core, 220.0, Color(1, 0.8, 0.4))
			world.shake(8.0)
			Ctx.audio.hero(class_id, sp.id, 1, -2.0)
		"whirlwind":
			whirl_t = 1.0
			whirl_acc = 0.12
		"bloodlust":
			bloodlust_t = 6.0
			buff_mult = 1.5
			world.fx.burst(core, Color(1, 0.2, 0.2), 40.0)
			Ctx.audio.hero(class_id, sp.id, 1, -2.0)
		"piercing_shot":
			var s: Dictionary = world.player_shots.spawn(core + Vector2(facing * 18.0, -2.0), fwd, 1400.0, 90.0 * weapon_mult, "spear", Color(0.6, 1.0, 0.6), 99, 0.0, 12.0, true)
			s.life = 1.2
			Ctx.audio.hero(class_id, sp.id, 1, -2.0)
		"blink":
			world.strike_circle(core, 70.0, 30.0 * weapon_mult, self, "magic")
			world.fx.burst(core, Color(1, 0.55, 0.2), 30.0)
			var dir := Input.get_axis("move_left", "move_right")
			var hop := Vector2((dir if dir != 0.0 else facing) * 160.0, 0)
			var col2 := move_and_collide(hop, true)
			if col2:
				hop = col2.get_travel()
			global_position += hop
			invulnerable = maxf(invulnerable, 0.35)
			step_t = 0.2
			Ctx.audio.hero(class_id, sp.id, 1, -2.0)
		"smite":
			var foe = world.nearest_monster(core, 600.0)
			var at: Vector2 = foe.global_position if foe != null else core + Vector2(facing * 160.0, 0)
			world.strike_circle(at, 60.0, 70.0 * weapon_mult, self, "magic")
			world.fx.slash_line(at + Vector2(0, -300), at, Color(1, 0.95, 0.6))
			world.fx.shockwave(at, 60.0, Color(1, 0.95, 0.6))
			for c in world.party:
				if is_instance_valid(c) and not c.downed:
					c.hp = minf(c.max_hp, c.hp + 2.0)
			Ctx.audio.hero(class_id, sp.id, 1, -2.0)


func on_graze(pos: Vector2) -> void:
	gain_meter(1.6)
	if world.relic("moon_fang"):
		graze_count += 1
		if graze_count >= 5:
			graze_count = 0
			bloodrush += 1
			world.check_bloodrush()
	if mobility_timer > 0.0 and not rushing and perfect_cd <= 0.0:
		perfect_cd = 1.2
		counter_time = 1.5
		gain_meter(12.0)
		world.perfect_dodge(pos)


func _stride_material(key: String, index: int, stride: int) -> ShaderMaterial:
	var pose := "attack" if key == "cast" else key
	var foot_end := 55
	if index in COVERED_FEET.get(class_id, {}).get(pose, []):
		foot_end = 0
	elif class_id == "archer" or (class_id == "soldier" and pose == "attack3"):
		foot_end = 52 # Preserve the bowstring or shield.
	_run_attack.set_shader_parameter("foot_end", foot_end)
	_run_attack.set_shader_parameter("stride", stride)
	_run_attack.set_shader_parameter("bob", STRIDE_BOB[stride])
	return _run_attack


func animate(delta: float) -> void:
	# A combo returns to idle for one tick between swings, even at full speed.
	var running := is_on_floor() and absf(velocity.x) > 10.0 and state in ["idle", "run", "attack"]
	_stride_time = _stride_time + delta if running else 0.0
	var stride := int(_stride_time / 0.09) % STRIDE_BOB.size()
	var key := "run" if running and state == "idle" else state
	if state == "attack" and combo_stage > 1:
		key = "attack%d" % combo_stage
	if guarding or brace_t > 0.0:
		key = "block"
	elif drink_t > 0.0:
		key = "heal" if frames.has("heal") else "idle"
	elif (cast_time > 0.0 or fire_cd > 0.0) and state in ["idle", "run", "jump", "fall"]:
		key = "cast"
	var sequence: Array = frames.get(key, frames["idle"])
	var n := sequence.size()
	var index := 0
	if key == "block":
		var hold := BLOCK_HOLD_FRAME
		if guarding:
			hold = mini(BLOCK_HOLD_FRAME, BLOCK_RAISE_FROM + int(_guard_raise_t / BLOCK_RAISE_STEP))
		index = mini(n - 1, hold)
	elif key.begins_with("attack"):
		index = mini(n - 1, int(attack_time / ATTACK_DURATION * n))
	elif key == "cast" and cast_time > 0.0:
		index = mini(n - 1, int((1.0 - cast_time / _cast_duration) * n))
	elif key == "cast":
		# Shots launch immediately. Recover first, then draw again for the next shot.
		var release: int = RELEASE_FRAME[class_id]
		index = release + int((1.0 - fire_cd / float(cdef.primary.rate)) * n)
		if index >= n and not Input.is_action_pressed("attack"):
			key = state
			sequence = frames[key]
			index = stride if running else 0
		else:
			index %= n
	elif key == "run" and running:
		index = stride
	elif state == "death":
		index = mini(n - 1, int(state_time / 0.12))
	elif state == "hurt":
		index = mini(n - 1, int(state_time / 0.07))
	elif state == "roll":
		index = int(state_time / 0.04) % n
	else:
		index = int(state_time / 0.09) % n
	sprite.texture = sequence[index]
	sprite.material = _stride_material(key, index, stride) if running and (key == "cast" or key.begins_with("attack")) else null
	sprite.flip_h = facing < 0.0
	var fw := float(sprite.texture.get_width())
	var fh := float(sprite.texture.get_height())
	var size := float(SPRITE_SCALE)
	if world != null and world.mode == "camp" and world.refuge != null and world.refuge.room != "":
		size *= 1.5
	sprite.scale = Vector2.ONE * size
	var ox := (fw * 0.5 - float(body.cx)) * size
	sprite.position = Vector2(-ox if sprite.flip_h else ox, (fh * 0.5 - float(SOLE_ROW.get(class_id, body.foot))) * size)
	sprite.modulate = Color.WHITE
	if invulnerable > 0.0 and not dead:
		var glow := 0.18 + 0.12 * sin(Time.get_ticks_msec() / 90.0)
		sprite.modulate = Color(1.0 + glow, 1.0 + glow, 1.0 + glow * 1.6, 0.88)
	if materialize > 0.0:
		var k := 1.0 - materialize / 0.6
		sprite.modulate = Color(1.0 + 2.0 * (1.0 - k), 1.0 + 1.6 * (1.0 - k), 1.0 + 1.0 * (1.0 - k), k)
	if state == "roll":
		sprite.modulate = Color(0.8, 0.9, 1.2, 0.7)


func _draw_overlay() -> void:
	if dead:
		return
	var c := core_offset
	if sanctuary > 0.0:
		var a := clampf(sanctuary, 0.0, 1.0)
		overlay.draw_circle(c, 92.0, Color(1, 0.95, 0.6, 0.08 * a))
		overlay.draw_arc(c, 92.0, 0, TAU, 48, Color(1, 0.95, 0.6, 0.6 * a), 2.0)
	if guarding:
		var base := 0.0 if facing > 0 else PI
		var face := Color(1.0, 0.4, 0.35).lerp(Color(0.6, 0.85, 1.0), guard_fraction())
		overlay.draw_arc(c + Vector2(facing * 14.0, 0), 40.0, base - 1.3, base + 1.3, 20, Color(face, 0.85), 3.0)
	if threat > 0.03:
		overlay.draw_arc(c, hit_radius + 3.0, 0, TAU, 20, Color(0, 0, 0, 0.7 * threat), 2.0)
		overlay.draw_arc(c, hit_radius + 3.0, 0, TAU, 20, Color(1, 0.35, 0.3, 0.8 * threat), 1.0)
		overlay.draw_circle(c, hit_radius - 1.0, Color(1, 0.95, 0.9, 0.9 * threat))
