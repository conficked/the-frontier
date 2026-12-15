extends Node2D

const Ctx = preload("res://campaign/onslaught/ctx.gd")
const PEOPLE = preload("res://campaign/onslaught/refuge_lines.gd").PEOPLE
const HOUSES = preload("res://assets/vendor-runtime/frontier-bundle/SSW_VP2_v1.01/_PNG/VP2_Main.png")
const RETURNS := ["carpenter", "fishwife", "herbalist", "lamplighter", "gravedigger", "veteran", "peddler", "storyteller"]
const WIDTH := 4360
const YARD := {"scout": 490, "quartermaster": 890, "woodcutter": 1280, "watch": 1510, "healer": 3050}
const STATIONS := {
	"blacksmith": 1840, "baker": 2420, "dog": 2240, "scribe": 2730, "bard": 3380,
	"carpenter": 1650, "fishwife": 2360, "herbalist": 3170, "lamplighter": 3780,
	"gravedigger": 4220, "veteran": 1100, "peddler": 3250, "storyteller": 3670,
}
const ROUTES := {
	"carpenter": [1650, 1705, 1795],
	"baker": [2420, 2290, 2500], "fishwife": [2360, 2460, 2335],
	"dog": [2240, 2380, 2280, 2110],
	"storyteller": [3670, 3665, 3455],
	"peddler": [3250, 3320, 3205],
	"lamplighter": [3780, 3070, 2270, 3070], "gravedigger": [4220, 4130, 4250],
	"veteran": [1100, 745, 1140],
}
const EVENING := {
	"dog": [2280, 2400, 2480], "baker": [2440, 2380, 2520],
	"fishwife": [2400, 2335, 2460], "carpenter": [1780, 1710, 1640],
	"veteran": [1350, 1590, 1220], "peddler": [3300, 3610, 3390],
	"storyteller": [3450, 3665, 3590],
	"lamplighter": [4130, 3780, 3400, 3070, 2640, 2270, 2190, 1590, 1180, 755, 360],
}
const PAIRS := [["baker","fishwife"], ["peddler","storyteller"], ["veteran","carpenter"], ["dog","baker"]]
const BOARD := 2840.0
const SHRINE := 3910.0
const INDOOR := 4800
const DOORS := {"forge": 2120, "watchroom": 2580, "infirmary": 2990, "lodge": 3510, "chapel": 4030}
const Db = preload("res://campaign/onslaught/db.gd")
const Actor = preload("res://campaign/onslaught/actor_sprite.gd")
const HEROES := {"scout":"fenn", "watch":"harl", "quartermaster":"kestra", "woodcutter":"ossa", "healer":"iren"}
const POSTS := {"corwin": 285, "maelis": 2720}
const HOMES := {"blacksmith":"forge", "scribe":"watchroom", "herbalist":"infirmary", "bard":"lodge"}
# Sign, interaction point, resident's work station and walking distance.
const ROOMS := {
	"forge": ["Brannoc's Smithy", 697, 447, -115],
	"watchroom": ["Hall of Records", 395, 568, 112],
	"infirmary": ["Infirmary", 777, 494, 117],
	"lodge": ["Hearth Lodge", 294, 581, 125],
	"chapel": ["Chapel", 743],
	"cellar": ["Lodge Cellar", 680],
	"quarters": ["Watch Quarters", 443],
}
var heroes := {}
var roster: Sprite2D
const STAIRS := {"lodge":"cellar", "watchroom":"quarters"}
const PARENT := {"cellar":"lodge", "quarters":"watchroom"}
const Drill = preload("res://campaign/onslaught/refuge_drill.gd")
var room := ""
var interior := preload("res://campaign/onslaught/refuge_room.gd").new()
var host: Sprite2D
var stair_sign: Label
var door_signs := {}
var drill := Drill.new()
var original := {}
var routes := {}
var crossing := false
var pairs := {}
var chatter := Label.new()
var exchange := []
var reply_at := 0.0
const CHAT := {
	"veteran": ["How’s that west gate?", "Holds better than my knees."],
	"baker": ["Two loaves for a trout?", "Three. I walked the whole ford."],
	"peddler": ["A ribbon for a story?", "Only if it’s the blue one."],
	"dog": ["Woof!", "Yes, Pim. I saved the crust."],
}
const FLOOR_Y := 480.0
const GOLD := Color("#ffda8d")

var world
var folk := {}
var changes := []
var lamps := []
var clock := 0.0
var pet_t := 0.0
var song := AudioStreamPlayer.new()
var night := 0.0
var _strike := -1
var _speaker := ""


func setup(w) -> void:
	world = w
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	_wall()
	_house(Rect2(6, 24, 564, 200), 2500)
	_house(Rect2(908, 261, 242, 155), 3900)
	for row in [["shrine", SHRINE], ["grindstone", 1790], ["crates_sacks", 2040],
			["well", 2480], ["writ_board", BOARD], ["bench", 3650], ["hay_cart", 3210]]:
		_prop(row[0], row[1])
	for row in [["broken_wheel", 1650, 0], ["laundry_line", 1650, 0], ["market_stall", 2340, 1],
			["chicken_coop", 3120, 2], ["memorial_stone", 4250, 4],
			["market_stall", 3260, 6], ["bench", 3790, 7]]:
		changes.append([_prop(row[0], row[1]), row[2], row[0] == "broken_wheel"])
	for x in [360, 755, 1180, 1590, 2190, 2270, 2640, 3070, 3400, 3780, 4130]:
		lamps.append(_prop("street_lamp", x))
	for id in STATIONS:
		var person := _sprite("actors/villagers/v_" + id, STATIONS[id], 1)
		person.name = id
		var gait := ShaderMaterial.new()
		gait.shader = preload("res://campaign/onslaught/refuge_walk.gdshader")
		person.material = gait
		folk[id] = person
		routes[id] = {"stop":0, "wait":float(STATIONS[id] % 7) * 0.42, "phase":0.0}
	for key in ["RefugeSmithy", "RefugeTavern", "TavernFirewood", "ScoutStall", "QuartermasterStall"]:
		var building = world.camp.get_node(key)
		original[building] = building.position
	for v in world.camp.villagers:
		original[v] = v.position
	chatter.add_theme_font_size_override("font_size", 10)
	chatter.add_theme_color_override("font_color", GOLD)
	chatter.add_theme_constant_override("outline_size", 4)
	chatter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chatter.z_index = 8
	chatter.size.x = 260
	chatter.hide()
	add_child(chatter)
	for id in DOORS:
		var sign := _sign(ROOMS[id][0], DOORS[id], 364)
		door_signs[id] = sign
	stair_sign = _sign("", INDOOR + 801, 355)
	add_child(drill)
	drill.setup(self)
	for v in world.camp.villagers:
		heroes[HEROES[v.identity.anchor]] = v
	for id in POSTS:
		var actor := Actor.new()
		add_child(actor)
		actor.setup(Db.COMPANIONS[id].actor, 2.0)
		actor.position = Vector2(POSTS[id], FLOOR_Y - actor._shadow_y)
		heroes[id] = actor
	roster = _prop("writ_board", YARD.watch)
	add_child(interior)
	interior.position = Vector2(INDOOR, FLOOR_Y)
	interior.scale = Vector2.ONE * 3
	interior.z_index = -16
	interior.hide()
	for rect in [Rect2(INDOOR, 480, 960, 80), Rect2(INDOOR, -80, 64, 640), Rect2(INDOOR + 896, -80, 64, 640), Rect2(INDOOR, -100, 960, 30)]:
		world.camp.body(rect, self)
	song.stream = preload("res://assets/onslaught/sfx/hearth_song.wav")
	add_child(song)


func _sign(title: String, x: int, y: int) -> Label:
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_color", GOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size.x = 200
	label.position = Vector2(x - 100, y)
	label.z_index = 5
	label.hide()
	add_child(label)
	return label


func _wall() -> void:
	var stone := preload("res://assets/onslaught/gate/gate_inner_back.png")
	var wall := Node2D.new()
	wall.z_index = -26
	wall.modulate = Color(0.73, 0.81, 1, 0.83)
	add_child(wall)
	for x in range(0, WIDTH, 32):
		for y in [0, 1]:
			var block := Sprite2D.new()
			block.texture = stone
			block.region_enabled = true
			block.region_rect = Rect2(0, 91 if y == 0 else 131, 32, 130)
			block.centered = false
			if x % 192 != 0 or y == 1:
				var patch := Sprite2D.new()
				patch.texture = stone
				patch.region_enabled = true
				patch.region_rect = Rect2(0, 184, 32, 43)
				patch.centered = false
				patch.position.y = 42 if y == 0 else 2
				block.add_child(patch)
			block.position = Vector2(x, 221 + y * 130)
			wall.add_child(block)
	for x in [295, 1010, 1610, 2280, 3100, 3800, 4250]:
		var tower := Sprite2D.new()
		tower.texture = stone
		tower.region_enabled = true
		tower.region_rect = Rect2(32, 0, 128, 180)
		tower.centered = false
		tower.position = Vector2(x - 64, 128)
		wall.add_child(tower)


func indoor_center() -> Vector2:
	return Vector2(INDOOR + 480, FLOOR_Y - 450 + 270)


func location() -> String:
	if room != "":
		return ROOMS[room][0].to_upper()
	var x: float = world.hunter.position.x
	if x < 1580: return "REFUGE  ·  TRAINING YARD"
	if x < 2260: return "REFUGE  ·  SMITHY"
	if x < 3150: return "REFUGE  ·  MARKET"
	return "REFUGE  ·  HEARTH ROW"


func _door(dest: String) -> void:
	if crossing:
		return
	crossing = true
	world.hud.clear_talk()
	song.stop()
	world.transition(func():
		var old := room
		world.player_shots.clear()
		room = dest
		world.camp.modulate = Color.WHITE
		stair_sign.visible = STAIRS.has(room)
		if stair_sign.visible:
			stair_sign.text = ROOMS[STAIRS[room]][0] + "  →"
		interior.open(room)
		_occupants()
		var at := 0.0
		if room == "":
			at = DOORS[old]
			_light()
		else:
			at = INDOOR + (820 if PARENT.has(old) else 145)
		world.hunter.position = Vector2(at, FLOOR_Y)
		world.hunter.velocity = Vector2.ZERO
		world.hunter.suspended = false
		world.camera_warp = true
		world._follow_camera(0)
		world.camera.reset_smoothing()
		crossing = false)


func _house(crop: Rect2, x: int) -> void:
	var house := Sprite2D.new()
	house.texture = HOUSES
	house.region_enabled = true
	house.region_rect = crop
	house.centered = false
	house.position = Vector2(x, FLOOR_Y - crop.size.y)
	house.z_index = -16
	house.modulate = Color("#c3c2ce")
	add_child(house)


func _sprite(path: String, x: float, depth: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load("res://assets/onslaught/" + path + ".png")
	s.position = Vector2(x, FLOOR_Y)
	s.offset.y = -32
	s.scale = Vector2(1.5, 1.5)
	s.z_index = depth
	add_child(s)
	return s


func _prop(id: String, x: float) -> Sprite2D:
	var prop := _sprite("props/village/p_" + id, x, -3)
	if id == "memorial_stone":
		prop.position.y += 7
	return prop


func sync_heroes() -> void:
	var selected: String = world.hunter.class_id
	for id in heroes:
		var npc = heroes[id]
		npc.visible = Db.COMPANIONS[id]["class"] != selected
		npc.process_mode = Node.PROCESS_MODE_INHERIT if npc.visible else Node.PROCESS_MODE_DISABLED
		if npc in world.camp.villagers:
			npc.nameplate.hide()
			if not npc.visible:
				npc.presentation.position.x = 0
				npc.play_clip("default")
	roster.visible = selected == "soldier"
	drill.active(true)
	world.hud.clear_talk()
	world.camp.reset_visit()


func _occupants() -> void:
	host = null
	for id in folk:
		var resident: Sprite2D = folk[id]
		var region := RETURNS.find(id)
		var home: String = HOMES.get(id, "")
		resident.visible = home == room and (region < 0 or Ctx.save.is_cleared(region))
		if resident.visible and room != "":
			host = resident
			host.position = Vector2(INDOOR + ROOMS[room][2], FLOOR_Y - 16)
			host.scale = Vector2.ONE * 2.1
			host.modulate = Color.WHITE
			host.z_index = 0
			host.material.set_shader_parameter("stride", 0.0)


func _inside(delta: float, hx: float) -> void:
	if host == null:
		return
	var station: float = INDOOR + ROOMS[room][2]
	var state: Dictionary = routes[host.name]
	var beat := clock * 2.2
	var moving := false
	if absf(hx - host.position.x) < 95 or _speaker == host.name:
		host.flip_h = hx < host.position.x
	elif state.wait > 0.0:
		state.wait -= delta
	else:
		var goal: float = station + (ROOMS[room][3] if state.stop == 0 else 0)
		host.flip_h = goal < host.position.x
		host.position.x = move_toward(host.position.x, goal, delta * 48)
		state.phase += delta * 12
		moving = true
		if host.position.x == goal:
			state.stop = 1 - state.stop
			state.wait = randf_range(3.0, 6.0)
	host.material.set_shader_parameter("stride", sin(state.phase) if moving else 0.0)
	host.rotation = 0
	if room == "forge" and not moving and absf(host.position.x - station) < 1:
		host.flip_h = true
		beat = clock * TAU / 2.6
		host.rotation = -0.14 * pow(maxf(cos(beat), 0), 8)
		var strike := int(clock / 2.6)
		if strike != _strike:
			_strike = strike
			if fmod(clock, 2.6) < 0.12:
				Ctx.audio.sfx("iron_clash", -17.0, 1.2)
	elif room == "lodge" and song.playing:
		beat = song.get_playback_position() * TAU / 0.38
		host.rotation = 0.06 * sin(beat)
	host.scale.y = host.scale.x + 0.024 * sin(beat)


func arrive() -> void:
	room = ""
	stair_sign.hide()
	interior.open("")
	world.camp.get_node("RefugeSmithy").position.x = 1700
	world.camp.get_node("RefugeTavern").position.x = 3300
	world.camp.get_node("TavernFirewood").position.x = 3632
	world.camp.get_node("ScoutStall").hide()
	world.camp.get_node("QuartermasterStall").hide()
	for v in world.camp.villagers:
		v.position.x = YARD[v.identity.anchor]
		v.presentation.position.x = 0
		if v.identity.anchor == "quartermaster":
			v.identity = v.identity.duplicate()
			v.identity.name = "Kestra · Sword Trainer"
	sync_heroes()
	visible = true
	exchange = []
	chatter.hide()
	_occupants()
	for row in changes:
		row[0].visible = Ctx.save.is_cleared(row[1]) != row[2]
	night = float(Ctx.save.data.refuge_dusk)
	pet_t = 0.0
	_speaker = ""
	_light()


# The films stage their own cast inside the walled Refuge. Posted residents stand down; townsfolk and the
# props of returned villagers appear only for the homecoming.
func stage(homecoming: bool) -> void:
	arrive()
	drill.active(false)
	for id in heroes:
		if not heroes[id] in world.camp.villagers:
			heroes[id].visible = false
	roster.visible = false
	for row in changes:
		row[0].visible = homecoming != row[2]
	for id in folk:
		folk[id].visible = homecoming and not HOMES.has(id)
	night = 0.0
	_light()
	for lamp in lamps:
		lamp.visible = homecoming


func leave() -> void:
	if not visible:
		return
	room = ""
	drill.active(false)
	for v in world.camp.villagers:
		v.process_mode = Node.PROCESS_MODE_INHERIT
	for node in original:
		node.position = original[node]
		node.show()
	for v in world.camp.villagers:
		v.presentation.position.x = 0
		if v.identity.anchor == "quartermaster":
			v.identity.name = "Mara · Quartermaster"
	visible = false
	song.stop()
	world.camp.modulate = Color.WHITE
	world.hud.clear_talk()
	_speaker = ""


func nearby() -> String:
	var h = world.hunter
	if world.mode != "camp" or not visible or h == null or h.dead or absf(h.position.y - FLOOR_Y) > 44.0:
		return ""
	if crossing:
		return ""
	if room != "":
		var x: float = h.position.x - INDOOR
		if x < 196:
			return "exit"
		if x > 760 and STAIRS.has(room):
			return STAIRS[room]
		if host != null and absf(h.position.x - host.position.x) < 65:
			return String(host.name)
		if absf(x - ROOMS[room][1]) < 58:
			return "use"
		return ""
	for door in DOORS:
		if absf(h.position.x - DOORS[door]) < 38:
			return door
	if roster.visible and absf(h.position.x - YARD.watch) < 52:
		return "roster"
	var native = world.camp.nearest_villager(h)
	var distance := 48.0
	if native != null:
		distance = absf(native.station_position().x - h.position.x)
	var result := ""
	for id in POSTS:
		var gap := absf(h.position.x - POSTS[id])
		if heroes[id].visible and gap < distance:
			distance = gap
			result = id
	for id in folk:
		if not folk[id].visible:
			continue
		var gap := absf(h.position.x - folk[id].position.x)
		if gap < distance:
			distance = gap
			result = id
	if absf(h.position.x - BOARD) < distance:
		return "board"
	if absf(h.position.x - SHRINE) < distance:
		return "shrine"
	return result


func verb(id: String) -> String:
	if ROOMS.has(id): return "ENTER"
	if id == "exit": return "EXIT"
	if id == "use": return "USE"
	if id == "roster": return "MUSTER"
	if id == "blacksmith": return "FORGE"
	if id == "scribe": return "LEDGER"
	match id:
		"dog": return "PET"
		"shrine": return "REST"
		"board": return "READ"
	return "TALK"


func prompt(id: String) -> String:
	if ROOMS.has(id): return "ENTER " + ROOMS[id][0].to_upper()
	if id == "roster": return "MUSTER ROLL  ·  CHANGE HUNTER OR WAR BAND"
	if POSTS.has(id): return "TALK TO " + Db.COMPANIONS[id].short.to_upper()
	if id == "exit": return "RETURN TO " + ROOMS[PARENT[room]][0].to_upper() if PARENT.has(room) else "BACK TO THE STREET"
	if id == "use":
		return {"forge":"INSPECT GEAR", "watchroom":"READ THE REFUGE ROLL", "cellar":"CHECK STORES", "quarters":"OPEN THE MUSTER ROLL", "infirmary":"REST AND RECOVER", "lodge":"REST BY THE FIRE", "chapel":"REST AT THE SHRINE"}[room]
	if id == "blacksmith": return "BRANNOC  ·  FORGE & UPGRADES"
	if id == "scribe": return "ODILE  ·  FRONTIER LEDGER"
	match id:
		"board": return "READ THE REFUGE ROLL"
		"shrine": return "REST UNTIL DAWN" if Ctx.save.data.refuge_dusk else "REST UNTIL DUSK"
		"dog": return "PET PIM"
	return "TALK TO %s  ·  %s" % [PEOPLE[id].name.to_upper(), PEOPLE[id].job.to_upper()]


func interact(id: String) -> void:
	world.hud.clear_talk()
	_speaker = id
	if id == "roster":
		world.menus.show_roster()
		return
	if POSTS.has(id):
		var tip := "Hold your guard facing the blow. Let it fall between volleys." if id == "corwin" else "Brush past a shot to kindle your Art. Keep the little mark at your chest clear."
		world.hud.say(Db.COMPANIONS[id].short, tip, GOLD)
		return
	if ROOMS.has(id) or id == "exit":
		_door(PARENT.get(room, "") if id == "exit" else id)
		return
	if id == "use":
		match room:
			"forge", "cellar": world.menus.show_inventory(world.menus.close)
			"quarters": world.menus.show_roster()
			"watchroom": world.menus.show_refuge_roll()
			"infirmary":
				world.hunter.hearts = world.hunter.max_hearts
				world.hunter.potions = world.hunter.max_potions
				Ctx.audio.sfx("heal", -6)
				world.hud.say("Infirmary", "Wounds dressed. Flasks filled.", GOLD)
			_: interact("shrine")
		return
	if id == "blacksmith":
		world.menus.smith()
		return
	if id == "scribe":
		world.menus.show_depart()
		return
	if id == "board":
		world.menus.show_refuge_roll()
		return
	if id == "shrine":
		Ctx.save.data.refuge_dusk = not Ctx.save.data.refuge_dusk
		Ctx.save.write()
		Ctx.audio.sfx("heal", -9.0, 0.78)
		return
	var person: Dictionary = PEOPLE[id]
	var key := "refuge." + id
	var visits := int(Ctx.save.data.heard.get(key, 0))
	var line := visits % 2
	if Ctx.save.is_cleared(7) and visits > 0:
		line = 2 if visits % 2 == 1 else 1
	Ctx.save.data.heard[key] = visits + 1
	Ctx.save.write()
	if id == "dog":
		pet_t = 1.15
	elif id == "bard" and not song.playing and Ctx.audio.sfx_volume > 0.001:
		song.volume_db = -5.0 + linear_to_db(Ctx.audio.sfx_volume)
		song.play()
	world.hud.say(person.name, person.lines[line], GOLD)


func _light() -> void:
	world.camp.modulate = Color.WHITE.lerp(Color("#a09ecb"), night)
	for s in folk.values():
		s.modulate = Color(1.05, 1.05, 1.05).lerp(Color(1.46, 1.4, 1.19), night)
	for lamp in lamps:
		lamp.visible = night > 0.05 or Ctx.save.is_cleared(3)


func _walk(delta: float, hx: float) -> void:
	chatter.hide()
	if clock < reply_at + 1.6 and not exchange.is_empty() and _speaker == "":
		var who := 0 if clock < reply_at else 1
		var speaker: Sprite2D = folk[exchange[who]]
		chatter.text = CHAT[exchange[0]][who]
		chatter.position = speaker.position - Vector2(130, 74)
		chatter.show()
	pairs.clear()
	for pair in PAIRS:
		var a: Sprite2D = folk[pair[0]]
		var b: Sprite2D = folk[pair[1]]
		if not a.visible or not b.visible or pairs.has(a.name) or pairs.has(b.name):
			continue
		var gap := absf(a.position.x - b.position.x)
		if gap < 34 or gap > 58:
			continue
		var ra: Dictionary = routes[pair[0]]
		var rb: Dictionary = routes[pair[1]]
		if ra.get("social", 0) <= clock and rb.get("social", 0) <= clock:
			if clock > reply_at + 3.5 and absf(hx - a.position.x) < 325:
				exchange = pair
				reply_at = clock + 1.55
			for state in [ra, rb]:
				state.wait = 3.2
				state.social = clock + 15.0
		if minf(ra.wait, rb.wait) > 0.0:
			pairs[pair[0]] = b.position.x
			pairs[pair[1]] = a.position.x
	for id in folk:
		var s: Sprite2D = folk[id]
		if not s.visible:
			continue
		var state: Dictionary = routes[id]
		var path: Array = EVENING.get(id, ROUTES[id]) if night > 0.5 else ROUTES[id]
		var dx := hx - s.position.x
		var moving := false
		var beat := clock * 2.2 + s.position.x
		var lift := 0.0
		s.rotation = 0.0
		var greeted: bool = absf(dx) < 42 and absf(dx) > 9 and not pairs.has(id) and nearby() == id
		if _speaker == id or greeted or (id == "dog" and pet_t > 0):
			if absf(dx) > 5:
				s.flip_h = dx < 0
		elif state.wait > 0:
			state.wait -= delta
			if pairs.has(id):
				s.flip_h = pairs[id] < s.position.x
				s.rotation = sin(beat * 3) * 0.045 if sin(beat) > 0 else 0.0
		else:
			var goal: float = path[(state.stop + 1) % path.size()]
			var speed := 72.0 if id == "dog" else 34.0 + int(STATIONS[id]) % 14
			s.flip_h = goal < s.position.x
			s.position.x = move_toward(s.position.x, goal, delta * speed)
			state.phase += delta * speed * 0.32
			moving = true
			lift = absf(sin(state.phase)) * 1.7
			if is_equal_approx(goal, s.position.x):
				state.stop = (state.stop + 1) % path.size()
				state.wait = randf_range(2.0, 5.5)
		s.material.set_shader_parameter("stride", sin(state.phase) if moving else 0.0)
		if id == "dog" and pet_t > 0.0:
			lift = absf(sin(pet_t * TAU / 1.15)) * 9.0
		s.position.y = FLOOR_Y - roundf(lift)
		s.scale.y = s.scale.x + 0.018 * sin(beat)


func _process(delta: float) -> void:
	if not visible or world.mode != "camp" or crossing:
		return
	clock += delta
	if song.playing:
		song.volume_db = -5.0 + linear_to_db(Ctx.audio.sfx_volume)
	pet_t = maxf(0.0, pet_t - delta)
	var target := float(Ctx.save.data.refuge_dusk)
	if room == "" and night != target:
		night = move_toward(night, target, delta * 0.8)
		_light()
	if _speaker != "" and nearby() != _speaker:
		_speaker = ""
		world.hud.clear_talk()
	var hx: float = world.hunter.position.x
	if room != "":
		_inside(delta, hx)
		queue_redraw()
		return
	for id in POSTS:
		heroes[id].set_facing(hx < POSTS[id])
	for door in DOORS:
		var distance := absf(hx - DOORS[door])
		door_signs[door].visible = distance < 200 and _speaker == ""
		door_signs[door].modulate.a = 1.0 - smoothstep(106.0, 200.0, distance)
	_walk(delta, hx)
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var glow: Texture2D = Ctx.assets.bullet_tex.glow
	if room != "":
		if host != null:
			draw_set_transform(host.position, 0, Vector2(1, 0.23))
			draw_circle(Vector2.ZERO, 16, Color(0, 0, 0, 0.4))
			draw_set_transform(Vector2.ZERO)
		if room == "forge" and host != null and host.rotation < -0.02:
			var t := fmod(clock, 2.6)
			if t < 0.32:
				for i in 6:
					var at := Vector2(INDOOR + 395, 398) + Vector2((i - 3) * 30 * t, 260 * t * t - (90 + i * 8) * t)
					draw_rect(Rect2(at.round(), Vector2(3, 3)), GOLD)
		return
	for chimney in [Vector2(1930, 252), Vector2(2257, 240), Vector2(2567, 304), Vector2(3008, 304), Vector2(3646, 136)]:
		for i in 6:
			var age := fmod(clock * 0.27 + chimney.x * 0.37 + i / 6.0, 1.0)
			var puff: Vector2 = chimney + Vector2(age * 34 + sin(clock + i) * 4, -age * 76)
			var size := Vector2.ONE * roundf(6 + age * 16)
			draw_rect(Rect2((puff - size * 0.5).round(), size), Color(0.86, 0.84, 0.78, 0.21 * (1 - age)))
	if night > 0:
		for window in [Vector2(2577, 355), Vector2(2637, 355), Vector2(2927, 355), Vector2(2987, 355),
				Vector2(3371, 313), Vector2(3440, 313), Vector2(3510, 313), Vector2(3578, 313)]:
			var size := Vector2(40, 64) if window.x < 3100 else Vector2(76, 100)
			draw_texture_rect(glow, Rect2(window - size * 0.5, size), false, Color(1.55, 0.94, 0.38, night * 0.78))
	for lamp in lamps:
		if lamp.visible:
			var center: Vector2 = lamp.position + Vector2(10, -54)
			var a := (0.27 + night * 0.65) * (0.93 + sin(clock * 5 + center.x) * 0.07)
			draw_texture_rect(glow, Rect2(center - Vector2(66, 66), Vector2(132, 132)), false, Color(1.5, 0.87, 0.24, a))
	if pet_t > 0.0:
		var heart := Vector2(folk.dog.position.x - 7, 420 + pet_t * 16)
		for row in 4:
			for col in 5:
				if ["01010","11111","01110","00100"][row][col] == "1":
					draw_rect(Rect2(heart + Vector2(col, row) * 3, Vector2(3, 3)), Color(1, 0.35, 0.32, minf(1, pet_t * 3)))
