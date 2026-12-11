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
const Camp = preload("res://scenes/campaign/areas/outskirts_camp.tscn")

const WORLD_WIDTH := 3584.0
const DUSK_ORIGIN := Vector2(2304, 0)
const CAMP_GATE := Vector2(1040, 480)
const CAMP_ARRIVAL := Vector2(1120, 480)
const STEP_HEIGHT := 20.0
const CLASS_COLORS := {"knight": Color(0.55, 0.75, 1.0), "soldier": Color(1.0, 0.8, 0.45), "swordsman": Color(1.0, 0.4, 0.35),
	"armored_axeman": Color(1.0, 0.65, 0.3), "archer": Color(0.5, 1.0, 0.6), "wizard": Color(1.0, 0.55, 0.2), "priest": Color(1.0, 0.95, 0.6)}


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
var camp: Node2D
var camera: Camera2D
var hunter
var player: Core
var actors: Node2D
var enemy_bullets
var player_shots
var fx
var hud
var menus
var fires: Array = []
var monsters: Array = []
var emitters: Array = []
var pickups: Array = []
var marks: Array = []
var loot := {}
var boss = null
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
var wardens_left: Array = []
var warden_checkpoint := {}
var roam_t := 3.0
var checkpoint_region := 0
var safe_pos := Vector2.ZERO
var announced := {}
var walls: StaticBody2D
var camera_warp := true
var carted_t := 0.0
var kills := 0
var party: Array = []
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
var _mark_layer: Node2D
var _pickup_layer: Node2D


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
	enemy_bullets = BulletField.new()
	enemy_bullets.z_index = 20
	add_child(enemy_bullets)
	enemy_bullets.player_hit.connect(damage_player)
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
	_remove_world()
	camp = Camp.instantiate()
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
	inner_gate = Gate.new()
	camp.add_child(inner_gate)
	inner_gate.setup("inner", Vector2(-30, 480), -11, 4)
	_spawn_hunter(String(Ctx.save.data["class"]), CAMP_ARRIVAL)
	hunter.suspended = true
	mode = "title"
	Ctx.audio.play_music("title", 0.5)
	menus.show_title()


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
	for n in [module, connection, dusk, extension]:
		if n.get_parent() == self:
			remove_child(n)
	for f in fires:
		f.visible = false


func _spawn_hunter(cid: String, at: Vector2) -> void:
	if hunter != null:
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


func play_prologue(then: Callable) -> void:
	var back: String = mode
	mode = "cinematic"
	var c := Cinematic.new()
	c.play(self, func():
		_remove_world()
		if camp.get_parent() == null:
			add_child(camp)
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
		for v in camp.villagers:
			v.visible = true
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
	var at: Vector2 = hunter.position
	_spawn_hunter(cid, at)
	hunter.suspended = false
	fx.burst(hunter.core_position(), class_color(), 40.0)
	Ctx.audio.sfx("power_up", -6.0)


func enter_camp(first := false) -> void:
	_despawn_party()
	hud.clear_talk()
	hud.banner_t = hud.banner_life
	_clear_field()
	_unlock()
	_bank()
	_remove_world()
	if camp.get_parent() == null:
		add_child(camp)
	camp.reset_visit()
	mode = "camp"
	hunter.retry()
	hunter.potions = hunter.max_potions
	hunter.position = CAMP_ARRIVAL if not first else Vector2(1250, 480)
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


func _warm(i: int) -> void:
	if _warmed.has(i):
		return
	_warmed[i] = true
	var r: Dictionary = Db.REGIONS[i]
	var ids: Array = r.commons + r.elites
	for w in r.wardens:
		ids.append(w)
	for id in ids:
		var def: Dictionary = Db.APEX[id] if Db.APEX.has(id) else Db.MONSTERS[id]
		var actor: Dictionary = Ctx.assets.actor(def.actor)
		for anim in actor.anims.values():
			Ctx.assets.tex(anim.path)


func band() -> Array:
	var out: Array = []
	var slots: int = Db.band_slots(Ctx.save.data.cleared.size())
	for id in Ctx.save.data.get("band", []):
		if Db.COMPANIONS.has(id) and companion_unlocked(id) and out.size() < slots and not out.has(id):
			out.append(id)
	return out


func companion_unlocked(id: String) -> bool:
	var beat: int = Db.join_beat(String(Ctx.save.data["class"]), id)
	return beat >= 0 and Ctx.save.data.cleared.size() >= beat


# Drops anyone who can't walk with this hunter (their own class) and fills open slots with whoever joined newest.
func fit_band() -> void:
	var list: Array = band()
	var slots: int = Db.band_slots(Ctx.save.data.cleared.size())
	var order: Array = Db.band_order(String(Ctx.save.data["class"]))
	order.reverse()
	for id in order:
		if list.size() >= slots:
			break
		if companion_unlocked(id) and not list.has(id) and not Ctx.save.data.get("dismissed", []).has(id):
			list.append(id)
	Ctx.save.data.band = list


func _spawn_party() -> void:
	_despawn_party()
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
	if camp.get_parent() == self:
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
		Ctx.save.data.stats.best_depth = maxi(int(Ctx.save.data.stats.best_depth), i)
	_warm(i)
	if i + 1 < Db.REGIONS.size():
		_warm.call_deferred(i + 1)
	region_i = i
	region = Db.REGIONS[i]
	region_color = region.color
	bullet_colors = region.bullets
	frostbound = region.get("frostbound", false)
	tier = i
	density = 0.62 + 0.07 * i
	enemy_bullets.speed_mult = 0.82 + 0.03 * i
	cooldown_mult = 1.0 - 0.03 * i
	if lock_state == "warden" and boss != null:
		return
	Ctx.audio.play_music(region.music, 1.5)
	if not announced.has(i):
		announced[i] = true
		hud.banner(region.name, region.intro, 4.5)


func region_title() -> String:
	if mode == "camp":
		return "CASTLE REFUGE"
	return "%s  ·  %s" % [region.name.to_upper(), region.epithet.to_upper()]


func _region_at(x: float) -> int:
	for i in Db.REGIONS.size():
		var span: Vector2 = Db.REGIONS[i].span
		if x < span.y:
			return i
	return Db.REGIONS.size() - 1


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
	if mode == "field" and lock_state == "":
		var f := _near_fire()
		if f >= 0:
			return "[E] REST AT THE WATCH-FIRE"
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
		var npc = camp.nearest_villager(hunter)
		if npc != null:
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
	var paused := get_tree().paused
	if not paused and not menus.is_open():
		_tick_gates(delta)
	if mode == "camp":
		camp.update_player(hunter)
		return
	if mode != "field" or paused:
		return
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
		if Ctx.save.fire_lit(i) and x > fires[i].position.x and i > checkpoint_region and lock_state == "":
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
		_roam(delta)
	else:
		_run_lock(delta)


func _fall_limit(x: float) -> float:
	if x >= WORLD_WIDTH:
		return extension.fall_limit_at(x)
	return Module.CANVAS.y + 48.0


func _fell() -> void:
	var was_vulnerable: bool = hunter.is_vulnerable()
	hunter.invulnerable = 0.0
	hunter.step_t = 0.0
	if was_vulnerable or hunter.hearts > 0:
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
		bounds = Rect2(0, -40, 2200, 580)
		target_y = hunter.position.y - 90.0
		target_zoom = CAMP_ZOOM
	elif x >= WORLD_WIDTH:
		bounds = extension.camera_bounds_at(x)
		var entry: float = WORLD_WIDTH + extension.REGIONS[0].offset.x
		var exit: float = WORLD_WIDTH + extension.REGIONS[2].offset.x
		target_zoom += 0.25 * smoothstep(WORLD_WIDTH, entry, x) * (1.0 - smoothstep(exit - extension.CONNECTOR_WIDTH, exit, x))
		if region.has("zoom"):
			target_zoom = minf(target_zoom, region.zoom)
		target_y = hunter.position.y - 84.0 / target_zoom
	if lock_state != "":
		bounds.position.x = lock_rect.position.x
		bounds.size.x = lock_rect.size.x
	if intro_t > 0.0 and is_instance_valid(boss):
		intro_t -= delta
		target_zoom = 1.9
		x = boss.global_position.x
		target_y = boss.global_position.y - 30.0
		hunter.velocity.x *= 0.5
	var snap: bool = camera.position.distance_to(hunter.position) > 760 or camera_warp
	camera_warp = false
	var blend := 1.0 if snap else 1.0 - exp(-delta * 8.0)
	camera.zoom = camera.zoom.lerp(Vector2.ONE * target_zoom, blend)
	var half_view := Vector2(480, 270) / camera.zoom
	var lead := clampf(hunter.velocity.x * 0.18, -44, 44) / camera.zoom.x
	var center := Vector2(x + lead, target_y)
	var next := camera.position.lerp(center, blend)
	if not snap:
		next.y = lerpf(camera.position.y, center.y, 1.0 - exp(-delta * 3.5))
	if bounds.size.x < half_view.x * 2.0:
		next.x = bounds.get_center().x
	else:
		next.x = clampf(next.x, bounds.position.x + half_view.x, bounds.end.x - half_view.x)
	next.y = clampf(next.y, bounds.position.y + half_view.y, maxf(bounds.position.y + half_view.y, bounds.end.y - half_view.y))
	camera.position = next
	view_rect = Rect2(next - half_view, half_view * 2.0)
	_shake = maxf(0.0, _shake - delta * 30.0)
	var amount: float = _shake * float(Ctx.save.data.settings.shake)
	camera.offset = Vector2(randf_range(-amount, amount), randf_range(-amount, amount)) if amount > 0.1 else Vector2.ZERO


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
	wardens_left = region.wardens.duplicate()
	if warden_checkpoint.has(region_i):
		_begin_wardens()
		return
	lock_state = "waves"
	wave = 0
	_start_wave()
	Ctx.audio.sfx("boss_warn", -4.0, 1.3)
	hud.callout("THE ONSLAUGHT BEGINS", region_color.lerp(Color.WHITE, 0.3))
	party_bark("lock")
	for c in party:
		if is_instance_valid(c) and not lock_rect.grow(-20.0).has_point(c.global_position):
			c._regroup(hunter)
	shake(6.0)


func _unlock() -> void:
	for c in walls.get_children():
		c.queue_free()
	lock_state = ""
	boss = null


func _start_wave() -> void:
	hunter.oath_ready = relic("oath_plate")
	wave_spawned = 0
	wave_budget = 8 + wave * 3 + region_i + 2 * party.size()
	wave_gap = 0.0
	spawn_t = 0.6


func _run_lock(delta: float) -> void:
	if lock_state == "waves":
		if wave_gap > 0.0:
			wave_gap -= delta
			if wave_gap <= 0.0:
				_start_wave()
			return
		spawn_t -= delta
		var cap := 7 + region_i
		if spawn_t <= 0.0 and wave_spawned < wave_budget and _alive_count() < cap:
			spawn_t = maxf(0.55, 1.5 - region_i * 0.1 - wave * 0.1)
			var n := mini(randi_range(2, 4), wave_budget - wave_spawned)
			var last_wave := wave == int(region.waves) - 1
			for k in n:
				var kind: String = region.commons.pick_random()
				var elite := false
				if last_wave and wave_spawned + k == wave_budget / 2:
					kind = region.elites.pick_random()
					elite = true
				_queue_spawn(kind, elite)
			wave_spawned += n
		if wave_spawned >= wave_budget and _alive_count() == 0 and marks.is_empty():
			wave += 1
			if wave >= int(region.waves):
				_begin_wardens()
			else:
				wave_gap = 1.8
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
			if spawn_t <= 0.0 and _alive_count() < 3 + region_i / 2:
				spawn_t = maxf(3.0, 6.0 - region_i * 0.4)
				_queue_spawn(region.commons.pick_random(), false)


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


func _region_cleared() -> void:
	var first: bool = not Ctx.save.is_cleared(region_i)
	Ctx.save.mark_cleared(region_i)
	fit_band()
	warden_checkpoint.erase(region_i)
	_unlock()
	hud.hide_boss()
	_bank()
	if region_i + 1 < fires.size():
		fires[region_i + 1].kindle()
	Ctx.audio.play_music(region.music, 2.0)
	if region_i == Db.REGIONS.size() - 1:
		hud.banner("THE FRONTIER SLEEPS", "The wood stops burning. For one night, nothing walks on the Refuge walls.", 6.0)
		Ctx.audio.play_music("victory", 1.0)
		if first:
			get_tree().create_timer(5.0).timeout.connect(play_epilogue)
	else:
		hud.banner("WARDEN SLAIN", "Spoils banked. The watch-fire in %s is lit." % Db.REGIONS[region_i + 1].name, 4.0)
		party_bark("clear")
		if first:
			var ch: Dictionary = Db.CHRONICLE[region_i]
			get_tree().create_timer(4.5).timeout.connect(menus.show_story.bind(ch.title, Db.chronicle_body(region_i, String(Ctx.save.data["class"])), false))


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
	roam_t = maxf(1.3, 3.2 - region_i * 0.2) * (1.8 if cleared else 1.0)
	if _alive_count() >= 4 + region_i / 2:
		return
	for k in randi_range(1, 2):
		_queue_spawn(region.commons.pick_random(), false)


func _queue_spawn(kind: String, elite: bool) -> void:
	var def: Dictionary = Db.MONSTERS[kind]
	var ground: bool = String(def.get("arch", "")) in Monster.GROUND_ARCHS
	var pos := Vector2.INF
	var area := lock_rect if lock_state != "" else view_rect
	var left := maxf(area.position.x, view_rect.position.x) + 40.0
	var right := minf(area.end.x, view_rect.end.x) - 40.0
	for attempt in 8:
		var x := randf_range(left, right)
		if absf(x - hunter.position.x) < 150.0:
			continue
		var hy: float = hunter.position.y
		if ground:
			var hit := _ray(Vector2(x, maxf(view_rect.position.y, hy - 130.0)), Vector2(x, minf(view_rect.end.y + 40.0, hy + 110.0)))
			if not hit.is_empty():
				pos = hit.position + Vector2(0, -28.0)
				break
		else:
			var top := view_rect.position.y + 40.0
			var p := Vector2(x, clampf(hy - randf_range(80.0, 220.0), top, view_rect.end.y - 120.0))
			if _in_rock(p):
				continue
			pos = p
			break
	if pos == Vector2.INF:
		return
	marks.append({"kind": kind, "pos": pos, "elite": elite, "t": 0.0, "delay": 1.0 if elite else 0.75})


func warden_drop_point() -> Vector2:
	var hy: float = hunter.position.y
	var side := -1.0 if hunter.position.x > lock_rect.get_center().x else 1.0
	for dx in [220.0, 300.0, 140.0, 380.0]:
		var x: float = clampf(hunter.position.x + side * dx, lock_rect.position.x + 70.0, lock_rect.end.x - 70.0)
		var from := Vector2(x, maxf(hy - 220.0, lock_rect.position.y + 30.0))
		var hit := _ray(from, Vector2(x, hy + 160.0))
		if not hit.is_empty() and hit.position.y > from.y + 2.0 and hit.position.y > lock_rect.position.y + 60.0:
			return Vector2(x, hit.position.y - 240.0)
	return Vector2(lock_rect.get_center().x, hy - 240.0)


func respawn_stranded(kind: String, elite: bool) -> void:
	_queue_spawn(kind, elite)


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
			_create_monster(m.kind, m.pos, m.elite)
		i -= 1
	_mark_layer.queue_redraw()


func _draw_marks() -> void:
	if lock_state != "":
		var t := Time.get_ticks_msec() / 1000.0
		for side in [lock_rect.position.x, lock_rect.end.x]:
			var inward: float = 1.0 if side == lock_rect.position.x else -1.0
			var top: float = view_rect.position.y - 20.0
			var bot: float = view_rect.end.y + 20.0
			for k in 6:
				var w: float = 3.0 + k * 5.0
				_mark_layer.draw_rect(Rect2(side if inward > 0 else side - w, top, w, bot - top), Color(region_color, 0.10 - k * 0.014))
			_mark_layer.draw_line(Vector2(side, top), Vector2(side, bot), Color(region_color.lerp(Color.WHITE, 0.5), 0.55 + 0.25 * sin(t * 5.0)), 2.0)
			for e in 14:
				var ph: float = fposmod(t * (0.25 + 0.04 * (e % 5)) + e * 0.137, 1.0)
				var ey: float = lerpf(bot, top, ph)
				var ex: float = side + inward * (4.0 + 10.0 * absf(sin(e * 1.7 + t)))
				_mark_layer.draw_circle(Vector2(ex, ey), 1.6, Color(region_color.lerp(Color.WHITE, 0.6), 0.8 * (1.0 - ph)))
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
		_queue_spawn(kind, false)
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
	if on.size() < Db.relic_slots(Ctx.save.data.cleared.size()):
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
	if lock_state == "" and monsters.size() > 40:
		return
	var kind: String = region.commons.pick_random()
	var m := _create_monster(kind, pos + Vector2(randf_range(-20, 20), 0), false)
	if m != null:
		m.state_t = m.spawn_time * 0.6


func deal_damage(m: Node2D, dmg: float, from: Vector2, knock: float, src: Node2D = null) -> void:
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
	m.hit(dmg, from, knock)
	if src == null:
		hunter.gain_meter(dmg * 0.012)
		m.add_threat(null, dmg)
	else:
		m.add_threat(src, dmg * (TANK_THREAT if src.role == "tank" else 1.0))


func heal_threat(healer: Node2D, amount: float) -> void:
	for m in monsters:
		if is_instance_valid(m) and m.alive and m.global_position.distance_to(healer.global_position) < 420.0:
			m.add_threat(healer, amount)


func _on_strike(rect: Rect2, _damage: int, _knock: float) -> void:
	if mode != "field":
		return
	var stage: int = clampi(hunter.combo_stage, 1, 3)
	var dmg: float = float(hunter.cdef.primary.damage[stage - 1]) * hunter.weapon_mult
	if hunter.counter_time > 0.0:
		dmg *= 1.8
		hunter.counter_time = 0.0
	var hit := Rect2(hunter.position + rect.position, rect.size)
	var any := false
	for m in monsters.duplicate():
		if is_instance_valid(m) and m.alive and m.targetable:
			var mr := Rect2(m.global_position - Vector2(m.radius, m.radius), Vector2(m.radius, m.radius) * 2.0)
			if hit.intersects(mr):
				deal_damage(m, dmg, hunter.core_position(), 220.0 if stage == 3 else 90.0)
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
	Ctx.audio.sfx("slash%d" % stage, -8.0, randf_range(0.95, 1.1))
	if any:
		Ctx.audio.sfx("hit%d" % randi_range(1, 3), -8.0)
		hitstop(0.035 if stage < 3 else 0.06)


func strike_circle(center: Vector2, r: float, dmg: float, _src) -> void:
	for m in monsters.duplicate():
		if is_instance_valid(m) and m.alive and m.targetable and m.global_position.distance_to(center) <= r + m.radius:
			deal_damage(m, dmg, center, 160.0)


func hunters_art(h, dmg: float) -> void:
	var col := class_color()
	var cp: Vector2 = h.core_position()
	emitters = emitters.filter(func(e): return e.owner != null and is_instance_valid(e.owner) and e.owner.is_boss)
	fx.screen_flash(Color(col, 0.35))
	slowmo(0.5, 0.35)
	match h.class_id:
		"knight":
			_art_line(h, dmg)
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
				deal_damage(m, dmg * (0.6 if m.is_boss else 1.0), cp, 300.0)
	fx.shockwave(cp, 240.0, col)
	Ctx.audio.sfx("burst", 0.0)
	hud.callout("HUNTER'S ART  ·  %s" % String(Db.ARTS.get(h.class_id, {"name": "ART"}).name).to_upper(), col)


func _art_targets() -> Array:
	return monsters.filter(func(m): return is_instance_valid(m) and m.alive and m.targetable and view_rect.grow(40.0).has_point(m.global_position))


func _later(t: float, f: Callable) -> void:
	get_tree().create_timer(t, false).timeout.connect(f)


func _art_line(h, dmg: float) -> void:
	var steel := Color(0.7, 0.82, 1.0)
	var absorbed := [0]
	h.invulnerable = maxf(h.invulnerable, 2.3)
	h.guarding = false
	Ctx.audio.sfx("block", 0.0, 0.6)
	for k in 32:
		_later(0.05 * k, func():
			if mode != "field":
				return
			var c: Vector2 = h.core_position()
			var fwd := 0.0 if h.facing > 0 else PI
			var gone: Array = enemy_bullets.cancel_arc(c + Vector2(h.facing * 16.0, 0), fwd, 150.0, 220.0)
			gone.append_array(enemy_bullets.cancel_circle(c, 56.0, true))
			for p in gone:
				fx.spark(p, steel, 2)
			absorbed[0] += gone.size()
			if not gone.is_empty():
				Ctx.audio.sfx("deflect", -12.0, randf_range(0.8, 1.0))
			if k % 4 == 0:
				fx.slash(c + Vector2(h.facing * 20.0, 0), fwd, 90.0, 200.0, steel, false))
	_later(1.65, func():
		if mode != "field":
			return
		var mult := 1.0 + minf(1.0, absorbed[0] * 0.015)
		hud.callout("BREAKER CHARGE  ·  %d BULLETS HELD" % absorbed[0], steel)
		Ctx.audio.sfx("block", 2.0, 0.5)
		var struck := {}
		for step in 7:
			_later(0.035 * step, func():
				if mode != "field":
					return
				var travel := Vector2(h.facing * 44.0, 0)
				var col = h.move_and_collide(travel, true)
				if col:
					travel = col.get_travel()
				h.global_position += travel
				var c: Vector2 = h.core_position()
				_afterimage(h, h.global_position, steel)
				for p in enemy_bullets.cancel_circle(c + Vector2(h.facing * 24.0, 0), 80.0, true):
					fx.spark(p, steel, 1)
				for m in _art_targets():
					if struck.has(m.get_instance_id()):
						continue
					if m.global_position.distance_to(c + Vector2(h.facing * 30.0, 0)) < 80.0 + m.radius:
						struck[m.get_instance_id()] = true
						deal_damage(m, dmg * mult * (0.5 if m.is_boss else 1.1), c - Vector2(h.facing * 40.0, 0), 520.0)
						m.stun(1.6)
						fx.burst(m.global_position, steel, 30.0)
				if step == 6:
					fx.shockwave(c + Vector2(h.facing * 40.0, 0), 160.0, steel)
					shake(14.0)
					hitstop(0.08)
					Ctx.audio.sfx("explosion", -2.0, 0.8)))


func _art_pikes(h, dmg: float) -> void:
	var vr := view_rect
	for i in 24:
		_later(0.05 * i, func():
			if mode != "field":
				return
			var x := randf_range(vr.position.x + 30.0, vr.end.x - 30.0)
			player_shots.spawn(Vector2(x, vr.position.y - 20.0), PI * 0.5 + randf_range(-0.12, 0.12), 1150.0, dmg * 0.42, "arrow", Color(1.0, 0.85, 0.45), 4, 0.0, 12.0, true).life = 1.2)
	_later(1.3, func():
		if mode == "field":
			for m in _art_targets():
				m.stun(1.0))
	shake(6.0)


func _art_cuts(h, dmg: float) -> void:
	var targets := _art_targets()
	targets.sort_custom(func(a, b): return a.global_position.distance_to(h.global_position) < b.global_position.distance_to(h.global_position))
	targets = targets.slice(0, 8)
	h.invulnerable = maxf(h.invulnerable, 0.12 * targets.size() + 0.8)
	var col := class_color()
	var prev: Vector2 = h.core_position()
	for i in targets.size():
		var m = targets[i]
		var from := prev
		prev = m.global_position
		_later(0.11 * i, func():
			if mode != "field" or not is_instance_valid(m) or not m.alive:
				return
			fx.slash_line(from, m.global_position, col)
			_afterimage(h, m.global_position, col)
			fx.slash(m.global_position, randf() * TAU, 60.0, 160.0, col, true)
			for c in (3 if m.is_boss else 1):
				deal_damage(m, dmg * 0.8, from, 120.0)
			for p in enemy_bullets.cancel_circle(m.global_position, 90.0):
				fx.spark(p, col, 1)
			Ctx.audio.sfx("slash3" if i % 2 else "slash1", -4.0, 1.0 + i * 0.06))
	_later(0.11 * targets.size() + 0.1, func():
		if mode == "field":
			enemy_bullets.clear_all(true)
			fx.slash_line(prev, h.core_position(), col))


func _afterimage(h, at: Vector2, col: Color) -> void:
	var g := Sprite2D.new()
	g.texture = h.sprite.texture
	g.flip_h = h.sprite.flip_h
	g.scale = h.sprite.scale
	g.global_position = at + (h.sprite.global_position - h.global_position)
	g.modulate = Color(col, 0.75)
	g.z_index = 20
	fx.add_child(g)
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.3)
	tw.tween_callback(g.queue_free)


func _art_oak(h, dmg: float) -> void:
	enemy_bullets.clear_all(true)
	var base: Vector2 = h.global_position
	for m in _art_targets():
		if m.is_boss:
			deal_damage(m, dmg * 0.9, base, 0.0)
			m.hit_stun = 1.2
		elif m.ground:
			deal_damage(m, dmg * 1.1, base, 0.0)
			m.vel.y = -560.0
			m.vel.x = signf(m.global_position.x - base.x) * 160.0
			m.stun(2.2)
		else:
			deal_damage(m, dmg * 0.75, base, 200.0)
			m.stun(1.2)
	for i in 6:
		_later(0.06 * i, func():
			if mode == "field":
				fx.shockwave(base, 120.0 + i * 110.0, Color(0.95, 0.7, 0.4)))
	shake(22.0)
	hitstop(0.12)
	Ctx.audio.sfx("explosion", 0.0, 0.7)


func _art_starfall(h, dmg: float) -> void:
	enemy_bullets.clear_all(true)
	for wave in 3:
		_later(0.25 * wave, func():
			if mode != "field":
				return
			var origin: Vector2 = h.core_position() + Vector2(0, -40)
			for m in _art_targets():
				var n := 2 if m.elite or m.is_boss else 1
				for k in n:
					var ang: float = (m.global_position - origin).angle() + randf_range(-0.5, 0.5)
					player_shots.spawn(origin, ang, 760.0, dmg * (0.32 if not m.is_boss else 0.2), "arrow", Color(0.75, 1.0, 0.85), 0, 14.0, 9.0, true)
			Ctx.audio.sfx("bow2", -4.0, 1.2 + wave * 0.1))


func _art_nova(h, dmg: float) -> void:
	var taken: Array = enemy_bullets.take_in_circle(view_rect.get_center(), view_rect.size.length())
	var ember := Color(1.0, 0.55, 0.2)
	var per: float = clampf(dmg * 4.0 / maxf(1.0, taken.size()), dmg * 0.05, dmg * 0.4)
	for i in taken.size():
		var b = taken[i]
		if i < 140:
			player_shots.spawn(b.pos, randf() * TAU, 260.0, per, "fire", ember, 0, 12.0, 7.0, false).life = 2.6
		else:
			fx.spark(b.pos, ember, 1)
	for m in _art_targets():
		deal_damage(m, dmg * (0.25 if m.is_boss else 0.4), h.core_position(), 200.0)
	shake(10.0)
	Ctx.audio.sfx("explosion", -4.0, 1.2)


func _art_silver(h, dmg: float) -> void:
	var gone: int = enemy_bullets.clear_all(true)
	var silver := Color(0.9, 0.95, 1.0)
	for m in _art_targets():
		deal_damage(m, dmg * (0.45 if m.is_boss else 0.8), h.core_position(), 160.0)
		fx.burst(m.global_position, silver, 28.0)
	heal(h.max_hearts, "SILVER FLAME")
	for c in party:
		if is_instance_valid(c):
			if c.downed:
				c.restore()
			c.hp = c.max_hp
			fx.burst(c.core_position(), silver, 30.0)
	for i in mini(3, gone / 25):
		_drop(h.global_position + Vector2(randf_range(-120, 120), -60), "heart")
	shake(8.0)


func damage_player(from: Vector2) -> void:
	if mode != "field" or not hunter.is_vulnerable():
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
	for other in monsters.duplicate():
		if is_instance_valid(other) and other.alive and other != m:
			other.hit(99999.0, other.global_position)
	hud.hide_boss()
	boss = null
	Ctx.audio.sfx("boss_die", 2.0)
	slowmo(0.2, 1.4)
	shake(16.0)
	hunter.gain_meter(minf(40.0, cleared * 0.2))
	var pos := m.global_position
	for i in 5:
		get_tree().create_timer(0.15 * i).timeout.connect(_warden_burst.bind(pos))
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
			icon = Ctx.assets.icon(["gem_green", "gem_red", "crown"][int(String(p.id).split(":")[1])])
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
	camera_warp = true
	_follow_camera(0.0)
	camera.reset_smoothing()
	Ctx.audio.play_music(region.music, 0.6)
	_spawn_party()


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
	pickups.clear()
	emitters.clear()
	if enemy_bullets:
		enemy_bullets.clear_all(false)
		player_shots.clear()
		fx.clear()
	boss = null


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func hitstop(time: float) -> void:
	if Engine.time_scale < 1.0:
		return
	Engine.time_scale = 0.05
	get_tree().create_timer(time, true, false, true).timeout.connect(_restore_time)


func slowmo(scale_v: float, time: float) -> void:
	Engine.time_scale = scale_v
	get_tree().create_timer(time, true, false, true).timeout.connect(_restore_time)


func _restore_time() -> void:
	Engine.time_scale = 1.0


func telegraph_line(from: Vector2, angle: float, length: float, life: float, color: Color) -> void:
	fx.telegraph(from, from + Vector2.from_angle(angle) * length, life, color)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	for n in [module, connection, dusk, extension, camp]:
		if n != null and not n.is_inside_tree():
			n.free()
