extends Node2D
const ROOT := "res://assets/vendor-runtime/frontier-bundle/"
const WOOD := ROOT + "SSWorlds_SET1_v1.0/_PNG/"
const VILLAGE := ROOT + "SSW_VP1_v1.0/_PNG/"
const Roster = preload("res://content/campaign/zerie_roster.gd")
const NPC = preload("res://campaign/runtime/village_npc.gd")
const Chrome = preload("res://campaign/runtime/expedition_chrome.gd")
const Relief = preload("res://campaign/runtime/relief_road.gd")
const Courier = preload("res://campaign/runtime/relief_courier.gd")
const Lamp = preload("res://campaign/runtime/road_signal.gd")
const TOWNSFOLK := [
	{"actor": "Soldier", "name": "Harl · Road Watch", "anchor": "watch", "position": Vector2(674, 480),
		"portrait": Rect2(43, 36, 16, 16), "patrol": 86.0},
	{"actor": "Armored Axeman", "name": "Ossa · Woodcutter", "anchor": "woodcutter", "position": Vector2(1748, 480),
		"portrait": Rect2(44, 36, 16, 16)},
]
const WIDTH := 2200.0
var street_width := WIDTH
const FLOOR_Y := 480.0
const DEPARTURE := Vector2(1040,480)
const TALK_RADIUS := 54.0
const DRESSING_HEAL := 50
@export var frontier := false
var surfaces: Array[Rect2] = []
var villagers: Array[Node2D] = []
var has_dressing := false
var reported_signal := false
var offered_dressing := false
var active_speaker: Node2D
var dialogue: PanelContainer
var dialogue_name: Label
var dialogue_line: Label
var dialogue_role: Label
var dialogue_portrait: TextureRect
var conversations := {}
var roadmarks: Array[Node2D] = []
var expedition_phase := 0
var winter_answered := false
var flour_sacks: Sprite2D
var flour_porter: Node2D
var flour_offered := false

func set_expedition(shutter: bool, winter_lit: bool, signal_sent: bool) -> void:
	var phase := 3 if reported_signal else 2 if signal_sent else 1 if shutter else 0
	if phase == expedition_phase and winter_lit == winter_answered:
		return
	expedition_phase = phase
	winter_answered = winter_lit
	for lamp in roadmarks:
		lamp.reset()
	if not roadmarks.is_empty():
		if phase >= 1:
			roadmarks[0].kindle()
		roadmarks[1].answering = winter_lit and phase < 2
		if phase >= 2:
			roadmarks[1].kindle()
		if phase >= 3:
			roadmarks[2].kindle()
	for npc in villagers:
		npc.reunited = phase >= 3

func update_player(player: Node2D) -> void:
	var nearest := nearest_villager(player)
	if nearest != active_speaker:
		flour_offered = false
		active_speaker = null
		if dialogue != null:
			dialogue.hide()
	for npc in villagers:
		npc.notice(player.global_position, npc == nearest)

func nearest_villager(player: Node2D) -> Node2D:
	if player.dead:
		return null
	var nearest: Node2D
	var radius_squared := TALK_RADIUS * TALK_RADIUS
	for npc in villagers:
		if not npc.visible:
			continue
		var distance: float = npc.station_position().distance_squared_to(player.global_position)
		if distance < radius_squared:
			radius_squared = distance
			nearest = npc
	return nearest

func reset_visit() -> void:
	flour_offered = false
	active_speaker = null
	offered_dressing = false
	conversations.clear()
	if dialogue != null:
		dialogue.hide()

func use_dressing(player: Node2D) -> bool:
	if not has_dressing or player.dead or player.health >= player.MAX_HEALTH:
		return false
	has_dressing = false
	player.health = mini(player.MAX_HEALTH, player.health + DRESSING_HEAL)
	return true

func interact(player: Node2D, surviving_patrol: int, surveyed_ruins: bool, signal_sent := false, shutter := false, winter_lit := false, relief: Node2D = null) -> bool:
	set_expedition(shutter, winter_lit, signal_sent)
	var npc := nearest_villager(player)
	if npc == null:
		return false
	var station: String = npc.identity.anchor
	var visited: bool = conversations.get(station, false)
	var line := ""
	match station:
		"quartermaster":
			if not offered_dressing and not has_dressing:
				has_dressing = true
				offered_dressing = true
				line = "Linen for the road. Press H to bind a wound."
				if relief == null:
					line += " If you find Nell, tell her I still have her oil can."
			elif signal_sent:
				line = "There's Nell's oil can. Dented on one side, just where she likes to warm her hands."
			elif not shutter:
				line = "The armored orc on the ridge has Nell’s brass shutter. The winter relay needs it."
			if relief != null:
				match relief.job_state:
					Relief.OFFER:
						if shutter and flour_offered:
							relief.accept()
							flour_offered = false
							line = "I’ll send the porter ahead. Meet them at the west end of Ravine Causeway and see the flour across."
						elif shutter:
							flour_offered = true
							line = (line + " I have flour to send across Ravine Causeway. Press E again if you can go with the porter.").strip_edges()
					Relief.ACCEPTED:
						line = "Meet the porter at the west end of Ravine Causeway. Keep the load close until you reach the far bank."
					Relief.DELIVERED:
						relief.claim_reward()
						line = "The far bank has its flour, and the porter’s back. Let me show you a signal bolt. Press X to fire it."
					Relief.REWARDED:
						line = "The flour’s in stores now. The porter can finally get some sleep."
			if line.is_empty():
				line = "Mind the road. I’ll have fresh linen on your next visit."
		"healer":
			if player.health < player.MAX_HEALTH:
				player.health = player.MAX_HEALTH
				npc.tend_wounds()
				line = "Hold that cloth there. Yes, that hard. You can let go when I finish the knot."
			elif signal_sent:
				line = "Nell! Sit down. Both feet. I’ll listen to your story once I’ve got those boots off."
			elif visited:
				line = "When we were small she was afraid of the dark. Made a living looking after lamps. Funny, the things people grow into."
			else:
				line = "My sister Nell stayed behind to light the road for the last families. Everyone made it home except her. Fenn saw where she went."
		"scout":
			if signal_sent:
				reported_signal = true
				set_expedition(shutter, winter_lit, signal_sent)
				line = "Nell, you can put the lamp down. That’s everybody accounted for. Iren’s kept the kettle on."
			elif winter_lit:
				line = "I saw the winter flame from here. Follow its answer east over the crystal shelf. That’s Nell’s post."
			elif shutter or surveyed_ruins:
				line = "Fit the shutter to the winter relay, just east of the broken span. From there you’ll see the last road lantern in Deepwood."
			else:
				line = "The toll-keeper put the winter light out. His man on the woodland ridge took the brass shutter. Get it back and we can signal Nell."
		"watch":
			if reported_signal:
				line = "Nell came through carrying that lamp like it was another child. The relief wagons can take the road at first light."
			elif winter_lit:
				line = "Two flashes from the winter post. I marked the time in the gate book."
			else:
				line = "I counted the families in. Nell made me count again. Said the ones still on the road mattered as much as the ones through the gate."
		"woodcutter":
			if reported_signal:
				line = "Nell's by Iren's fire. I split enough for tonight, and a load besides for the winter post."
			elif signal_sent:
				line = "Iren put the kettle on when the light came up. I'll keep the fire going until Nell's through the gate."
			else:
				line = "Something's chewing the ladder braces in Root Caverns. If you see yellow dust in the tooth marks, bring me a pinch. I know that timber."
	if not npc.identity.has("portrait"):
		conversations[station] = true
	show_dialogue(npc, line)
	return true

func show_dialogue(npc: Node2D, line: String) -> void:
	active_speaker = npc
	if dialogue == null:
		build_dialogue()
	var identity_text: PackedStringArray = npc.identity.name.split(" · ", false, 1)
	dialogue_name.text = identity_text[0]
	dialogue_role.text = identity_text[1]
	if npc.identity.has("portrait"):
		var actor: String = npc.identity.actor
		dialogue_portrait.texture.atlas = load(NPC.EXPEDITION_SHEETS + actor + "/" + actor + "_Idle.png")
		dialogue_portrait.texture.region = npc.identity.portrait
	else:
		dialogue_portrait.texture.atlas = Chrome.portrait_sheet(npc.identity.actor)
		dialogue_portrait.texture.region = Chrome.PORTRAITS[npc.identity.actor]
	dialogue_line.text = line
	dialogue.show()

func set_flour_delivered(delivered: bool) -> void:
	if flour_sacks != null:
		flour_sacks.visible = delivered
		flour_porter.visible = delivered
		flour_porter.set_physics_process(delivered)

func build_dialogue() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 9
	add_child(layer)
	dialogue = Chrome.panel()
	dialogue.position = Vector2(142, 145)
	dialogue.custom_minimum_size = Vector2(676, 106)
	layer.add_child(dialogue)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	dialogue.add_child(row)
	var cameo := Chrome.panel()
	cameo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(cameo)
	dialogue_portrait = Chrome.portrait("Swordsman", 48)
	cameo.add_child(dialogue_portrait)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_theme_constant_override("separation", 5)
	row.add_child(lines)
	var speaker := HBoxContainer.new()
	speaker.add_theme_constant_override("separation", 12)
	lines.add_child(speaker)
	dialogue_name = Chrome.label("", 24, Chrome.GOLD, true)
	speaker.add_child(dialogue_name)
	dialogue_role = Chrome.label("", 17, Chrome.MUTED)
	speaker.add_child(dialogue_role)
	lines.add_child(Chrome.rule(1))
	dialogue_line = Chrome.label("", 19)
	dialogue_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(dialogue_line)

func sprite(path: String, crop: Rect2, at: Vector2, factor: float, depth: int, label: String = "") -> Sprite2D:
	var art := Sprite2D.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = load(path)
	atlas.region = crop
	art.texture = atlas
	art.centered = false
	art.position = at
	art.scale = Vector2.ONE * factor
	art.z_index = depth
	if label != "": art.name = label
	add_child(art)
	return art
func body(rect: Rect2, parent: Node, one_way := false) -> void:
	var solid := StaticBody2D.new()
	if one_way: solid.collision_layer = 2
	solid.position = rect.get_center()
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	collider.shape = shape
	collider.one_way_collision = one_way
	solid.add_child(collider)
	parent.add_child(solid)
func terrain(rect: Rect2, one_way := false) -> void:
	surfaces.append(rect)
	if rect.position.y != FLOOR_Y or rect.size.x != street_width: body(rect,self,one_way)
	# A separately authored horizontal tile surface, never a whole backdrop collider.
	if one_way:
		sprite(WOOD+"MainLevBuild.png",Rect2(256,380,128,48),Vector2(rect.position.x,rect.position.y-5),rect.size.x/128,-2)
		return
	for x in range(int(rect.position.x),int(rect.end.x),64):
		var width := minf(64,rect.end.x-x)
		sprite(WOOD+"MainLevBuild.png",Rect2(32,28,width,32),Vector2(x,rect.position.y),1,-2)
		if not one_way:
			for y in range(int(rect.position.y)+32,560,64):
				sprite(WOOD+"MainLevBuild.png",Rect2(32,80,width,minf(64,560-y)),Vector2(x,y),1,-2)
func signpost(at: Vector2, text: String, name_text := "") -> void:
	var node := Node2D.new()
	if name_text != "": node.name = name_text
	node.position = at
	add_child(node)
	# Pack sign, retained Sprite2D, sits on the same feet plane as the actors.
	var atlas := AtlasTexture.new()
	atlas.atlas = load(VILLAGE+"VP2_Main.png")
	atlas.region = Rect2(648,248,48,56)
	var art := Sprite2D.new()
	art.texture = atlas
	art.centered = false
	art.position = Vector2(-24,-56)
	node.add_child(art)
	var label := Label.new()
	label.text = text
	label.position = Vector2(-170,-139)
	label.size = Vector2(340,80)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",16)
	label.add_theme_color_override("font_shadow_color",Color.BLACK)
	label.add_theme_constant_override("shadow_offset_y",2)
	node.add_child(label)
func tree(at: Vector2, dark: bool, factor: float, depth: int) -> Sprite2D:
	var size := Vector2(192,288) if dark else Vector2(256,320)
	var path := WOOD+"anim/"+("tree_dark2.png" if dark else "tree_bright1.png")
	return sprite(path,Rect2(Vector2.ZERO,size),at-Vector2(size.x*factor/2,size.y*factor),factor,depth)
func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	# Day sky / distant trunks / woodland haze are separate retained layers.
	for i in range(1,4):
		for x in range(0, int(street_width), 853):
			var art := sprite(WOOD+"background/background_day%d.png"%i,Rect2(0,0,640,480),Vector2(x,-80),4.0/3,-40+i)
			if i == 3: art.modulate.a = 0.6
	var containment := Node2D.new()
	containment.name = "Containment"
	add_child(containment)
	for rect in [Rect2(0,480,street_width,80),Rect2(-20,-80,20,640),Rect2(street_width,-80,20,640),Rect2(0,-100,street_width,20)]: body(rect,containment)
	terrain(Rect2(0,480,street_width,80))
	village()
func village() -> void:
	if street_width == WIDTH:
		for x in [80,480,820,1100,1660,2060]:
			tree(Vector2(x,480),true,1.4,-20)
	else:
		for t in [[390, true, 1.07], [740, false, 0.77], [829, true, 1.23],
				[1460, false, 1.12], [1685, true, 0.81], [2310, false, 1.25],
				[3075, true, 0.98], [3187, false, 0.67], [3850, true, 1.18], [4290, false, 0.85]]:
			var crown := tree(Vector2(t[0], FLOOR_Y), t[1], t[2], -20)
			crown.flip_h = t[0] in [829, 1460, 3187, 3850]
			crown.modulate = Color.WHITE if t[1] else Color("#c2cfbb")
	sprite(VILLAGE+"VP2_Main.png",Rect2(0,0,392,192),Vector2(240,211.2),1.4,-10,"RefugeSmithy")
	sprite(VILLAGE+"VP2_Main.png",Rect2(0,216,128,72),Vector2(740,379.2),1.4,-9,"ScoutStall")
	sprite(VILLAGE+"VP2_Main.png",Rect2(264,200,160,88),Vector2(1150,356.8),1.4,-9,"QuartermasterStall")
	flour_sacks = sprite(VILLAGE+"VP2_Main.png", Rect2(712,375,80,41), Vector2(1215,439), 1, -1, "DeliveredFlour")
	flour_porter = Courier.new()
	flour_porter.position = Vector2(1395, 480)
	flour_porter.destination_x = flour_porter.position.x
	flour_porter.carrying = false
	add_child(flour_porter)
	set_flour_delivered(false)
	sprite(VILLAGE+"Tavern.png",Rect2(0,0,368,288),Vector2(1440,134.4),1.2,-10,"RefugeTavern")
	sprite(VILLAGE+"VP2_Main.png",Rect2(351,384,65,32),Vector2(1772,448),1,-1,"TavernFirewood")
	for entry in Roster.NPCS + TOWNSFOLK:
		var npc := NPC.new()
		npc.name = entry.actor
		npc.identity = entry
		npc.position = entry.position
		add_child(npc)
		villagers.append(npc)
	for at in [Vector2(774, 479), Vector2(1105, 479), Vector2(1650, 479)]:
		var lamp := Lamp.new()
		lamp.position = at
		add_child(lamp)
		roadmarks.append(lamp)
	signpost(DEPARTURE,"← WOODLAND ROAD\nFRONTIER DEPARTURE · E ENTER","FrontierDeparture")
	signpost(Vector2(1900,480),"CASTLE REFUGE\nOutskirts camp · Tavern")
	for x in [32,160,620,700,1980,2140]:
		sprite(WOOD+"anim/grass1.png",Rect2(0,0,32,32),Vector2(x,453),1,2)
