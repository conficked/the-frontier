extends Node2D

const Ctx = preload("res://campaign/onslaught/ctx.gd")
const Db = preload("res://campaign/onslaught/db.gd")
const Assets = preload("res://campaign/onslaught/assets.gd")
const Audio = preload("res://campaign/onslaught/audio.gd")
const Save = preload("res://campaign/onslaught/save.gd")
const Monster = preload("res://campaign/onslaught/monster.gd")
const Companion = preload("res://campaign/onslaught/companion.gd")
const Gate = preload("res://campaign/onslaught/gate.gd")
const Cinematic = preload("res://campaign/onslaught/cinematic.gd")
const QuestMarks = preload("res://campaign/onslaught/quest_marks.gd")
const Ambient = preload("res://campaign/onslaught/ambient.gd")
const Boss = preload("res://campaign/onslaught/boss.gd")
const BulletField = preload("res://campaign/onslaught/bullet_field.gd")
const PlayerShots = preload("res://campaign/onslaught/player_shots.gd")
const ArtFx = preload("res://campaign/onslaught/art_fx.gd")
const Patterns = preload("res://campaign/onslaught/patterns.gd")
const Fx = preload("res://campaign/onslaught/fx.gd")
const Hud = preload("res://campaign/onslaught/hud.gd")
const Hunter = preload("res://campaign/onslaught/hunter.gd")
const Menus = preload("res://campaign/onslaught/menus.gd")
const Module = preload("res://campaign/runtime/authored_set1_module.gd")
const Dusk = preload("res://campaign/runtime/authored_set2_module.gd")
const Connection = preload("res://campaign/runtime/set1_set2_transition_module.gd")
const Extension = preload("res://campaign/runtime/frontier_extension.gd")
const SignalLamp = preload("res://campaign/runtime/road_signal.gd")
const Refuge = preload("res://campaign/onslaught/refuge.gd")
const Camp = preload("res://scenes/campaign/areas/outskirts_camp.tscn")
const PitCues = preload("res://campaign/onslaught/pit_cues.gd")
const TouchControls = preload("res://campaign/onslaught/touch_controls.gd")

const WORLD_WIDTH := 3584.0
const DUSK_ORIGIN := Vector2(2304, 0)
const CAMP_GATE := Vector2(1040, 480)
const CAMP_ARRIVAL := Vector2(2220, 480)
const STEP_HEIGHT := 20.0
const CLASS_COLORS := {"knight": Color(0.55, 0.75, 1.0), "soldier": Color(1.0, 0.8, 0.45), "swordsman": Color(1.0, 0.4, 0.35),
	"armored_axeman": Color(1.0, 0.65, 0.3), "archer": Color(0.5, 1.0, 0.6), "wizard": Color(1.0, 0.55, 0.2), "priest": Color(1.0, 0.95, 0.6)}
# Bastion Reckoning (knight art): brace, then a radial shatter whose swords scale with the shots held.
const BASTION_BRACE := 0.85
const BASTION_RADIUS := 130.0
const BASTION_SHOCK := 300.0
const BASTION_BASE := 1.6
const BASTION_PER_SHOT := 0.04
const BASTION_SCALE_CAP := 1.6
const BASTION_BOSS := 0.9
const BASTION_SWORD_FALL := 0.16
# Real seconds. The art's slowmo (0.5x for 0.35s) makes this 0.375 game seconds; the cast hitstop is a no-op under slowmo.
const OAK_ERUPT := 0.55
const OAK_ERUPT_GAME := 0.375
const OAK_BITE := 90.0
const OAK_BITE_BONUS := 0.3
const OAK_CLEAVE_BOSS := 0.8
const OAK_ERUPT_BOSS := 0.8


class Core extends Node2D:
	var h
	var hit_radius := 4.5
	var graze_radius := 26.0
	var alive: bool:
		get:
			return h != null and not h.dead
	func is_vulnerable() -> bool:
		return h.is_vulnerable()
	func gain_meter(v: float) -> void:
		h.gain_meter(v)


var arena = self
var module: Node2D
var connection: Node2D
var dusk: Node2D
var extension: Node2D
var field_extension: Node2D
var oath_guard: Node2D
var camp: Node2D
var refuge: Node2D
var camera: Camera2D
var hunter
var player: Core
var actors: Node2D
var enemy_bullets
var player_shots
var art_fx
var fx
var hud
var menus
var touch
var fires: Array = []
var monsters: Array = []
var emitters: Array = []
var pickups: Array = []
var marks: Array = []
var _deferred: Array = []
var _deferred_t := 0.0
var loot := {}
var boss = null
# Developer report hook: HP actually removed from a warden (no overkill, nothing on immune hits).
# src is the companion that dealt it (null for the hunter); primary marks a hunter primary melee strike.
signal warden_damaged(m: Node2D, removed: float, src: Node2D, primary: bool)
var mode := "title"
var region_i := 0
var region: Dictionary = Db.REGIONS[0]
var region_color := Color.WHITE
var bullet_colors: Array = [Color.WHITE, Color.WHITE]
var frostbound := false
var tier := 0
var density := 1.0
var cooldown_mult := 1.0
var view_rect := Rect2(0, 0, 960, 540)
var lock_rect := Rect2()
var lock_state := ""
var wave := 0
var wave_spawned := 0
var wave_budget := 0
var wave_gap := 0.0
var spawn_t := 0.0
var _form_group := 0
var _form_cycle := 0
var _form_side := 1.0
var _form_elite := false
var _form_owed: Array = []
var wardens_left: Array = []
var warden_checkpoint := {}
var roam_t := 3.0
var checkpoint_region := 0
var safe_pos := Vector2.ZERO
var announced := {}
# Region intro lore is narrated once per session; the title alone returns on later expeditions.
var narrated := {}
var walls: StaticBody2D
var camera_warp := true
var carted_t := 0.0
var kills := 0
var party: Array = []
# Companions sent to the reserve this expedition keep their wounds and cooldowns here until rest or a new march.
var band_state := {}
var inner_gate: Node2D
var outer_gate: Node2D
var gate_busy := false
var walkout_t := 0.0
var moment_t := -1.0
var intro_t := 0.0
const BLOODRUSH := 15
const TANK_THREAT := 2.5
const TAUNT_CAP := 4
const FIELD_LEFT := -300.0
const FIELD_ZOOM := 1.35
const CAMP_ZOOM := 1.2
const HEART_EMBER := "res://assets/onslaught/gate/heart_ember.png"
var _shake := 0.0
const LOCK_EASE := 0.7
var _lock_blend := 0.0
var _lock_settle := -1.0
var _lock_overflow := 0.0
var _cam_lead := 0.0
var _time_gen := 0
var _mark_layer: Node2D
var _pickup_layer: Node2D
var pit_cues: Node2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Ctx.game = self
	if Ctx.assets == null:
		Ctx.assets = Assets.new()
	Ctx.save = Save.new()
	Ctx.audio = Audio.new()
	add_child(Ctx.audio)
	Ctx.audio.music_volume = float(Ctx.save.data.settings.music)
	Ctx.audio.sfx_volume = float(Ctx.save.data.settings.sfx)
	_bind_inputs()
	module = Module.new()
	module.solid_collisions = true
	connection = Connection.new()
	connection.position = Vector2(1280, 0)
	dusk = Dusk.new()
	dusk.solid_collisions = true
	dusk.position = DUSK_ORIGIN
	dusk.z_index = -37
	extension = Extension.new()
	extension.east_road = true
	extension.position = Vector2(WORLD_WIDTH, 0)
	for n in [module, connection, dusk, extension]:
		n.process_mode = Node.PROCESS_MODE_PAUSABLE
	_add_world()
	module.get_node("EdgeContainment").get_child(1).disabled = true
	module.get_node("EdgeContainment").get_child(0).disabled = true
	module.get_node("Continuation").visible = false
	_build_west_reach()
	var headroom := Polygon2D.new()
	headroom.polygon = PackedVector2Array([Vector2(0, -60), Vector2(1280, -60), Vector2(1280, 0), Vector2(0, 0)])
	var sky := Image.new()
	sky.load_png_from_buffer(FileAccess.get_file_as_bytes(Dusk.ASSETS + "00-bakcground1.png"))
	headroom.color = sky.get_pixel(0, 0)
	headroom.z_index = -100
	dusk.add_child(headroom)
	for i in Db.REGIONS.size():
		var lamp := SignalLamp.new()
		lamp.position = Db.REGIONS[i].fire
		lamp.process_mode = Node.PROCESS_MODE_PAUSABLE
		fires.append(lamp)
		add_child(lamp)
	actors = Node2D.new()
	actors.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(actors)
	pit_cues = PitCues.new()
	pit_cues.z_index = 4
	pit_cues.process_mode = Node.PROCESS_MODE_PAUSABLE
	pit_cues.visible = false
	add_child(pit_cues)
	_mark_layer = Node2D.new()
	_mark_layer.z_index = 5
	_mark_layer.draw.connect(_draw_marks)
	add_child(_mark_layer)
	_pickup_layer = Node2D.new()
	_pickup_layer.z_index = 6
	_pickup_layer.draw.connect(_draw_pickups)
	add_child(_pickup_layer)
	player_shots = PlayerShots.new()
	player_shots.arena = self
	player_shots.z_index = 8
	add_child(player_shots)
	art_fx = ArtFx.new()
	art_fx.world = self
	art_fx.z_index = 12
	add_child(art_fx)
	enemy_bullets = BulletField.new()
	enemy_bullets.z_index = 20
	add_child(enemy_bullets)
	enemy_bullets.player_hit.connect(damage_player.bind(true))
	enemy_bullets.grazed.connect(_on_graze)
	fx = Fx.new()
	fx.z_index = 22
	add_child(fx)
	camera = Camera2D.new()
	camera.position = Vector2(480, 270)
	camera.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(camera)
	player = Core.new()
	add_child(player)
	enemy_bullets.player = player
	hud = Hud.new()
	hud.setup(self)
	add_child(hud)
	walls = StaticBody2D.new()
	walls.collision_layer = 1
	walls.collision_mask = 0
	add_child(walls)
	menus = Menus.new()
	menus.world = self
	add_child(menus)
	touch = TouchControls.new()
	touch.setup(self)
	add_child(touch)
	_remove_world()
	camp = Camp.instantiate()
	camp.street_width = Refuge.WIDTH
	camp.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(camp)
	for n in camp.get_children():
		if n is Node2D and (n.name == "FrontierDeparture" or n.position == Vector2(1900, 480)):
			n.visible = false
	var ambient := Ambient.new()
	ambient.setup(self)
	add_child(ambient)
	var marks_node := QuestMarks.new()
	marks_node.setup(self)
	camp.add_child(marks_node)
	refuge = Refuge.new()
	camp.add_child(refuge)
	refuge.setup(self)
	inner_gate = Gate.new()
	camp.add_child(inner_gate)
	inner_gate.setup("inner", Vector2(-30, 480), -11, 4)
	_spawn_hunter(String(Ctx.save.data["class"]), CAMP_ARRIVAL)
	hunter.suspended = true
	mode = "title"
	Ctx.audio.play_music("title", 0.5)
	menus.show_title()
	if OS.has_feature("editor") and get_tree().current_scene == self:
		var launcher = load("res://tests/onslaught/playtest_launcher.gd")
		add_child(launcher.new())


func _bind_inputs() -> void:
	_add_action("hunt_skill", [KEY_K], MOUSE_BUTTON_RIGHT, JOY_BUTTON_LEFT_SHOULDER)
	_add_action("hunt_special", [KEY_I, KEY_U], MOUSE_BUTTON_XBUTTON1, JOY_BUTTON_RIGHT_SHOULDER)
	_add_action("hunt_art", [KEY_L], MOUSE_BUTTON_MIDDLE, JOY_BUTTON_Y)
	_add_action("hunt_potion", [KEY_H], 0, JOY_BUTTON_DPAD_DOWN)
	_extend("attack", [KEY_J], MOUSE_BUTTON_LEFT, JOY_BUTTON_X)
	_extend("jump", [], 0, JOY_BUTTON_A)
	_extend("roll", [], 0, JOY_BUTTON_B)
	_extend("interact", [], 0, JOY_BUTTON_DPAD_UP)
	_extend("pause", [], 0, JOY_BUTTON_START)
	_extend("move_left", [], 0, JOY_BUTTON_DPAD_LEFT)
	_extend("move_right", [], 0, JOY_BUTTON_DPAD_RIGHT)
	for pair in [["move_left", -1.0], ["move_right", 1.0]]:
		var ax := InputEventJoypadMotion.new()
		ax.axis = JOY_AXIS_LEFT_X
		ax.axis_value = pair[1]
		if not InputMap.action_has_event(pair[0], ax):
			InputMap.action_add_event(pair[0], ax)
	for pair in [["climb_up", -1.0, KEY_UP], ["climb_down", 1.0, KEY_DOWN]]:
		if InputMap.has_action(pair[0]):
			continue
		InputMap.add_action(pair[0])
		var key := InputEventKey.new()
		key.physical_keycode = pair[2]
		InputMap.action_add_event(pair[0], key)
		var axis := InputEventJoypadMotion.new()
		axis.axis = JOY_AXIS_LEFT_Y
		axis.axis_value = pair[1]
		InputMap.action_add_event(pair[0], axis)
	var down := InputEventJoypadMotion.new()
	down.axis = JOY_AXIS_LEFT_Y
	down.axis_value = 1.0
	if InputMap.has_action("drop_through") and not InputMap.action_has_event("drop_through", down):
		InputMap.action_add_event("drop_through", down)


func _extend(action: String, keys: Array, mouse: int, joy: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		if not InputMap.action_has_event(action, ev):
			InputMap.action_add_event(action, ev)
	if mouse != 0:
		var m := InputEventMouseButton.new()
		m.button_index = mouse
		if not InputMap.action_has_event(action, m):
			InputMap.action_add_event(action, m)
	var j := InputEventJoypadButton.new()
	j.button_index = joy
	if not InputMap.action_has_event(action, j):
		InputMap.action_add_event(action, j)


func _add_action(action: String, keys: Array, mouse: int, joy: int) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action, ev)
	if mouse != 0:
		var m := InputEventMouseButton.new()
		m.button_index = mouse
		InputMap.action_add_event(action, m)
	var j := InputEventJoypadButton.new()
	j.button_index = joy
	InputMap.action_add_event(action, j)


func _build_west_reach() -> void:
	var reach := Node2D.new()
	reach.name = "WestReach"
	module.add_child(reach)
	var sky := module.get_node_or_null("SkyHeadroom")
	if sky != null:
		var sky2: Node2D = sky.duplicate()
		sky2.position.x = FIELD_LEFT
		reach.add_child(sky2)
	var bg: Node = module.get_node("Background")
	for layer in bg.get_children():
		if layer is Sprite2D and layer.texture != null:
			var strip := AtlasTexture.new()
			strip.atlas = layer.texture
			strip.region = Rect2(0, 0, -FIELD_LEFT, layer.texture.get_height())
			var m := Sprite2D.new()
			m.texture = strip
			m.centered = false
			m.flip_h = true
			m.position = Vector2(FIELD_LEFT, 0)
			m.z_index = layer.z_index
			reach.add_child(m)
	var ground_layer: Sprite2D = module.get_node("Route/main_platform")
	var tile := AtlasTexture.new()
	tile.atlas = ground_layer.texture
	tile.region = Rect2(0, 300, 80, 180)
	var x := 0.0
	var k := 0
	while x > FIELD_LEFT - 80.0:
		x -= 80.0
		var g := Sprite2D.new()
		g.texture = tile
		g.centered = false
		g.flip_h = k % 2 == 0
		g.position = Vector2(x, 300)
		g.z_index = ground_layer.z_index
		reach.add_child(g)
		k += 1
	var floor_body := StaticBody2D.new()
	floor_body.collision_layer = 1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(-FIELD_LEFT + 40.0, 40)
	shape.shape = rect
	shape.position = Vector2(FIELD_LEFT * 0.5 + 10.0, 316 + 20)
	floor_body.add_child(shape)
	var wall := CollisionShape2D.new()
	var wrect := RectangleShape2D.new()
	wrect.size = Vector2(20, 900)
	wall.shape = wrect
	wall.position = Vector2(FIELD_LEFT - 10.0, 0)
	floor_body.add_child(wall)
	reach.add_child(floor_body)
	outer_gate = Gate.new()
	reach.add_child(outer_gate)
	outer_gate.setup("outer", Vector2(FIELD_LEFT, 316), -6, 3)


func _tick_gates(delta: float) -> void:
	if gate_busy or hunter == null or hunter.dead:
		return
	if walkout_t > 0.0:
		walkout_t -= delta
		if walkout_t <= 0.0:
			Input.action_release("move_right")
			inner_gate.close()
			outer_gate.close()
		return
	if mode == "camp":
		var arch: Vector2 = inner_gate.arch_center()
		if hunter.position.x < arch.x + 230.0:
			inner_gate.open()
		else:
			inner_gate.close()
		_bar_gate(inner_gate, arch)
		if hunter.position.x < arch.x + 4.0 and inner_gate.is_open():
			gate_busy = true
			Ctx.audio.sfx("gate_horn" if Ctx.assets.has_sfx("gate_horn") else "boss_warn", -4.0, 1.0, 0.0)
			transition(_through_gate.bind(true))
	elif mode == "field" and lock_state == "" and hunter.position.x < 400.0:
		var arch2: Vector2 = outer_gate.arch_center()
		if hunter.position.x < arch2.x + 230.0:
			outer_gate.open()
		else:
			outer_gate.close()
		_bar_gate(outer_gate, arch2)
		if hunter.position.x < arch2.x + 4.0 and outer_gate.is_open():
			gate_busy = true
			transition(_through_gate.bind(false))


func speak_lines(lines: Array) -> void:
	for l in lines:
		var c: Dictionary = Db.COMPANIONS.get(String(l[0]), {})
		if c.is_empty():
			hud.say(String(l[0]), String(l[1]), Color(1.0, 0.85, 0.6))
		else:
			hud.say(String(c.short), String(l[1]), c.color, String(c.actor))


func _first_march() -> void:
	var marched: Array = Ctx.save.data.marched
	for id in band():
		if not marched.has(id) and Db.FIRST_MARCH.has(id):
			speak_lines(Db.FIRST_MARCH[id])
			marched.append(id)
			for c in party:
				c.bark_t = 0.0
				c.bark_cd = 30.0
	Ctx.save.write()


func _check_moments() -> void:
	if mode != "field" or lock_state != "" or hunter == null or hunter.dead:
		return
	var seen: Array = Ctx.save.data.moments
	for c in party:
		if not is_instance_valid(c):
			continue
		var m: Dictionary = Db.MOMENTS.get(String(c.id), {})
		if not m.is_empty() and int(m.region) == region_i and not seen.has(c.id):
			speak_lines(m.lines)
			seen.append(c.id)
			Ctx.save.write()


func _bar_gate(gate: Node2D, arch: Vector2) -> void:
	if not gate.is_open() and hunter.position.x < arch.x + 30.0:
		hunter.position.x = arch.x + 30.0
		hunter.velocity.x = maxf(hunter.velocity.x, 0.0)


func _through_gate(outbound: bool) -> void:
	gate_busy = false
	if outbound:
		depart(0)
		outer_gate.raise = 1.0
		outer_gate.target = 1.0
		outer_gate._layout_portcullis()
		hunter.position = Vector2(outer_gate.arch_center().x, 314)
	else:
		enter_camp()
		inner_gate.raise = 1.0
		inner_gate.target = 1.0
		inner_gate._layout_portcullis()
		hunter.position = Vector2(inner_gate.arch_center().x, 478)
	hunter.facing = 1.0
	camera_warp = true
	_follow_camera(0.0)
	camera.reset_smoothing()
	for c in party:
		c.global_position = hunter.position + Vector2(-20.0, -4.0)
	Input.action_press("move_right")
	walkout_t = 0.75
	if outbound:
		_first_march()


func _add_world() -> void:
	for n in [module, connection, dusk, extension]:
		if n.get_parent() == null:
			add_child(n)
			move_child(n, 1)


func _remove_world() -> void:
	if is_instance_valid(oath_guard):
		oath_guard.queue_free()
		oath_guard = null
	for n in [module, connection, dusk, extension]:
		if n.get_parent() == self:
			remove_child(n)
	for f in fires:
		f.visible = false


func _spawn_hunter(cid: String, at: Vector2) -> void:
	if hunter != null:
		hunter.hide()
		hunter.queue_free()
	hunter = Hunter.new()
	hunter.setup(self, cid)
	hunter.step_height = STEP_HEIGHT
	hunter.process_mode = Node.PROCESS_MODE_PAUSABLE
	hunter.position = at
	hunter.z_index = 2
	add_child(hunter)
	hunter.collision_layer = 4
	hunter.strike_opened.connect(_on_strike)
	hunter.died.connect(_on_hunter_died)
	hunter.jumped.connect(func(): Ctx.audio.sfx("step1", -18.0, 1.3))
	hunter.rolled.connect(func(): Ctx.audio.sfx("dodge", -8.0))
	hunter.landed.connect(func(): Ctx.audio.sfx("step2", -14.0, 0.8))
	player.h = hunter
	if mode == "camp" and refuge.visible:
		refuge.sync_heroes()
	safe_pos = at
	camera_warp = true
	_follow_camera(0.0)
	camera.reset_smoothing()


func class_color(_cid := "") -> Color:
	return CLASS_COLORS.get(hunter.class_id if hunter else "knight", Color.WHITE)


func color_of(cid: String) -> Color:
	return CLASS_COLORS.get(cid, Color.WHITE)


func start_new(cid: String) -> void:
	Ctx.save.reset()
	Ctx.save.data["class"] = cid
	Ctx.save.data.started = true
	Ctx.save.data.band = []
	fit_band()
	Ctx.save.write()
	_spawn_hunter(cid, CAMP_ARRIVAL)
	enter_camp(true)
	menus.show_story("THE LAST WATCH", Db.prologue_short(cid))


# The prologue takes place on the original road.
func _film_stage(enabled: bool) -> void:
	var attached := extension.get_parent() == self
	if attached:
		remove_child(extension)
	if enabled:
		field_extension = extension
		extension = Extension.new()
		extension.position = Vector2(WORLD_WIDTH, 0)
		extension.process_mode = Node.PROCESS_MODE_PAUSABLE
	else:
		extension.queue_free()
		extension = field_extension
		field_extension = null
	if attached:
		add_child(extension)
		move_child(extension, 1)


func play_prologue(then: Callable) -> void:
	var back: String = mode
	refuge.leave()
	mode = "cinematic"
	_film_stage(true)
	var c := Cinematic.new()
	c.play(self, func():
		_film_stage(false)
		_remove_world()
		if camp.get_parent() == null:
			add_child(camp)
		refuge.leave()
		for v in camp.villagers:
			v.visible = true
		inner_gate.raise = 0.0
		inner_gate.target = 0.0
		inner_gate._layout_portcullis()
		mode = back
		camera_warp = true
		_follow_camera(0.0)
		camera.reset_smoothing()
		Ctx.audio.play_music("title", 0.8)
		then.call())


func play_epilogue() -> void:
	const PATH := "res://campaign/onslaught/epilogue.gd"
	if not ResourceLoader.exists(PATH) or mode != "field":
		menus.show_finale()
		return
	_clear_field()
	_despawn_party()
	hud.clear_talk()
	mode = "cinematic"
	var c = load(PATH).new()
	c.play(self, func():
		mode = "field"
		hunter.dead = false
		enter_camp()
		inner_gate.raise = 0.0
		inner_gate.target = 0.0
		inner_gate._layout_portcullis()
		hunter.position = CAMP_ARRIVAL
		camera_warp = true
		_follow_camera(0.0)
		camera.reset_smoothing()
		menus.show_finale())


func continue_game() -> void:
	fit_band()
	_spawn_hunter(String(Ctx.save.data["class"]), CAMP_ARRIVAL)
	enter_camp(true)


func change_class(cid: String) -> void:
	Ctx.save.data["class"] = cid
	fit_band()
	Ctx.save.write()
	sync_party()
	var at: Vector2 = hunter.position
	_spawn_hunter(cid, at)
	hunter.suspended = false
	fx.burst(hunter.core_position(), class_color(), 40.0)
	Ctx.audio.sfx("power_up", -6.0)


func enter_camp(_first := false) -> void:
	_despawn_party()
	band_state.clear()
	hud.clear_talk()
	hud.banner_t = hud.banner_life
	hud.clear_area_title()
	_clear_field()
	_unlock()
	_bank()
	_remove_world()
	if camp.get_parent() == null:
		add_child(camp)
	camp.reset_visit()
	mode = "camp"
	refuge.arrive()
	hunter.retry()
	hunter.potions = hunter.max_potions
	hunter.position = CAMP_ARRIVAL
	hunter.velocity = Vector2.ZERO
	hunter.suspended = false
	camera_warp = true
	_follow_camera(0.0)
	camera.reset_smoothing()
	hud.hide_boss()
	Ctx.audio.play_music("refuge", 1.0)
	Ctx.save.write()


func transition(then: Callable) -> void:
	hunter.suspended = true
	var tw := create_tween()
	tw.tween_property(hud, "fade", 1.0, 0.35)
	tw.tween_callback(then)
	tw.tween_property(hud, "fade", 0.0, 0.6)


var _warmed := {}
var _prefetch: Array = []
var _prefetch_t := 0.0
const PREFETCH_DELAY := 1.0
const PREFETCH_GAP := 0.05


func _sheets(i: int) -> Array:
	var r: Dictionary = Db.REGIONS[i]
	var ids: Array = r.commons + r.elites
	for w in r.wardens:
		ids.append(w)
	var out: Array = []
	for id in ids:
		var def: Dictionary = Db.APEX[id] if Db.APEX.has(id) else Db.MONSTERS[id]
		for anim in Ctx.assets.actor(def.actor).anims.values():
			if not out.has(anim.path):
				out.append(anim.path)
	return out


func _warm(i: int) -> void:
	if _warmed.has(i):
		return
	_warmed[i] = true
	for path in _sheets(i):
		Ctx.assets.tex(path)


# Loading a region's sheets and score in the frame its boundary is crossed stalled the web build at every
# watch-fire. The next region is fetched one resource at a time while the player is still on this one.
func _queue_prefetch(i: int) -> void:
	_prefetch.clear()
	_prefetch_t = PREFETCH_DELAY
	if not Ctx.audio.has_music_cached(Db.REGIONS[i].music):
		_prefetch.append(["music", Db.REGIONS[i].music])
	if _warmed.has(i):
		return
	for path in _sheets(i):
		if not Ctx.assets.has_tex(path):
			_prefetch.append(["tex", path])


func _step_prefetch(delta: float) -> void:
	if _prefetch.is_empty():
		return
	_prefetch_t -= delta
	if _prefetch_t > 0.0:
		return
	_prefetch_t = PREFETCH_GAP
	var item: Array = _prefetch.pop_front()
	if item[0] == "music":
		Ctx.audio.music_stream(item[1])
	else:
		Ctx.assets.tex(item[1])


func band() -> Array:
	var out: Array = []
	var slots: int = band_capacity()
	for id in Ctx.save.data.get("band", []):
		if Db.COMPANIONS.has(id) and companion_unlocked(id) and out.size() < slots and not out.has(id):
			out.append(id)
	return out


func companion_unlocked(id: String) -> bool:
	var beat: int = Db.join_beat(String(Ctx.save.data["class"]), id)
	return beat >= 0 and Ctx.save.story_count() >= beat


func band_capacity() -> int:
	return Db.band_capacity(Ctx.save.data.cleared)


# Drops anyone who can't walk with this hunter (their own class) and fills open slots with whoever joined newest.
# A hunter who sent everyone away walks alone until they recruit someone again.
func fit_band() -> void:
	var list: Array = band()
	var slots: int = band_capacity()
	var order: Array = Db.band_order(String(Ctx.save.data["class"]))
	order.reverse()
	for id in order:
		if list.size() >= slots or bool(Ctx.save.data.get("solo", false)):
			break
		if companion_unlocked(id) and not list.has(id) and not Ctx.save.data.get("dismissed", []).has(id):
			list.append(id)
	Ctx.save.data.band = list


func _spawn_party() -> void:
	_despawn_party()
	band_state.clear()
	for id in band():
		var c := Companion.new()
		actors.add_child(c)
		c.setup(self, id)
		c.global_position = hunter.position + Vector2(-30.0 - 18.0 * party.size(), -4.0)
		party.append(c)
	if not party.is_empty():
		party.pick_random().bark("join", true)


func _despawn_party() -> void:
	for c in party:
		if is_instance_valid(c):
			c.queue_free()
	party.clear()


# Brings the field party in line with the saved band. Anyone who stays is untouched; anyone who leaves is parked with
# their health, downed state and cooldowns, and comes back with them. Returns the companions who just took the field.
func sync_party(arrival := false) -> Array:
	var added: Array = []
	if mode != "field" or hunter == null:
		return added
	var want: Array = band()
	for c in party.duplicate():
		if not is_instance_valid(c):
			party.erase(c)
		elif not want.has(c.id):
			band_state[c.id] = c.snapshot()
			party.erase(c)
			c.queue_free()
	for id in want:
		if party.any(func(p): return p.id == id):
			continue
		var c := Companion.new()
		actors.add_child(c)
		c.setup(self, id)
		c.travel_dir = 1.0 if hunter.facing >= 0.0 else -1.0
		c.travel_from = hunter.position.x
		c.global_position = c.arrival_point(hunter) if arrival else c._ground_near(hunter)
		c.resume(band_state.get(id, {}))
		band_state.erase(id)
		party.append(c)
		added.append(c)
	party.sort_custom(func(a, b): return want.find(a.id) < want.find(b.id))
	return added


# Roster changes from Harl or a watch-fire. None of them ever replaces an ally on its own.
func recruit(id: String) -> bool:
	var list: Array = band()
	if list.has(id) or not companion_unlocked(id) or list.size() >= band_capacity():
		return false
	list.append(id)
	Ctx.save.data.get("dismissed", []).erase(id)
	Ctx.save.data.solo = false
	_commit_band(list)
	return true


func dismiss(id: String) -> bool:
	var list: Array = band()
	if not list.has(id):
		return false
	list.erase(id)
	var dismissed: Array = Ctx.save.data.get("dismissed", [])
	if not dismissed.has(id):
		dismissed.append(id)
	Ctx.save.data["dismissed"] = dismissed
	Ctx.save.data.solo = list.is_empty()
	_commit_band(list)
	return true


# The newcomer takes the leaver's place in the line; the leaver waits in reserve, not dismissed.
func swap_band(in_id: String, out_id: String) -> bool:
	var list: Array = band()
	var at := list.find(out_id)
	if at < 0 or list.has(in_id) or not companion_unlocked(in_id):
		return false
	list[at] = in_id
	Ctx.save.data.get("dismissed", []).erase(in_id)
	_commit_band(list)
	return true


func _commit_band(list: Array) -> void:
	Ctx.save.data.band = list
	Ctx.save.write()
	sync_party()


# Health a companion would bring, as [hp, max]: their field body, their reserve snapshot, or full.
func companion_health(id: String) -> Array:
	for c in party:
		if is_instance_valid(c) and c.id == id:
			return [c.hp, c.max_hp]
	var full := float(Db.COMPANIONS[id].hp)
	return [float(band_state.get(id, {}).get("hp", full)), full]


func in_combat() -> bool:
	if lock_state != "":
		return true
	for m in monsters:
		if is_instance_valid(m) and m.alive and m.global_position.distance_to(hunter.position) < 360.0:
			return true
	return false


# A first clear brings any new member of the band straight onto the field behind the hunter, or names who now waits in reserve.
func _welcome(slots_before: int, arrived: Array) -> void:
	var cid := String(Ctx.save.data["class"])
	var joiner := Db.joins_after(cid, Ctx.save.story_count())
	var slots := band_capacity()
	var now: Array = band()
	var added: Array = sync_party(true)
	for c in added:
		c.bark("join", true)
		fx.burst(c.core_position(), c.def.color, 24.0)
		hud.companion_arrived(c.id)
	if joiner == "" and slots == slots_before and added.is_empty():
		return
	Ctx.audio.sfx("band_arrival" if not added.is_empty() else "stamp", -9.0, 1.0, 0.0)
	var text := ""
	var col := Color(1.0, 0.88, 0.6)
	var first_in: String = joiner if arrived.has(joiner) else (String(arrived[0]) if not arrived.is_empty() else "")
	if first_in != "":
		text = "%s joined · %s · %d/%d" % [Db.COMPANIONS[first_in].short, Db.companion_role(first_in), now.size(), slots]
		col = Db.COMPANIONS[first_in].color
	elif joiner != "":
		text = "%s available · %s · %s at a watch-fire" % [Db.COMPANIONS[joiner].short, Db.companion_role(joiner), "Swap" if now.size() >= slots else "Recruit"]
		col = Db.COMPANIONS[joiner].color
	else:
		text = "The band can grow · %d/%d" % [now.size(), slots]
		if now.size() < slots and _has_reserve():
			text += " · Recruit at a watch-fire"
	hud.band_notice(text, col)


# Upgrades Brannoc could forge right now. Carried spoils count when the player is about to bank them (watch-fire menu).
func forge_ready(carried := false) -> Array:
	var stock: Dictionary = Ctx.save.data.materials.duplicate()
	if carried:
		for k in loot:
			stock[k] = int(stock.get(k, 0)) + int(loot[k])
	return Db.upgrades_affordable(Ctx.save.data.upgrades, stock)


func _has_reserve() -> bool:
	var now: Array = band()
	for id in Db.band_order(String(Ctx.save.data["class"])):
		if companion_unlocked(id) and not now.has(id):
			return true
	return false


func party_bark(key: String) -> void:
	if party.is_empty():
		return
	var alive: Array = party.filter(func(c): return is_instance_valid(c) and not c.downed)
	if not alive.is_empty():
		alive.pick_random().bark(key, true)


func party_power() -> float:
	return hunter.weapon_mult


func taunt(tank: Node2D, r: float) -> int:
	var near: Array = []
	for m in monsters:
		if is_instance_valid(m) and m.alive and m.follows_aggro() and m.global_position.distance_to(tank.global_position) < r:
			near.append(m)
	near.sort_custom(func(a, b): return a.global_position.distance_squared_to(tank.global_position) < b.global_position.distance_squared_to(tank.global_position))
	var held := 0
	for m in near:
		if held >= TAUNT_CAP:
			break
		if m.taunted_by(tank):
			held += 1
	return held


func depart(to_region: int) -> void:
	player_shots.clear()
	refuge.leave()
	if camp.get_parent() == self:
		# The epilogue reuses this camp before the next normal visit.
		camp.reset_visit()
		remove_child(camp)
	_add_world()
	for i in fires.size():
		fires[i].visible = true
		if Ctx.save.fire_lit(i) and not fires[i].lit:
			fires[i].kindle()
	mode = "field"
	checkpoint_region = to_region
	hunter.retry()
	hunter.position = Db.REGIONS[to_region].fire + Vector2(24, 0)
	hunter.velocity = Vector2.ZERO
	hunter.suspended = false
	safe_pos = hunter.position
	camera_warp = true
	_follow_camera(0.0)
	camera.reset_smoothing()
	announced.clear()
	_set_region(to_region)
	Ctx.save.data.stats.expeditions = int(Ctx.save.data.stats.expeditions) + 1
	Ctx.audio.sfx("door", -6.0)
	hunter.bell_ready = relic("bone_bell")
	_spawn_party()


func _set_region(i: int) -> void:
	moment_t = 2.5
	if mode == "field":
		if Db.ROUTE.find(i) > Db.ROUTE.find(int(Ctx.save.data.stats.best_depth)):
			Ctx.save.data.stats.best_depth = i
	_warm(i)
	var next := Db.next_region(i)
	if next >= 0:
		_queue_prefetch(next)
	region_i = i
	region = Db.REGIONS[i]
	_sync_oath_guard()
	region_color = region.color
	bullet_colors = region.bullets
	frostbound = region.get("frostbound", false)
	tier = Db.DIFFICULTY[i]
	density = 0.62 + 0.07 * tier
	enemy_bullets.speed_mult = 0.82 + 0.03 * tier
	cooldown_mult = 1.0 - 0.03 * tier
	if lock_state == "warden" and boss != null:
		return
	Ctx.audio.play_music(region.music, 1.5)
	if not announced.has(i):
		announced[i] = true
		hud.area_title(region.name)
		if not narrated.has(i):
			narrated[i] = true
			hud.say("", String(region.intro), Color(0.86, 0.78, 0.62))


func region_title() -> String:
	if mode == "camp":
		return refuge.location()
	return "%s  ·  %s" % [region.name.to_upper(), region.epithet.to_upper()]


func _region_at(x: float) -> int:
	for i in Db.ROUTE:
		var span: Vector2 = Db.REGIONS[i].span
		if x < span.y:
			return i
	return Db.STORY_END


func unbanked_count() -> int:
	var n := 0
	for k in loot:
		n += int(loot[k])
	return n


func _bank() -> void:
	for k in loot:
		Ctx.save.add_mat(k, int(loot[k]))
	loot.clear()
	Ctx.save.write()


func wave_label() -> String:
	match lock_state:
		"waves":
			return "ONSLAUGHT  %d / %d" % [wave + 1, int(region.waves)]
		"warden":
			return ""
	return ""


func prompt_text() -> String:
	if menus.is_open() or hunter == null or hunter.dead:
		return ""
	if mode == "camp":
		var resident: String = refuge.nearby()
		if resident != "":
			return "[E] " + refuge.prompt(resident)
	if mode == "field" and lock_state == "":
		var f := _near_fire()
		if f >= 0:
			return "[E] REST AT THE WATCH-FIRE"
	return ""


# What the interact action would do right now, for the touch button: "" when it would do nothing.
func interact_label() -> String:
	if menus == null or menus.is_open() or hunter == null or hunter.dead:
		return ""
	if mode == "camp" and camp != null:
		var resident: String = refuge.nearby()
		if resident != "":
			return refuge.verb(resident)
		if camp.nearest_villager(hunter) != null:
			return "TRAIN" if camp.nearest_villager(hunter).drilling else "TALK"
	if mode == "field" and lock_state == "" and _near_fire() >= 0:
		return "REST"
	return ""


func _near_fire() -> int:
	for i in fires.size():
		if Ctx.save.fire_lit(i) and hunter.position.distance_to(fires[i].position) < 70.0:
			return i
	return -1


func world_to_screen(p: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * p


func _unhandled_input(event: InputEvent) -> void:
	if menus.is_open() or mode == "title" or mode == "cinematic":
		return
	if event.is_action_pressed("pause") and not event.is_echo():
		menus.show_pause()
		get_viewport().set_input_as_handled()
		return
	if hunter.dead or not event.is_action_pressed("interact") or event.is_echo():
		return
	if mode == "camp":
		var resident: String = refuge.nearby()
		var npc = camp.nearest_villager(hunter)
		if resident != "":
			camp.reset_visit()
			refuge.interact(resident)
		elif npc != null and refuge.room == "":
			menus.speak(npc)
		get_viewport().set_input_as_handled()
	elif mode == "field" and lock_state == "":
		var f := _near_fire()
		if f >= 0:
			menus.show_fire(f)
			get_viewport().set_input_as_handled()


func rest_at_fire(i: int) -> void:
	_bank()
	hunter.hearts = hunter.max_hearts
	hunter.potions = hunter.max_potions
	for c in party:
		if is_instance_valid(c):
			c.restore()
	# The reserve sleeps at the same fire.
	band_state.clear()
	checkpoint_region = i
	_clear_field()
	fx.burst(fires[i].position + Vector2(0, -20), Color(1, 0.75, 0.35), 40.0)
	Ctx.audio.sfx("chest", -6.0)
	hud.callout("SPOILS BANKED  ·  HEARTS AND FLASKS RESTORED", Color(1, 0.85, 0.5))


func _process(delta: float) -> void:
	if hunter == null or mode == "cinematic":
		return
	player.global_position = hunter.core_position()
	_follow_camera(delta)
	pit_cues.visible = mode == "field"
	var paused := get_tree().paused
	if not paused and not menus.is_open():
		_tick_gates(delta)
	if mode == "camp":
		if not paused and not menus.is_open():
			player_shots.step(delta)
			fx.step(delta)
		camp.update_player(hunter)
		var nearest = camp.nearest_villager(hunter) if refuge.nearby() == "" else null
		for npc in camp.villagers:
			npc.nameplate.visible = npc == nearest and not menus.is_open()
			if npc == nearest and npc.drilling:
				npc.nameplate.text = npc.identity.name + "\n[E] Train"
			if npc == nearest and touch.active:
				npc.nameplate.text = npc.identity.name
		return
	if mode != "field" or paused:
		return
	if not pit_cues.scanned:
		pit_cues.step(self, hunter.position.x)
	_step_prefetch(delta)
	if moment_t > 0.0:
		moment_t -= delta
		if moment_t <= 0.0:
			_check_moments()
	var x: float = hunter.position.x
	var ri := _region_at(x)
	if ri != region_i:
		_set_region(ri)
	if hunter.is_on_floor() and not hunter.dead and hunter.position.y < _fall_limit(x) - 24.0 and _solid_footing(hunter.position):
		if lock_state == "" or lock_rect.grow(-30.0).has_point(hunter.position):
			safe_pos = hunter.position
	for i in fires.size():
		if Ctx.save.fire_lit(i) and x > fires[i].position.x and Db.ROUTE.find(i) > Db.ROUTE.find(checkpoint_region) and lock_state == "":
			checkpoint_region = i
	enemy_bullets.bounds = view_rect.grow(260.0)
	enemy_bullets.step(delta)
	player_shots.step(delta)
	var i := emitters.size() - 1
	while i >= 0:
		Patterns.step_emitter(self, emitters[i], delta)
		if emitters[i].done:
			emitters.remove_at(i)
		i -= 1
	fx.step(delta)
	art_fx.step(delta)
	_step_marks(delta)
	_step_pickups(delta)
	for c in party:
		if is_instance_valid(c) and c.downed:
			c.tick_revive(delta, hunter.position)
	if hunter.dead:
		carted_t += delta
		if carted_t > 2.4:
			carted_t = -999.0
			transition(_respawn)
		return
	if hunter.position.y > _fall_limit(x):
		_fell()
		return
	if lock_state == "":
		_check_lock()
		if lock_state == "":
			_roam(delta)
	else:
		_run_lock(delta)


func _fall_limit(x: float) -> float:
	if x >= WORLD_WIDTH:
		return extension.fall_limit_at(x)
	return Module.CANVAS.y + 48.0


func _fell() -> void:
	if not is_inf(hunter.invulnerable):
		hunter.invulnerable = 0.0
		hunter.step_t = 0.0
		if hunter.hearts > 0:
			hunter.take_hit(hunter.position)
	if hunter.dead:
		return
	var back := safe_pos
	if lock_state != "" and not lock_rect.has_point(back):
		back = _floor_near(Vector2(lock_rect.get_center().x, lock_rect.position.y + 40.0))
	hunter.position = back
	hunter.velocity = Vector2.ZERO
	camera_warp = true
	_follow_camera(0.0)
	camera.reset_smoothing()
	enemy_bullets.cancel_circle(hunter.core_position(), 160.0, true)


func _follow_camera(delta: float) -> void:
	var x: float = hunter.position.x
	var bounds := Rect2(FIELD_LEFT, -60, extension.world_right() - FIELD_LEFT, 540)
	var target_zoom := FIELD_ZOOM
	var target_y: float = hunter.position.y - 70.0
	if mode == "title":
		bounds = Rect2(0, 0, 2200, 540)
		target_y = 270.0
		target_zoom = 1.0
	elif mode == "camp":
		if refuge.room != "":
			camera.zoom = Vector2.ONE
			camera.position = refuge.indoor_center()
			camera.offset = Vector2.ZERO
			view_rect = Rect2(camera.position - Vector2(480, 270), Vector2(960, 540))
			camera_warp = false
			return
		bounds = Rect2(0, -40, Refuge.WIDTH, 580)
		target_y = hunter.position.y - 90.0
		target_zoom = CAMP_ZOOM
	elif x >= WORLD_WIDTH:
		bounds = extension.camera_bounds_at(x)
		var entry: float = WORLD_WIDTH + extension.REGIONS[0].offset.x
		var exit: float = WORLD_WIDTH + extension.view_bounds[2].position.x
		target_zoom += 0.25 * smoothstep(WORLD_WIDTH, entry, x) * (1.0 - smoothstep(exit - extension.CONNECTOR_WIDTH, exit, x))
		if region.has("zoom"):
			target_zoom = minf(target_zoom, region.zoom)
		target_y = hunter.position.y - 84.0 / target_zoom
	var snap: bool = camera.position.distance_to(hunter.position) > 760 or camera_warp
	camera_warp = false
	var locked := mode == "field" and lock_state != ""
	if snap or mode != "field":
		_lock_blend = 1.0 if locked else 0.0
	else:
		_lock_blend = move_toward(_lock_blend, 1.0 if locked else 0.0, delta / LOCK_EASE)
	var lock_w := smoothstep(0.0, 1.0, _lock_blend)
	if lock_w > 0.0:
		target_zoom = lerpf(target_zoom, minf(target_zoom, 1.25), lock_w)
		target_y = lerpf(target_y, hunter.position.y - 84.0 / target_zoom, lock_w)
	if intro_t > 0.0 and is_instance_valid(boss):
		intro_t -= delta
		target_zoom = 1.9
		x = boss.global_position.x
		target_y = boss.global_position.y - 30.0
		hunter.velocity.x *= 0.5
	var blend := 1.0 if snap else 1.0 - exp(-delta * 8.0)
	camera.zoom = camera.zoom.lerp(Vector2.ONE * target_zoom, blend)
	var half_view := Vector2(480, 270) / camera.zoom
	var want_lead := clampf(hunter.velocity.x * 0.18, -44, 44) / camera.zoom.x
	_cam_lead = want_lead if snap else lerpf(_cam_lead, want_lead, 1.0 - exp(-delta * 4.0))
	var center := Vector2(x + _cam_lead, target_y)
	# The arena clamp acts on the target and fades in, so the view glides onto the walls instead of jumping.
	if lock_w > 0.0:
		center.x = lerpf(center.x, _clamp_view_x(center.x, lock_rect.position.x, lock_rect.end.x, half_view.x), lock_w)
	var next := camera.position.lerp(center, blend)
	if not snap:
		next.y = lerpf(camera.position.y, center.y, 1.0 - exp(-delta * 3.5))
	next.x = _clamp_view_x(next.x, bounds.position.x, bounds.end.x, half_view.x)
	if locked:
		var held_x := _clamp_view_x(next.x, lock_rect.position.x, lock_rect.end.x, half_view.x)
		if _lock_settle < 0.0:
			_lock_settle = 0.0
			_lock_overflow = camera.position.x - _clamp_view_x(camera.position.x, lock_rect.position.x, lock_rect.end.x, half_view.x)
		else:
			_lock_settle += delta
		if snap:
			_lock_overflow = 0.0
		# Overflow allowed past the arena edge shrinks from the entry overflow to zero, so the view settles without a residual snap.
		var allow := _lock_overflow * (1.0 - smoothstep(0.0, LOCK_EASE, _lock_settle))
		next.x = held_x + clampf(next.x - held_x, minf(allow, 0.0), maxf(allow, 0.0))
	else:
		_lock_settle = -1.0
	next.y = clampf(next.y, bounds.position.y + half_view.y, maxf(bounds.position.y + half_view.y, bounds.end.y - half_view.y))
	camera.position = next
	view_rect = Rect2(next - half_view, half_view * 2.0)
	_shake = maxf(0.0, _shake - delta * 30.0)
	var amount: float = _shake * float(Ctx.save.data.settings.shake)
	camera.offset = Vector2(randf_range(-amount, amount), randf_range(-amount, amount)) if amount > 0.1 else Vector2.ZERO


func _clamp_view_x(cx: float, left: float, right: float, half_w: float) -> float:
	if right - left < half_w * 2.0:
		return (left + right) * 0.5
	return clampf(cx, left + half_w, right - half_w)


func _check_lock() -> void:
	if Ctx.save.is_cleared(region_i):
		return
	var lock: Vector2 = region.lock
	var x: float = hunter.position.x
	if x > lock.x + 70.0 and x < lock.y - 70.0 and hunter.is_on_floor():
		_begin_lock()


func _begin_lock() -> void:
	var lock: Vector2 = region.lock
	var top := view_rect.position.y
	var bottom := view_rect.end.y
	if hunter.position.x >= WORLD_WIDTH:
		var cb: Rect2 = extension.camera_bounds_at(hunter.position.x)
		top = cb.position.y
		bottom = cb.end.y
	else:
		top = -60.0
		bottom = 480.0
	lock_rect = Rect2(lock.x, top, lock.y - lock.x, bottom - top)
	for side in [lock.x - 8.0, lock.y + 8.0]:
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(16, 3000)
		shape.shape = rect
		shape.position = Vector2(side, 300)
		walls.add_child(shape)
	# Roaming warnings can still be counting down on the far side of either wall.
	marks = marks.filter(func(mark): return mark.pos.x >= lock.x + 40.0 and mark.pos.x <= lock.y - 40.0)
	var checked := _validated_spawns()
	if checked:
		for mark in marks.duplicate():
			if not _mark_reaches(mark):
				marks.erase(mark)
				_deferred.append({"kind": mark.kind, "elite": mark.elite})
	for m in monsters:
		if not m.alive:
			continue
		if m.position.x < lock.x or m.position.x > lock.y:
			m.alive = false
			m.queue_free()
		elif checked and m.ground and not m.is_boss and not _reaches(m.global_position + Vector2(0, m.foot), _spawn_anchor(), m.kind_id):
			# A roamer sealed off from the arena floor comes back in through a fresh telegraph.
			m.alive = false
			m.queue_free()
			_deferred.append({"kind": m.kind_id, "elite": m.elite})
		else:
			m.confine_to_arena()
	lock_state = "waves"
	for c in party:
		if is_instance_valid(c) and not lock_rect.grow(-20.0).has_point(c.global_position):
			c._regroup(hunter)
	wardens_left = region.wardens.duplicate()
	if warden_checkpoint.has(region_i):
		_begin_wardens()
		return
	wave = 0
	_start_wave()
	Ctx.audio.sfx("boss_warn", -4.0, 1.3)
	hud.callout("THE ONSLAUGHT BEGINS", region_color.lerp(Color.WHITE, 0.3))
	party_bark("lock")


func _unlock() -> void:
	for c in walls.get_children():
		c.queue_free()
	lock_state = ""
	boss = null
	intro_t = 0.0
	_deferred.clear()
	_form_owed.clear()


func _start_wave() -> void:
	hunter.oath_ready = relic("oath_plate")
	wave_spawned = 0
	wave_budget = 8 + wave * 3 + tier + 2 * party.size()
	wave_gap = 0.0
	spawn_t = 0.18 if Db.FORMATIONS.has(region.id) else 0.6
	_form_group = 0
	_form_cycle = 0
	_form_elite = false
	_form_owed.clear()
	var area := _spawn_area()
	var room_r: float = area.end.x - hunter.position.x
	var room_l: float = hunter.position.x - area.position.x
	if wave == 0:
		_form_side = 1.0 if room_r >= room_l else -1.0
	elif (room_l if _form_side > 0.0 else room_r) >= 230.0:
		# Each wave opens from the flank the last one did not, when there is floor to come in on.
		_form_side = -_form_side


func _run_lock(delta: float) -> void:
	if lock_state == "waves":
		if wave_gap > 0.0:
			wave_gap -= delta
			if wave_gap <= 0.0:
				_start_wave()
			return
		spawn_t -= delta
		var cap := int(region.get("mob_cap", 7 + tier))
		if Db.FORMATIONS.has(region.id):
			_run_formation(cap)
		elif spawn_t <= 0.0 and wave_spawned < wave_budget and _alive_count() < cap:
			spawn_t = maxf(0.55, 1.5 - tier * 0.1 - wave * 0.1)
			var n := mini(randi_range(2, 4), wave_budget - wave_spawned)
			var last_wave := wave == int(region.waves) - 1
			for k in n:
				var kind: String = region.commons.pick_random()
				var elite := false
				if last_wave and wave_spawned == wave_budget / 2:
					kind = region.elites.pick_random()
					elite = true
				if _queue_spawn(kind, elite):
					wave_spawned += 1
		if wave_spawned >= wave_budget and _alive_count() == 0 and marks.is_empty() and _deferred.is_empty():
			wave += 1
			if wave >= int(region.waves):
				_begin_wardens()
			else:
				wave_gap = 0.65 if Db.FORMATIONS.has(region.id) else 1.8
				hud.callout("WAVE %d" % (wave + 1), region_color.lerp(Color.WHITE, 0.3))
				_drop(Vector2(hunter.position.x, view_rect.position.y + 60.0), "heart")
				Ctx.audio.sfx("phase", -6.0, 1.2)
	elif lock_state == "warden":
		if boss == null or not is_instance_valid(boss):
			if wardens_left.is_empty():
				_region_cleared()
			else:
				_spawn_warden()
		else:
			spawn_t -= delta
			if spawn_t <= 0.0 and _alive_count() < 3 + tier / 2:
				spawn_t = maxf(3.0, 6.0 - tier * 0.4)
				_queue_spawn(region.commons.pick_random(), false)


# Budget is spent only when a member's telegraph is placed. Pending marks and owed spawns hold cap room, and a
# group waits until all of it fits so the stagger lands as written.
func _run_formation(cap: int) -> void:
	if spawn_t > 0.0 or wave_spawned >= wave_budget:
		return
	var room := cap - _alive_count() - marks.size() - _deferred.size()
	if not _form_owed.is_empty():
		spawn_t = 0.3
		var owed: Array = _form_owed
		_form_owed = []
		for o in owed:
			if room > 0 and _formation_spawn(o):
				room -= 1
			else:
				_form_owed.append(o)
		return
	var f: Dictionary = Db.FORMATIONS[region.id]
	var elite_turn: bool = wave == int(region.waves) - 1 and not _form_elite and wave_spawned >= wave_budget / 2
	var group: Array = f.elite
	if not elite_turn:
		var groups: Array = f.waves[mini(wave, f.waves.size() - 1)]
		group = groups[_form_cycle % groups.size()]
	var take := mini(group.size(), wave_budget - wave_spawned)
	if room < take:
		return
	var lead := _form_side if _form_group % 2 == 0 else -_form_side
	var span := 0.0
	for e in group.slice(0, take):
		var flank := String(e[1])
		var o := {"kind": String(e[0]), "side": lead if flank.begins_with("lead") else -lead, "back": flank.ends_with("_back"),
			"at": float(e[2]), "elite": e.size() > 3 and bool(e[3]), "tries": 0}
		if not _formation_spawn(o):
			_form_owed.append(o)
		span = maxf(span, o.at)
	_form_group += 1
	if elite_turn:
		_form_elite = true
	else:
		_form_cycle += 1
	spawn_t = maxf(0.65, 1.0 - wave * 0.12) + span * 0.25


# Its flank at range, its flank up close, the other flank, then (after repeated misses) the region's flyer.
func _formation_spawn(o: Dictionary) -> bool:
	var delay: float = (1.0 if o.elite else 0.75) + o.at
	var tries: Array = [[o.side, o.back], [-o.side, false]]
	if o.back:
		tries.insert(1, [o.side, false])
	for t in tries:
		if _queue_spawn(o.kind, o.elite, t[0], t[1], delay):
			wave_spawned += 1
			return true
	o.tries += 1
	if o.tries >= 3 and _is_ground(o.kind):
		var reserve: String = o.kind if o.elite else Db.FORMATIONS[region.id].air
		if not _queue_spawn(reserve, o.elite, 0.0, false, delay):
			return false
		wave_spawned += 1
		return true
	return false


func _begin_wardens() -> void:
	lock_state = "warden"
	warden_checkpoint[region_i] = true
	spawn_t = 5.0
	_spawn_warden()


func _spawn_warden() -> void:
	var id: String = wardens_left.pop_front()
	boss = Boss.new()
	actors.add_child(boss)
	boss.setup_boss(self, id)
	boss.max_hp *= 1.0 + 0.15 * party.size()
	boss.hp = boss.max_hp
	party_bark("warden")
	boss.died.connect(_on_monster_died)
	boss.tree_exiting.connect(monsters.erase.bind(boss))
	boss.phase_changed.connect(_on_boss_phase)
	monsters.append(boss)
	hud.show_boss(boss)
	hud.banner(boss.title, "WARDEN OF %s" % region.name.to_upper(), 3.0)
	intro_t = 1.7
	# A follow-up warden's intro must not open with adds already due from the previous fight.
	spawn_t = maxf(spawn_t, 3.0)
	hud.letterbox(1.7)
	slowmo(0.45, 1.2)
	Ctx.audio.sfx("boss_warn", 0.0)
	if Ctx.assets.has_sfx("warden_roar_low"):
		Ctx.audio.sfx("warden_roar_low", 2.0)
	Ctx.audio.play_music("final" if boss.final_boss else "warden", 0.8)
	shake(8.0)


func _on_boss_phase(i: int, phase_name: String) -> void:
	if boss == null:
		return
	hunter.oath_ready = relic("oath_plate")
	hud.spell_card(phase_name, i, boss.phases.size())
	if i > 0:
		Ctx.audio.sfx("phase", 0.0)
		shake(10.0)


func phase_break(b: Node2D) -> void:
	var cleared: int = enemy_bullets.clear_all(true)
	hunter.gain_meter(minf(30.0, cleared * 0.3))
	fx.shockwave(b.global_position, 600.0, region_color)
	slowmo(0.4, 0.6)
	_drop(b.global_position, "heart")


func _sync_oath_guard() -> void:
	if is_instance_valid(oath_guard):
		oath_guard.queue_free()
		oath_guard = null
	if region_i != Db.FOURTH_SLOT_REGION or not Ctx.save.is_cleared(region_i) or Ctx.save.is_cleared(Db.STORY_END):
		return
	var h := Cinematic.ActorSprite.new()
	actors.add_child(h)
	h.setup(Db.APEX.winter_apex.actor, Db.HALVARD_SCALE)
	h.set_facing(true)
	h.kneel_at_oath()
	h.position = Db.HALVARD_FOOT - Vector2(0, h._shadow_y)
	oath_guard = h


func _halvard_scene(walked: Array, slots_before: int, arrived: Array) -> void:
	hud.clear_talk()
	_shake = 0.0
	var film = load("res://campaign/onslaught/epilogue.gd").new()
	film.last_order = true
	film.wait_attack_release = Input.is_action_pressed("attack")
	film.oath_band = walked
	film.play(self, func():
		hunter.suspended = false
		camera_warp = true
		_follow_camera(0.0)
		camera.reset_smoothing()
		_welcome(slots_before, arrived)
		if hud.relic_pop == "oath_plate":
			hud.relic_found("oath_plate")
		hud.banner("THE WATCH HOLDS", "The watch-fire in Crystal Highlands is lit.", 4.0))


func _region_cleared() -> void:
	var first: bool = not Ctx.save.is_cleared(region_i)
	var walked: Array = band()
	var slots_before := band_capacity()
	Ctx.save.mark_cleared(region_i)
	fit_band()
	var arrived: Array = band().filter(func(id): return not walked.has(id))
	warden_checkpoint.erase(region_i)
	_unlock()
	hud.hide_boss()
	_bank()
	var next := Db.next_region(region_i)
	if next >= 0:
		fires[next].kindle()
	Ctx.audio.play_music(region.music, 2.0)
	if region_i == Db.STORY_END:
		hud.banner("THE FRONTIER SLEEPS", "The wood stops burning. For one night, nothing walks on the Refuge walls.", 6.0)
		Ctx.audio.play_music("victory", 1.0)
		if first:
			get_tree().create_timer(5.0, false).timeout.connect(play_epilogue)
	elif region_i == Db.FOURTH_SLOT_REGION and first:
		_sync_oath_guard()
		_halvard_scene(walked, slots_before, arrived)
	elif Db.COAST_RELICS.has(region.id):
		if first:
			var reward: String = Db.COAST_RELICS[region.id]
			grant_relic(_minor_relic() if Ctx.save.data.relics.has(reward) else reward)
			if not arrived.is_empty():
				_welcome(slots_before, arrived)
		var news := "The toll is paid. The steps lead down to the Sunken Catacombs."
		if region.id == "fen":
			news = "The fog lifts. A bell answers from Saltwake Quay."
		elif region.id == "quay":
			news = "The chains haul up an empty Watch coat. Saltwake Keep stands open."
		hud.banner("WARDEN SLAIN", news, 4.0)
		party_bark("clear")
	else:
		hud.banner("WARDEN SLAIN", "Spoils banked. The watch-fire in %s is lit." % Db.REGIONS[next].name, 4.0)
		if first:
			_welcome(slots_before, arrived)
		if not first or arrived.is_empty():
			party_bark("clear")
		if first:
			var ch: Dictionary = Db.CHRONICLE[region_i]
			get_tree().create_timer(4.5, false).timeout.connect(menus.show_story.bind(ch.title, Db.chronicle_body(region_i, String(Ctx.save.data["class"]), walked, arrived), false))


func _alive_count() -> int:
	var n := 0
	for m in monsters:
		if is_instance_valid(m) and m.alive and not m.is_boss:
			n += 1
	return n


func _roam(delta: float) -> void:
	roam_t -= delta
	if roam_t > 0.0:
		return
	var cleared: bool = Ctx.save.is_cleared(region_i)
	roam_t = maxf(1.3, 3.2 - tier * 0.2) * (1.8 if cleared else 1.0)
	if _alive_count() >= 4 + tier / 2:
		return
	for k in randi_range(1, 2):
		_queue_spawn(region.commons.pick_random(), false)


func _mob_limit_reached(extra := 0) -> bool:
	var n := _alive_count() + marks.size() + extra
	if lock_state == "warden":
		return n >= 3 + tier / 2
	return region.has("mob_cap") and n >= int(region.mob_cap)


func _queue_spawn(kind: String, elite: bool, side := 0.0, back := false, delay := -1.0) -> bool:
	if _mob_limit_reached():
		return false
	var pos := _spawn_point(kind, side, back)
	# A lone ledge may have no reachable ground beyond the hunter's safety radius.
	if pos == Vector2.INF and side == 0.0 and region_i > Db.STORY_END and _is_ground(kind):
		kind = "ghost_hunter" if elite else "ghostfire"
		pos = _spawn_point(kind)
	if pos == Vector2.INF:
		return false
	if delay < 0.0:
		delay = 1.0 if elite else 0.75
	marks.append({"kind": kind, "pos": pos, "elite": elite, "t": 0.0, "delay": delay})
	return true


func _spawn_area() -> Rect2:
	var area := view_rect.intersection(lock_rect) if lock_state != "" else view_rect
	var span: Vector2 = region.span
	return area.intersection(Rect2(span.x, area.position.y, span.y - span.x, area.size.y))


func _spawn_clear(pos: Vector2, ground: bool, area: Rect2) -> bool:
	if not area.grow_individual(-40, -24, -40, -28).has_point(pos):
		return false
	if pos.y + 32.0 >= _fall_limit(pos.x) or _in_rock(pos):
		return false
	if ground:
		var feet := pos + Vector2.DOWN * 28.0
		return _solid_footing(feet) and not _in_rock(feet + Vector2.UP * 42.0)
	return not _in_rock(pos + Vector2.DOWN * 18.0) and not _in_rock(pos + Vector2.UP * 18.0)


# side -1/1 keeps the point on that flank of the hunter; back keeps it at range.
func _spawn_point(kind: String, side := 0.0, back := false) -> Vector2:
	var ground := _is_ground(kind)
	# Formation waves also require a walkable route to the hunter, so no raider is left on a sealed ledge.
	var checked := _validated_spawns() or (lock_state == "waves" and Db.FORMATIONS.has(region.id))
	var anchor := _spawn_anchor()
	var area := _spawn_area()
	if area.size.x <= 80.0 or area.size.y <= 160.0:
		return Vector2.INF
	var left := area.position.x + 40.0
	var right := area.end.x - 40.0
	var near := 300.0 if back else 150.0
	if side < 0.0:
		right = minf(right, hunter.position.x - near)
	elif side > 0.0:
		left = maxf(left, hunter.position.x + near)
	if right <= left:
		return Vector2.INF
	for attempt in (12 if checked else 8):
		var x := randf_range(left, right)
		if absf(x - hunter.position.x) < 150.0:
			continue
		if _mark_near(x):
			continue
		var hy: float = hunter.position.y
		if ground:
			var start_y := hy - 130.0
			if checked:
				# Search the fighting floor before the high ledges above it.
				hy = anchor.y
				start_y = hy - 64.0
			var hit := _ray(Vector2(x, maxf(area.position.y, start_y)), Vector2(x, minf(area.end.y, hy + 110.0)))
			if hit.is_empty():
				continue
			var point: Vector2 = hit.position + Vector2.UP * 28.0
			if hit.normal.y > -0.5 or not _spawn_clear(point, true, area):
				continue
			if checked and not _reaches(hit.position, anchor, kind):
				continue
			return point
		else:
			var top := area.position.y + 40.0
			var p := Vector2(x, clampf(hy - randf_range(80.0, 220.0), top, area.end.y - 120.0))
			if not _spawn_clear(p, false, area):
				continue
			return p
	if ground:
		return _floor_beside(anchor, left, right)
	return Vector2.INF


# Regions whose authored geometry has sealed floors (the catacomb ceiling slab's roof, the pocket
# behind it) that a ray from above lands on. Spawns there must walk-connect to the hunter.
func _validated_spawns() -> bool:
	return region.id in ["catacombs", "fen", "quay", "keep"]


func _is_ground(kind: String) -> bool:
	return String(Db.MONSTERS[kind].get("arch", "")) in Monster.GROUND_ARCHS


func _mark_near(x: float) -> bool:
	return marks.any(func(mark): return absf(mark.pos.x - x) < 48.0)


func _spawn_anchor() -> Vector2:
	return hunter.position if hunter.is_on_floor() else safe_pos


# A ground monster standing at feet can walk to the hunter's footing.
func _reaches(feet: Vector2, anchor: Vector2, kind := "") -> bool:
	if _in_rock(feet + Vector2(0, -36.0)):
		return false
	var vault: bool = feet.y > anchor.y + STEP_HEIGHT and kind != "" and Db.MONSTERS[kind].get("arch", "") in Monster.CLOSERS
	var end := _walk_floor(feet, anchor.x, STEP_HEIGHT, 160.0, vault)
	return end != Vector2.INF and absf(end.y - anchor.y) <= STEP_HEIGHT


# Follows the floor toward to_x the way a ground monster walks it: steps up no taller than climb,
# drops no deeper than drop, no gaps, no crawlspaces. Vector2.INF when the walk is blocked.
func _walk_floor(from: Vector2, to_x: float, climb: float, drop: float, vault := false) -> Vector2:
	var x := from.x
	var y := from.y
	while absf(to_x - x) > 0.5:
		var prev := x
		x = move_toward(x, to_x, 16.0)
		var start := Vector2(x, y - climb)
		if _in_rock(start) or (vault and y > from.y - climb and not _ray(start, Vector2(x, y - Monster.VAULT_RISE)).is_empty()):
			if not vault:
				return Vector2.INF
			start.y = y - Monster.VAULT_RISE
			if _in_rock(start) or not _ray(Vector2(prev, y - 24.0), Vector2(prev, start.y - 30.0)).is_empty():
				return Vector2.INF
		var hit := _ray(start, Vector2(x, y + drop))
		if hit.is_empty():
			return Vector2.INF
		y = hit.position.y
		if _in_rock(Vector2(x, y - 36.0)):
			return Vector2.INF
	return Vector2(x, y)


# Keep the telegraph outside melee range even when random placement fails.
func _floor_beside(anchor: Vector2, left: float, right: float) -> Vector2:
	var dirs := [-1.0, 1.0]
	dirs.shuffle()
	for reach in [260.0, 320.0, 200.0, 380.0, 150.0, 440.0, 500.0]:
		for dir in dirs:
			var x: float = anchor.x + dir * reach
			if x < left or x > right or _mark_near(x) or absf(x - hunter.position.x) < 150.0:
				continue
			var end := _walk_floor(anchor, x, STEP_HEIGHT, STEP_HEIGHT)
			if end != Vector2.INF and _spawn_clear(end + Vector2.UP * 28.0, true, _spawn_area()):
				return end + Vector2(0, -28.0)
	return Vector2.INF


func _mark_reaches(mark: Dictionary) -> bool:
	if not _is_ground(mark.kind):
		return true
	if lock_state != "" and not lock_rect.has_point(mark.pos):
		return false
	return _reaches(mark.pos + Vector2(0, 28.0), _spawn_anchor(), mark.kind)


# Summons that found no reachable floor wait for one instead of vanishing. Owed entries count
# toward the cap so a summoner cannot bank an unbounded backlog.
func _queue_or_defer(kind: String, elite: bool) -> void:
	if _mob_limit_reached(_deferred.size()):
		return
	if not _queue_spawn(kind, elite) and _validated_spawns():
		_deferred.append({"kind": kind, "elite": elite})


# Already-owed entries are kept at the cap; only a successful telegraph removes one.
func _retry_deferred(delta: float) -> void:
	if _deferred.is_empty():
		return
	_deferred_t -= delta
	if _deferred_t > 0.0:
		return
	_deferred_t = 0.3
	var retry: Array = _deferred
	_deferred = []
	for d in retry:
		if _queue_spawn(d.kind, d.elite):
			continue
		# In the orc country a ground role that keeps finding no reachable floor comes back by air instead of holding the wave.
		if Db.FORMATIONS.has(region.id) and not d.elite and _is_ground(d.kind) and not _mob_limit_reached():
			d["tries"] = int(d.get("tries", 0)) + 1
			if d.tries >= 4:
				d.kind = Db.FORMATIONS[region.id].air
		_deferred.append(d)


func warden_drop_point() -> Vector2:
	var hy: float = hunter.position.y
	var side := -1.0 if hunter.position.x > lock_rect.get_center().x else 1.0
	for dx in [220.0, 300.0, 140.0, 380.0]:
		var x: float = clampf(hunter.position.x + side * dx, lock_rect.position.x + 70.0, lock_rect.end.x - 70.0)
		var from := Vector2(x, maxf(hy - 220.0, lock_rect.position.y + 30.0))
		var hit := _ray(from, Vector2(x, hy + 160.0))
		if not hit.is_empty() and hit.position.y > from.y + 2.0 and hit.position.y > lock_rect.position.y + 60.0:
			if _validated_spawns() and not _reaches(hit.position, _spawn_anchor()):
				continue
			return Vector2(x, maxf(lock_rect.position.y + 48.0, hit.position.y - 240.0))
	return Vector2(lock_rect.get_center().x, clampf(hy - 240.0, lock_rect.position.y + 48.0, lock_rect.end.y - 80.0))


func respawn_stranded(kind: String, elite: bool) -> bool:
	return _queue_spawn(kind, elite)


# Ground under both edges of the feet, so a respawn never lands on a lip and slides back into the pit.
func _solid_footing(p: Vector2) -> bool:
	for dx in [-14.0, 14.0]:
		if _ray(p + Vector2(dx, -4.0), p + Vector2(dx, 20.0)).is_empty():
			return false
	return true


func _in_rock(p: Vector2) -> bool:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = p
	q.collision_mask = 1
	for hit in get_world_2d().direct_space_state.intersect_point(q, 4):
		if hit.collider is StaticBody2D:
			return true
	return false


func _ray(from: Vector2, to: Vector2) -> Dictionary:
	var q := PhysicsRayQueryParameters2D.create(from, to, 3)
	return get_world_2d().direct_space_state.intersect_ray(q)


func _step_marks(delta: float) -> void:
	var i := marks.size() - 1
	while i >= 0:
		var m: Dictionary = marks[i]
		m.t += delta
		if m.t >= m.delay:
			marks.remove_at(i)
			# The hunter may have moved since the telegraph was placed; re-place rather than strand.
			if not _spawn_clear(m.pos, _is_ground(m.kind), _spawn_area()) or (_validated_spawns() and not _mark_reaches(m)):
				if lock_state != "":
					_deferred.append({"kind": m.kind, "elite": m.elite})
			else:
				_create_monster(m.kind, m.pos, m.elite)
		i -= 1
	_retry_deferred(delta)
	_mark_layer.queue_redraw()


func _draw_marks() -> void:
	if lock_state != "":
		var t := Time.get_ticks_msec() / 1000.0
		# The walls are solid from the first frame; the barrier rises with the camera ease so it reads as it closes.
		var show := smoothstep(0.0, 0.4, _lock_blend)
		for side in [lock_rect.position.x, lock_rect.end.x]:
			var inward: float = 1.0 if side == lock_rect.position.x else -1.0
			var bot: float = view_rect.end.y + 20.0
			var top: float = lerpf(bot, view_rect.position.y - 20.0, show)
			for k in 6:
				var w: float = 3.0 + k * 5.0
				_mark_layer.draw_rect(Rect2(side if inward > 0 else side - w, top, w, bot - top), Color(region_color, (0.10 - k * 0.014) * show))
			_mark_layer.draw_line(Vector2(side, top), Vector2(side, bot), Color(region_color.lerp(Color.WHITE, 0.5), (0.55 + 0.25 * sin(t * 5.0)) * maxf(show, 0.35)), 2.0)
			for e in 14:
				var ph: float = fposmod(t * (0.25 + 0.04 * (e % 5)) + e * 0.137, 1.0)
				var ey: float = lerpf(bot, top, ph)
				var ex: float = side + inward * (4.0 + 10.0 * absf(sin(e * 1.7 + t)))
				_mark_layer.draw_circle(Vector2(ex, ey), 1.6, Color(region_color.lerp(Color.WHITE, 0.6), 0.8 * (1.0 - ph) * show))
	for m in marks:
		var k: float = m.t / m.delay
		var r: float = (40.0 if m.elite else 20.0) * (1.0 - k * 0.4)
		var c := Color(region_color, 0.25 + 0.5 * k)
		_mark_layer.draw_arc(m.pos, r, 0, TAU, 32, c, 2.0)
		_mark_layer.draw_arc(m.pos, r * k, 0, TAU, 32, Color(region_color, 0.6 * k), 2.0)


func _create_monster(kind: String, pos: Vector2, as_elite: bool) -> Node2D:
	var m := Monster.new()
	m.position = pos
	actors.add_child(m)
	m.setup(self, kind, Db.MONSTERS[kind], as_elite)
	m.max_hp *= 1.0 + 0.18 * party.size()
	m.hp = m.max_hp
	if m.ground:
		m.position.y = pos.y + 28.0 - m.foot
	if lock_state != "":
		m.confine_to_arena()
	m.died.connect(_on_monster_died)
	m.tree_exiting.connect(monsters.erase.bind(m))
	monsters.append(m)
	if m.elite and not m.is_boss:
		var keys: Array = Db.AFFIXES.keys()
		keys.shuffle()
		for i in int(Db.AFFIX_COUNT[region_i]):
			m.add_affix(keys[i])
	if m.elite:
		hud.track_elite(m)
	Ctx.audio.sfx("spawn", -14.0, randf_range(0.9, 1.2))
	return m


func summon(kind: String, n: int, at: Vector2) -> void:
	for i in n:
		_queue_or_defer(kind, false)
	fx.anim_fx(at, "necro_summon", 1.6)
	Ctx.audio.sfx("spawn", -6.0, 0.8)


func nearest_monster(pos: Vector2, max_d: float) -> Node2D:
	var best: Node2D = null
	var bd := max_d
	for m in monsters:
		if is_instance_valid(m) and m.alive and m.targetable:
			var d: float = pos.distance_to(m.global_position)
			if d < bd:
				bd = d
				best = m
	return best


func relic(id: String) -> bool:
	return Ctx.save.data.relics_on.has(id)


func grant_relic(id: String) -> void:
	if id == "" or not Db.RELICS.has(id):
		return
	var owned: Array = Ctx.save.data.relics
	if owned.has(id):
		return
	owned.append(id)
	var on: Array = Ctx.save.data.relics_on
	if on.size() < Db.relic_slots(Ctx.save.story_count()):
		on.append(id)
		hunter.refresh_relics()
	Ctx.save.write()
	hud.relic_found(id)
	Ctx.audio.sfx("power_up", 0.0)


func _minor_relic() -> String:
	var pool: Array = []
	for id in Db.RELIC_ORDER:
		if Db.RELICS[id].from == "elite" and not Ctx.save.data.relics.has(id):
			pool.append(id)
	return "" if pool.is_empty() else pool.pick_random()


func check_bloodrush() -> void:
	if hunter.bloodrush >= BLOODRUSH:
		hunter.bloodrush -= BLOODRUSH
		heal(1, "BLOODRUSH")


func bell_toll(pos: Vector2) -> void:
	var n: int = enemy_bullets.clear_all(true)
	hunter.gain_meter(minf(30.0, n * 0.2))
	fx.shockwave(pos, 700.0, Color(0.9, 0.85, 0.7))
	hud.callout("THE BELL TOLLS", Color(0.95, 0.9, 0.75))
	Ctx.audio.sfx("warden_stinger" if Ctx.assets.has_sfx("warden_stinger") else "phase", 0.0, 1.4)
	slowmo(0.3, 0.8)
	shake(10.0)


func _horn_burst(pos: Vector2) -> void:
	fx.burst(pos, Color(1.0, 0.5, 0.15), 46.0)
	fx.shockwave(pos, 90.0, Color(1.0, 0.55, 0.2))
	Ctx.audio.sfx("explosion", -12.0, randf_range(0.9, 1.15))
	for o in monsters.duplicate():
		if is_instance_valid(o) and o.alive and o.targetable and o.global_position.distance_to(pos) < 90.0:
			o.hit(28.0 * hunter.weapon_mult, pos, 120.0)


func spawn_minion(pos: Vector2) -> void:
	if _mob_limit_reached() or (lock_state == "" and monsters.size() > 40):
		return
	var kind: String = region.commons.pick_random()
	var at := pos + Vector2(randf_range(-20, 20), 0)
	var ground := _is_ground(kind)
	if ground:
		var hit := _ray(at + Vector2.UP * 20.0, at + Vector2.DOWN * 120.0)
		if hit.is_empty() or hit.normal.y > -0.5 or (_validated_spawns() and not _reaches(hit.position, _spawn_anchor(), kind)):
			_queue_or_defer(kind, false)
			return
		at = hit.position + Vector2.UP * 28.0
	if not _spawn_clear(at, ground, _spawn_area()):
		_queue_or_defer(kind, false)
		return
	var m := _create_monster(kind, at, false)
	if m != null:
		m.state_t = m.spawn_time * 0.6


func deal_damage(m: Node2D, dmg: float, from: Vector2, knock: float, src: Node2D = null, primary := false, attack := "") -> bool:
	if src == null:
		dmg *= hunter.damage_scale()
		if relic("root_lens") and (m.elite or m.is_boss):
			dmg *= 1.3
		if relic("ember_coal") and hunter.hearts * 2 <= hunter.max_hearts:
			dmg *= 1.2
		if relic("pyre_ember"):
			dmg *= 1.25
		if relic("cinder_core"):
			dmg *= 1.1
	elif relic("cinder_core"):
		dmg *= 1.35
	var before: float = m.hp
	if attack == "":
		attack = Monster.CLASS_ATTACK.get(hunter.class_id if src == null else String(src.def.get("class", "")), "")
	m.incoming_attack = attack
	m.hit(dmg, from, knock)
	m.incoming_attack = ""
	if src == null:
		hunter.gain_meter(dmg * 0.012)
		m.add_threat(null, dmg)
	else:
		m.add_threat(src, dmg * (TANK_THREAT if src.role == "tank" else 1.0))
	if m.is_boss and m.hp < before:
		warden_damaged.emit(m, before - maxf(m.hp, 0.0), src, primary)
	return m.impact_sounded


func heal_threat(healer: Node2D, amount: float) -> void:
	for m in monsters:
		if is_instance_valid(m) and m.alive and m.global_position.distance_to(healer.global_position) < 420.0:
			m.add_threat(healer, amount)


func _on_strike(rect: Rect2, _damage: int, _knock: float) -> void:
	if mode == "camp" and refuge.room == "" and hunter.position.x < 1500:
		var stage: int = clampi(hunter.combo_stage, 1, 3)
		var power: float = hunter.cdef.primary.damage[stage - 1] * hunter.weapon_mult
		refuge.drill.hit(Rect2(hunter.position + rect.position, rect.size), power)
		Ctx.audio.hero(hunter.class_id, "attack", stage, -8.0)
	if mode != "field":
		return
	var stage: int = clampi(hunter.combo_stage, 1, 3)
	var dmg: float = float(hunter.cdef.primary.damage[stage - 1]) * hunter.weapon_mult
	if hunter.counter_time > 0.0:
		dmg *= 1.8
		hunter.counter_time = 0.0
	var hit := Rect2(hunter.position + rect.position, rect.size)
	var any := false
	var sounded := false
	for m in monsters.duplicate():
		if is_instance_valid(m) and m.alive and m.targetable:
			var mr := Rect2(m.global_position - Vector2(m.radius, m.radius), Vector2(m.radius, m.radius) * 2.0)
			if hit.intersects(mr):
				if deal_damage(m, dmg, hunter.core_position(), 220.0 if stage == 3 else 90.0, null, true):
					sounded = true
				fx.impact(m.global_position, class_color())
				any = true
	var cancelled := 0
	var i: int = enemy_bullets.bullets.size() - 1
	while i >= 0:
		var b = enemy_bullets.bullets[i]
		if b.cancel and hit.grow(6.0).has_point(b.pos):
			fx.spark(b.pos, class_color(), 1)
			enemy_bullets._remove(i)
			cancelled += 1
		i -= 1
	if cancelled > 0:
		hunter.gain_meter(0.5 * cancelled)
	fx.slash(hunter.core_position(), 0.0 if hunter.facing > 0 else PI, rect.size.x, 110.0, class_color(), stage == 3)
	if not Ctx.audio.hero(hunter.class_id, "attack", stage, -4.0):
		Ctx.audio.sfx("slash%d" % stage, -8.0, 1.02, 0.07)
	if any:
		if not sounded:
			Ctx.audio.sfx("hit%d" % randi_range(1, 3), -10.0, 0.92)
		if stage == 3:
			Ctx.audio.sfx("maul_impact", -6.0, 0.95, 0.05, 0.14)
		hitstop(0.035 if stage < 3 else 0.06)


func strike_circle(center: Vector2, r: float, dmg: float, _src, attack := "") -> void:
	for m in monsters.duplicate():
		if is_instance_valid(m) and m.alive and m.targetable and m.global_position.distance_to(center) <= r + m.radius:
			deal_damage(m, dmg, center, 160.0, null, false, attack)


func hunters_art(h, dmg: float) -> void:
	var col := class_color()
	var cp: Vector2 = h.core_position()
	emitters = emitters.filter(func(e): return e.owner != null and is_instance_valid(e.owner) and e.owner.is_boss)
	slowmo(0.5, 0.35)
	Ctx.audio.art(h.class_id)
	match h.class_id:
		"knight":
			_art_bastion(h, dmg)
		"soldier":
			_art_pikes(h, dmg)
		"swordsman":
			_art_cuts(h, dmg)
		"armored_axeman":
			_art_oak(h, dmg)
		"archer":
			_art_starfall(h, dmg)
		"wizard":
			_art_nova(h, dmg)
		"priest":
			_art_silver(h, dmg)
		_:
			enemy_bullets.clear_all(true)
			for m in _art_targets():
				deal_damage(m, dmg * (0.6 if m.is_boss else 1.0), cp, 300.0, null, false, "magic")
	hud.callout("HUNTER'S ART  ·  %s" % String(Db.ARTS.get(h.class_id, {"name": "ART"}).name).to_upper(), col)


func _art_targets() -> Array:
	return monsters.filter(func(m): return is_instance_valid(m) and m.alive and m.targetable and view_rect.grow(40.0).has_point(m.global_position))


func _later(t: float, f: Callable) -> void:
	var caster: int = hunter.get_instance_id()
	get_tree().create_timer(t, false).timeout.connect(func():
		if mode == "field" and is_instance_valid(hunter) and hunter.get_instance_id() == caster and not hunter.dead:
			f.call())


func _art_bastion(h, dmg: float) -> void:
	var steel := Color(0.5, 0.7, 1.0)
	var absorbed := [0]
	h.invulnerable = maxf(h.invulnerable, BASTION_BRACE + 0.35)
	h.guarding = false
	h.brace_t = BASTION_BRACE
	art_fx.shield(h, BASTION_BRACE + 0.1)
	art_fx.bastion(h, BASTION_RADIUS, BASTION_BRACE + 0.1)
	for k in roundi(BASTION_BRACE / 0.05):
		_later(0.05 * k, func(): absorbed[0] += _bastion_swallow(h, steel))
	_later(BASTION_BRACE, func():
		absorbed[0] += _bastion_swallow(h, steel)
		var held: int = absorbed[0]
		var mult := BASTION_BASE + minf(BASTION_SCALE_CAP, held * BASTION_PER_SHOT)
		var c: Vector2 = h.core_position()
		hud.callout("BASTION RECKONING  ·  %d SHOTS HELD  ·  x%.2f" % [held, mult], steel.lerp(Color.WHITE, 0.3))
		art_fx.fracture(h)
		art_fx.reckoning(c, BASTION_SHOCK)
		fx.shockwave(c, BASTION_SHOCK, steel)
		for p in enemy_bullets.cancel_circle(c, BASTION_SHOCK, true):
			fx.spark(p, steel, 1)
		shake(16.0)
		hitstop(0.08)
		var targets := _art_targets()
		for i in targets.size():
			var land := BASTION_SWORD_FALL + 0.03 * mini(i, 10)
			art_fx.spectral_sword(targets[i], land)
			# Capture the id, not the node: a foe freed before the sword lands must not reach the lambda.
			var mid: int = targets[i].get_instance_id()
			_later(land, func():
				var m = instance_from_id(mid)
				if m == null or not m.alive:
					return
				# Struck from directly above so a frontal guard never blunts the reckoning.
				deal_damage(m, dmg * mult * (BASTION_BOSS if m.is_boss else 1.0), m.global_position + Vector2(0, -200), 0.0, null, false, "blade")
				m.stun(1.2)
				art_fx.shards_at(m.global_position, 1.0 if randf() < 0.5 else -1.0, 6)
				shake(6.0)))


func _bastion_swallow(h, steel: Color) -> int:
	var gone: Array = enemy_bullets.cancel_circle(h.core_position(), BASTION_RADIUS, true)
	for p in gone:
		fx.spark(p, steel, 2)
	if not gone.is_empty():
		art_fx.shield_hit(gone.size())
		Ctx.audio.sfx("deflect", -12.0, randf_range(0.8, 1.0))
	return gone.size()


func _art_pikes(h, dmg: float) -> void:
	var lanes := range(24)
	lanes.shuffle()
	art_fx.heaven_pike(h)
	for i in 24:
		var lane: int = lanes[i]
		_later(0.05 * i, func():
			if mode != "field":
				return
			var vr := view_rect
			var x := vr.position.x + 30.0 + (lane + randf_range(0.2, 0.8)) * (vr.size.x - 60.0) / 24.0
			var from := Vector2(x, vr.position.y - 20.0)
			var ang := PI * 0.5 + randf_range(-0.12, 0.12)
			var s: Dictionary = player_shots.dress(player_shots.spawn(from, ang, 1150.0, dmg * 0.42, "spear", Color(1.0, 0.85, 0.45), 99, 0.0, 12.0, true), "pike")
			s.life = 1.2
			var ground := _ray(from, from + Vector2.from_angle(ang) * 900.0)
			if not ground.is_empty():
				s.ground = ground.position)
	_later(1.3, func():
		if mode == "field":
			art_fx.flare_pikes()
			for m in _art_targets():
				m.stun(1.0))
	shake(6.0)


func _art_cuts(h, dmg: float) -> void:
	var targets := _art_targets()
	targets.sort_custom(func(a, b): return a.global_position.distance_to(h.global_position) < b.global_position.distance_to(h.global_position))
	targets = targets.slice(0, 8)
	h.invulnerable = maxf(h.invulnerable, 0.12 * targets.size() + 0.8)
	var col := Color(0.92, 0.12, 0.24)
	var prev: Vector2 = h.core_position()
	var finale := 0.11 * targets.size() + 0.1
	art_fx.glint(h)
	for i in targets.size():
		var mid: int = targets[i].get_instance_id()
		var from := prev
		prev = targets[i].global_position
		_later(0.11 * i, func():
			var m = instance_from_id(mid)
			if mode != "field" or m == null or not m.alive:
				return
			art_fx.dash(from, m.global_position, col)
			_afterimage(h, m.global_position, col)
			# Every cut hangs in the air and opens in order once the last one lands.
			art_fx.cross(m, finale - 0.11 * i + 0.05 * i)
			for c in (3 if m.is_boss else 1):
				deal_damage(m, dmg * 0.8, from, 120.0)
			for p in enemy_bullets.cancel_circle(m.global_position, 90.0):
				fx.spark(p, col, 1))
	_later(finale, func():
		if mode == "field":
			enemy_bullets.clear_all(true)
			art_fx.dash(prev, h.core_position(), col))


func _afterimage(h, at: Vector2, col: Color) -> void:
	art_fx.afterimage(h, at, col, 0.7 if h.class_id == "swordsman" else 0.35)


func _art_oak(h, dmg: float) -> void:
	enemy_bullets.clear_all(true)
	var base: Vector2 = h.global_position
	var bite: Vector2 = art_fx.oak_cleave(h, OAK_ERUPT_GAME)
	for m in _art_targets():
		var under_axe: bool = absf(m.global_position.x - bite.x) < OAK_BITE + m.radius and m.global_position.y > bite.y - 300.0
		var bonus := OAK_BITE_BONUS if under_axe else 0.0
		if under_axe:
			art_fx.oak_bite(m.global_position)
		if m.is_boss:
			deal_damage(m, dmg * (OAK_CLEAVE_BOSS + bonus), base, 0.0, null, false, "blunt")
			m.reel(1.2)
			art_fx.debris(m.global_position + Vector2(0, m.radius), 8)
		elif m.ground:
			deal_damage(m, dmg * (0.9 + bonus), base, 0.0, null, false, "blunt")
			m.vel.y = -560.0
			m.vel.x = signf(m.global_position.x - base.x) * 160.0
			m.stun(2.2)
			art_fx.debris(m.global_position + Vector2(0, m.radius), 5)
		else:
			deal_damage(m, dmg * (0.7 + bonus), base, 200.0, null, false, "blunt")
			m.stun(1.2)
	art_fx.quake(base)
	shake(24.0)
	hitstop(0.12)
	var caster: int = h.get_instance_id()
	get_tree().create_timer(OAK_ERUPT, false, false, true).timeout.connect(func():
		if mode == "field" and is_instance_valid(hunter) and hunter.get_instance_id() == caster and not hunter.dead:
			_oak_erupt(dmg))


# The fissures close on everything the cleave touched: rock teeth burst up beneath each foe.
func _oak_erupt(dmg: float) -> void:
	var targets := _art_targets()
	art_fx.oak_erupt(targets)
	var rock := Color(1.0, 0.62, 0.25)
	for m in targets:
		var root: Vector2 = m.global_position + Vector2(0, m.radius)
		for p in enemy_bullets.cancel_circle(root, 90.0, true):
			fx.spark(p, rock, 1)
		var below: Vector2 = m.global_position + Vector2(0, 200)
		if m.is_boss:
			deal_damage(m, dmg * OAK_ERUPT_BOSS, below, 0.0, null, false, "blunt")
			m.reel(0.9)
		elif m.ground:
			deal_damage(m, dmg * 0.8, below, 0.0, null, false, "blunt")
			m.vel.y = minf(m.vel.y, -420.0)
			m.stun(1.6)
		else:
			deal_damage(m, dmg * 0.5, below, 0.0, null, false, "blunt")
			m.stun(1.0)
	shake(18.0)


func _art_starfall(h, dmg: float) -> void:
	enemy_bullets.clear_all(true)
	for wave in 3:
		_later(0.25 * wave, func():
			if mode != "field":
				return
			var star := Color(0.75, 1.0, 0.85)
			art_fx.rise(h.core_position(), Color(0.55, 1.0, 0.7))
			var top: float = view_rect.position.y - 20.0
			for m in _art_targets():
				var n := 2 if m.elite or m.is_boss else 1
				for k in n:
					var from := Vector2(clampf(m.global_position.x + randf_range(-140.0, 140.0), view_rect.position.x, view_rect.end.x), top - randf_range(0.0, 30.0))
					var s: Dictionary = player_shots.dress(player_shots.spawn(from, (m.global_position - from).angle(), 900.0, dmg * (0.32 if not m.is_boss else 0.2), "arrow", star, 0, 14.0, 9.0, true), "star")
					s.target = m)


func _art_nova(h, dmg: float) -> void:
	var taken: Array = enemy_bullets.take_in_circle(view_rect.get_center(), view_rect.size.length())
	var ember := Color(1.0, 0.55, 0.2)
	var n := maxf(1.0, taken.size())
	# Past 140 embers the floor shrinks so the total stays where the old 140-ember cap held it.
	var per: float = clampf(dmg * 4.0 / n, dmg * 0.05 * minf(1.0, 140.0 / n), dmg * 0.4)
	var stride := ceili(taken.size() / 80.0)
	art_fx.vortex(h)
	for i in taken.size():
		var b = taken[i]
		var foe = _shooter_of(b)
		var ang: float = (foe.global_position - b.pos).angle() if foe != null else b.vel.angle() + PI
		var s: Dictionary = player_shots.dress(player_shots.spawn(b.pos, ang, 380.0, per, "fire", ember, 0, 12.0, 7.0, false), "comet")
		s.life = 3.0
		if foe != null:
			s.target = foe
		if i % stride == 0:
			art_fx.unwind(b.pos)
	for m in _art_targets():
		deal_damage(m, dmg * (0.25 if m.is_boss else 0.4), h.core_position(), 200.0, null, false, "magic")
	shake(10.0)


# Bullets from monsters' own patterns carry their shooter; the rest came from the monster nearest where they spawned.
func _shooter_of(b) -> Node2D:
	var m = b.shooter
	if is_instance_valid(m) and m.alive:
		return m
	var best: Node2D = null
	var bd := 160.0
	for o in monsters:
		if is_instance_valid(o) and o.alive:
			var d: float = b.origin.distance_to(o.global_position)
			if d < bd:
				bd = d
				best = o
	return best


func _art_silver(h, dmg: float) -> void:
	var unmade: Array = enemy_bullets.take_in_circle(view_rect.get_center(), view_rect.size.length())
	var stride := ceili(unmade.size() / 40.0)
	for i in unmade.size():
		if i % stride == 0:
			art_fx.soul(unmade[i].pos)
	enemy_bullets.clear_all(true)
	var gone: int = unmade.size()
	art_fx.column_at(h.core_position(), 0, 0.0)
	art_fx.embers(h.core_position(), 8)
	var order := 0
	for m in _art_targets():
		deal_damage(m, dmg * (0.45 if m.is_boss else 0.8), h.core_position(), 160.0, null, false, "magic")
		art_fx.column_at(m.global_position, 3 if m.is_boss else 2, 0.06 + 0.03 * order)
		order += 1
	heal(h.max_hearts - h.hearts, "SILVER FLAME")
	for c in party:
		if is_instance_valid(c):
			if c.downed:
				c.restore()
			c.hp = c.max_hp
			art_fx.embers(c.core_position(), 8)
	var hearts := mini(3, ceili(gone / 25.0))
	var inside := view_rect.grow(-40.0)
	for i in hearts:
		var at: Vector2 = unmade[int((i + 0.5) * gone / hearts)].pos.clamp(inside.position, inside.end)
		_drop(at, "heart")
		art_fx.column(at.x, at.y + 8.0, at.y - 60.0, 0, 0.2)
	shake(8.0)


func damage_player(from: Vector2, projectile := false) -> void:
	if mode != "field" or not hunter.is_vulnerable():
		return
	if not projectile and hunter.block_contact(from):
		return
	hunter.take_hit(from)
	hud.pulse_hearts()
	Ctx.audio.sfx("player_hit", 2.0)
	shake(12.0)
	fx.screen_flash(Color(1, 0.1, 0.1, 0.35))
	hitstop(0.1)
	for p in enemy_bullets.cancel_circle(hunter.core_position(), 110.0):
		fx.spark(p, Color(1, 0.4, 0.4), 1)


func _on_graze(pos: Vector2) -> void:
	hunter.on_graze(pos)
	Ctx.audio.sfx("graze", -16.0, randf_range(1.0, 1.3), 0.05)


func perfect_dodge(pos: Vector2) -> void:
	fx.text_pop(hunter.core_position() + Vector2(0, -40), "PERFECT", Color(0.7, 1.0, 1.0), 0.8)
	fx.shockwave(pos, 70.0, Color(0.7, 1.0, 1.0))
	slowmo(0.3, 0.3)
	Ctx.audio.sfx("graze", 0.0, 0.6)


func _on_monster_died(m: Node2D) -> void:
	kills += 1
	Ctx.save.data.stats.kills = int(Ctx.save.data.stats.kills) + 1
	var pos := m.global_position
	var book: Dictionary = Ctx.save.data.bestiary
	book[m.kind_id] = int(book.get(m.kind_id, 0)) + 1
	if m.is_boss:
		_warden_down(m)
		return
	hunter.bloodrush += (2 if hunter.cdef.primary.kind == "melee" else 1) * (2 if hunter.bloodlust_t > 0.0 else 1) + (1 if relic("wolf_necklace") else 0)
	check_bloodrush()
	if relic("asterion_horn"):
		_horn_burst.call_deferred(pos)
	Ctx.audio.sfx("elite_die" if m.elite else "enemy_die", -2.0 if m.elite else -9.0)
	fx.burst(pos, region_color, 34.0 if m.elite else 16.0)
	if m.elite:
		shake(8.0)
		slowmo(0.25, 0.3)
		for i in 3:
			_drop(pos, Db.material_id(region_i, 0))
		_drop(pos, Db.material_id(region_i, 1))
		_drop(pos, "heart")
		if randf() < 0.14:
			grant_relic(_minor_relic())
	else:
		if randf() < (0.11 if hunter.hearts <= 2 else 0.06) + (0.05 if relic("grave_salt") else 0.0):
			_drop(pos, "heart")
		if randf() < 0.3:
			_drop(pos, Db.material_id(region_i, 0))


func _warden_down(m: Node2D) -> void:
	var cleared: int = enemy_bullets.clear_all(true)
	emitters.clear()
	# Pending add telegraphs would otherwise hatch after the warden has fallen.
	marks.clear()
	_deferred.clear()
	for other in monsters.duplicate():
		if is_instance_valid(other) and other.alive and other != m:
			other.hit(99999.0, other.global_position)
	hud.hide_boss()
	boss = null
	var oath: bool = m.kind_id == "winter_apex"
	if oath:
		Ctx.audio.sfx("iron_clash", -3.0, 0.7)
	else:
		Ctx.audio.sfx("boss_die", 2.0)
		slowmo(0.2, 1.4)
		shake(16.0)
	hunter.gain_meter(minf(40.0, cleared * 0.2))
	var pos := m.global_position
	if not oath:
		for i in 5:
			get_tree().create_timer(0.15 * i, false).timeout.connect(_warden_burst.bind(pos))
	loot[Db.material_id(region_i, 2)] = int(loot.get(Db.material_id(region_i, 2), 0)) + 1
	loot[Db.material_id(region_i, 1)] = int(loot.get(Db.material_id(region_i, 1), 0)) + 2
	loot[Db.material_id(region_i, 0)] = int(loot.get(Db.material_id(region_i, 0), 0)) + 6
	Ctx.save.data.stats.wardens = int(Ctx.save.data.stats.wardens) + 1
	grant_relic.call_deferred(Db.relic_for_apex(m.kind_id))


func _warden_burst(pos: Vector2) -> void:
	fx.burst(pos + Vector2(randf_range(-50, 50), randf_range(-50, 50)), region_color, 50.0)
	shake(10.0)


func _drop(pos: Vector2, id: String) -> void:
	pickups.append({"pos": pos, "vel": Vector2.from_angle(randf_range(PI * 1.1, PI * 1.9)) * randf_range(80, 180), "id": id, "age": 0.0})


func heal(n: int, label: String) -> void:
	var over: int = maxi(0, hunter.hearts + n - hunter.max_hearts)
	hunter.hearts = mini(hunter.max_hearts, hunter.hearts + n)
	if over > 0:
		hunter.gain_meter(15.0 * over)
	hud.pulse_hearts()
	var cp: Vector2 = hunter.core_position()
	fx.burst(cp, Color(1, 0.3, 0.35), 22.0)
	Ctx.audio.sfx("heart_pickup" if Ctx.assets.has_sfx("heart_pickup") else "heal", -3.0)
	if label != "":
		fx.text_pop(cp + Vector2(0, -46), label, Color(1, 0.45, 0.45), 0.9)


func _step_pickups(delta: float) -> void:
	var i := pickups.size() - 1
	var ppos: Vector2 = hunter.core_position()
	while i >= 0:
		var p: Dictionary = pickups[i]
		p.age += delta
		if p.age < 0.5:
			p.vel *= 1.0 - minf(1.0, delta * 5.0)
		else:
			var to: Vector2 = ppos - p.pos
			p.vel = p.vel.lerp(to.normalized() * (420.0 + p.age * 400.0), clampf(delta * 6.0, 0.0, 1.0))
		p.pos += p.vel * delta
		if p.age > 0.5 and p.pos.distance_to(ppos) < 20.0 and not hunter.dead:
			if p.id == "heart":
				heal(1, "")
			else:
				loot[p.id] = int(loot.get(p.id, 0)) + 1
				Ctx.audio.sfx("material", -12.0, 1.0, 0.08)
				hud.loot_ping(p.id)
			pickups.remove_at(i)
		i -= 1
	_pickup_layer.queue_redraw()


func _draw_pickups() -> void:
	for p in pickups:
		var icon: Texture2D
		if p.id == "heart" and ResourceLoader.exists(HEART_EMBER):
			var strip: Texture2D = Ctx.assets.tex("gate/heart_ember.png")
			var fw: float = strip.get_width() / 4.0
			var fr := int(p.age * 8.0) % 4
			var hb := sin(p.age * 8.0) * 2.0
			_pickup_layer.draw_circle(p.pos, 13.0, Color(1, 0.2, 0.25, 0.22))
			_pickup_layer.draw_texture_rect_region(strip, Rect2(p.pos - Vector2(fw, fw + hb), Vector2(fw, fw) * 2.0), Rect2(fr * fw, 0, fw, strip.get_height()))
			continue
		if p.id == "heart":
			icon = Ctx.assets.icon("heart")
		else:
			icon = Ctx.assets.tex(Db.material_icon(p.id))
		var bob := sin(p.age * 8.0) * 2.0
		_pickup_layer.draw_circle(p.pos, 10.0, Color(region_color, 0.18))
		_pickup_layer.draw_texture_rect(icon, Rect2(p.pos - Vector2(8, 8 + bob), Vector2(16, 16)), false)


func _on_hunter_died() -> void:
	carted_t = 0.0
	Ctx.save.data.stats.carts = int(Ctx.save.data.stats.carts) + 1
	var lost := unbanked_count()
	loot.clear()
	Ctx.save.write()
	Ctx.audio.sfx("boss_die", -2.0, 0.6)
	slowmo(0.3, 0.8)
	hud.banner("FALLEN", "%d unbanked spoils lost. The watch-fire calls you back." % lost if lost > 0 else "The watch-fire calls you back.", 2.4)


func _respawn() -> void:
	var at_warden: bool = warden_checkpoint.has(region_i) and lock_state != ""
	var lock_region := region_i
	_clear_field()
	_unlock()
	hud.hide_boss()
	hunter.retry()
	hunter.suspended = false
	hunter.velocity = Vector2.ZERO
	if at_warden:
		_set_region(lock_region)
		var lock: Vector2 = Db.REGIONS[lock_region].lock
		hunter.position = _floor_near(Vector2((lock.x + lock.y) * 0.5 - 160.0, float(Db.REGIONS[lock_region].fire.y) - 40.0))
	else:
		hunter.position = Db.REGIONS[checkpoint_region].fire + Vector2(24, 0)
		_set_region(checkpoint_region)
	safe_pos = hunter.position
	Ctx.audio.play_music(region.music, 0.6)
	_spawn_party()
	# Close the arena behind the fade so the camera settles inside it at once instead of easing in on screen.
	if at_warden:
		var span: Vector2 = region.lock
		if hunter.position.x > span.x + 70.0 and hunter.position.x < span.y - 70.0:
			_begin_lock()
	camera_warp = true
	_follow_camera(0.0)
	camera.reset_smoothing()


func _floor_near(p: Vector2) -> Vector2:
	for dx in [0.0, 60.0, -60.0, 120.0, -120.0, 200.0, -200.0]:
		var from := Vector2(p.x + dx, p.y)
		var hit := _ray(from, Vector2(p.x + dx, p.y + 700.0))
		if not hit.is_empty() and hit.position.y > from.y + 2.0:
			return hit.position + Vector2(0, -2)
	return Db.REGIONS[region_i].fire


func _clear_field() -> void:
	for m in monsters.duplicate():
		if is_instance_valid(m):
			m.queue_free()
	monsters.clear()
	marks.clear()
	_deferred.clear()
	_form_owed.clear()
	pickups.clear()
	emitters.clear()
	if enemy_bullets:
		enemy_bullets.clear_all(false)
		player_shots.clear()
		fx.clear()
		art_fx.clear()
	boss = null


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func hitstop(time: float) -> void:
	if Engine.time_scale < 1.0:
		return
	Engine.time_scale = 0.05
	_time_gen += 1
	get_tree().create_timer(time, true, false, true).timeout.connect(_restore_time.bind(_time_gen))


func slowmo(scale_v: float, time: float) -> void:
	Engine.time_scale = scale_v
	_time_gen += 1
	get_tree().create_timer(time, true, false, true).timeout.connect(_restore_time.bind(_time_gen))


# Only the newest slowdown restores time, so an older, shorter timer cannot cut a later one short.
func _restore_time(gen: int) -> void:
	if gen == _time_gen:
		Engine.time_scale = 1.0


func telegraph_line(from: Vector2, angle: float, length: float, life: float, color: Color) -> void:
	fx.telegraph(from, from + Vector2.from_angle(angle) * length, life, color)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	for n in [module, connection, dusk, extension, field_extension, camp]:
		if n != null and not n.is_inside_tree():
			n.free()
