extends "res://runtime/region_view.gd"
var cache: Sprite2D
var seal: Sprite2D
var lift_sprites: Array[Sprite2D] = []
const CAVES = [preload("res://assets/ported/seeded/cave-0.png"),preload("res://assets/ported/seeded/cave-1.png"),preload("res://assets/ported/seeded/cave-2.png")]
const CRYPTS = [preload("res://assets/ported/seeded/graveyard-0.png"),preload("res://assets/ported/seeded/graveyard-1.png"),preload("res://assets/ported/seeded/graveyard-2.png")]

func _draw() -> void:
	pass

func compose_static() -> void:
	var width: int = descriptor.dimensions[0]
	if descriptor.biome == "forest":
		for x in range(0,width,960):
			piece(backdrop_layer,FOREST_BG,Rect2(0,0,480,272),Rect2(x,0,960,560),Color("899f9d"))
		for x in range(40,width,170):
			var height: int = 400 + (x+descriptor.cosmetic)%160
			piece(woodland_layer,DARK_TREE,Rect2((x/170)%3*112,0,112,368),Rect2(x-64,560-height,112*height/368.0,height),Color(0.7,0.85,0.7,0.8),bool((x/170+descriptor.cosmetic)%2))
	else:
		# Opaque tile interiors establish a continuous wall behind chamber silhouettes.
		var sheet: Texture2D = CAVES[0]
		var tint := Color("373d46") if descriptor.biome == "cave" else Color("514b48")
		if descriptor.biome == "cave":
			tiled(backdrop_layer,BUILDINGS,Rect2(344,64,16,16),Rect2(0,0,width,720),Color("343e4c"))
		else: tiled(backdrop_layer,sheet,Rect2(52,138,20,20),Rect2(0,0,width,720),tint)
		for module in descriptor.modules:
			var r: Array = module.rect
			if module.kind == "cavern_boulder":
				piece(woodland_layer,ROCKS,Rect2(module.frame*64,0,64,80),Rect2(r[0],r[1],r[2],r[3]),Color("626b79"),bool(module.frame%2))
			elif module.kind == "burial_bay":
				# Closed funerary recesses have no entrance frame or interaction cue.
				for edge in [r[0],r[0]+r[2]-16]: tiled(structure_layer,sheet,Rect2(52,138,20,20),Rect2(edge,r[1],16,r[3]),Color("77717d"))
				tiled(structure_layer,sheet,Rect2(52,138,20,20),Rect2(r[0],r[1],r[2],24),Color("77717d"))
				var frame := Rect2(18,151,36,69) if int(r[0]/224)%2 == 0 else Rect2(76,162,32,58)
				piece(structure_layer,CRYPTS[0],frame,Rect2(r[0]+48,472,56,88),Color("b4adb0"))
			elif module.kind == "window_bay":
				tiled(structure_layer,BUILDINGS,Rect2(344,64,16,16),Rect2(r[0],96,32,464),Color("888776"))
				piece(structure_layer,BUILDINGS,Rect2(80,0,48,48),Rect2(r[0]+64,r[1],72,72),Color("aab5b4"))
			elif module.kind == "gallery":
				for x in ([r[0]+24] if r[2]<96 else [r[0]+16,r[0]+r[2]-48]):
					tiled(structure_layer,BUILDINGS,Rect2(344,64,16,16),Rect2(x,r[1]+16,16 if r[2]<96 else 32,560-r[1]-16),Color("898a7e"))
				tiled(structure_layer,INTERIOR,Rect2(0,144,16,8),Rect2(r[0],r[1]+16,r[2],16),Color("b5ac94"))
	for tile in descriptor.terrain:
		var r: Array = tile.rect
		var target := Rect2(r[0],r[1],r[2],r[3])
		if tile.role == "earth":
			# Adjacent columns share their exposed surface; buried edges use earth fill.
			tiled(terrain_layer,TILES,Rect2(16,48,16,16),target)
			tiled(terrain_layer,TILES,Rect2(16,16,16,8),Rect2(r[0],r[1],r[2],16))
		elif descriptor.biome == "cave":
			tiled(terrain_layer,BUILDINGS,Rect2(344,64,16,16),target,Color("727e8e"))
			if tile.role == "ceiling":
				piece(structure_layer,ROCKS,Rect2(0,0,64,80),Rect2(r[0],r[1]+r[3]-80,r[2],80),Color("727e8e"),bool(int(r[0]/96)%2))
		else:
			tiled(terrain_layer,BUILDINGS,Rect2(344,64,16,16),target,Color("aaa99c"))
		if tile.role != "boundary" and tile.role != "ceiling": surface_rects.append(Rect2(r[0],r[1],r[2],minf(32,r[3])))
	for p in descriptor.passages:
		var x: int = p.anchor[0]
		var door: Sprite2D
		if p.lock == "shortcut":
			door = piece(structure_layer,TILES,Rect2(80,112,64,48),Rect2(x-32,512,64,48),Color("b9c5a6"))
			lift_sprites.append(door)
		elif descriptor.biome == "forest" or p.target in ["gate","ridge","grove","boss"]:
			# A trail sign marks an outgoing route without pretending to be a wall.
			door = piece(structure_layer,INTERIOR,Rect2(96,32,8,16),Rect2(x-4,512,8,48),Color("dbcfad"))
			piece(structure_layer,INTERIOR,Rect2(96,16,16,4),Rect2(x-20,512,40,10),Color("dbcfad"))
		elif descriptor.biome == "cave":
			door = piece(structure_layer,TILES,Rect2(80,112,64,48),Rect2(x-32,512,64,48),Color("a1a9b0"))
			for y in range(512,560,12): piece(structure_layer,INTERIOR,Rect2(96,16,16,4),Rect2(x-12,y,24,6),Color("c5c4b2"))
		else:
			door = piece(structure_layer,BUILDINGS,Rect2(336,120,48,72),Rect2(x-24,488,48,72),Color("b9c5a6"))
		var label := Label.new()
		label.text = "E"
		label.position = Vector2(x-4,452)
		label.add_theme_font_size_override("font_size",12)
		label.add_theme_color_override("font_color",Color("e8d6a5"))
		structure_layer.add_child(label)
	piece(detail_layer,ROCKS,Rect2(0,80,64,80),Rect2(descriptor.landmark_slot-32,480,64,80),Color("b1c5bb"))
	cache = piece(detail_layer,INTERIOR,Rect2(50,84,28,28),Rect2(descriptor.reward_slot-21,518,42,42),Color("ccb985"))
	if descriptor.id == "crypt":
		seal = piece(detail_layer,ROCKS,Rect2(0,80,64,80),Rect2(270,480,64,80),Color("c9a968"))
	if descriptor.id == "boss":
		piece(detail_layer,ROCKS,Rect2(0,80,64,80),Rect2(width-64,480,48,80),Color("d8c78f"))
	if descriptor.biome == "forest":
		for x in range(80,width,300): piece(foreground_layer,TILES,Rect2(272,0,128,48),Rect2(x,546,96,36),Color("869975"))

func update_visuals(_ticks: int) -> void:
	pass

func apply_mutations(state: Dictionary) -> void:
	if is_instance_valid(seal): seal.visible = not state.sigil
	if is_instance_valid(cache): cache.modulate = Color("77786c") if state.rewards.has(descriptor.id+":cache") else Color("ccb985")
	for sprite in lift_sprites: sprite.modulate = Color("ebd27b") if state.shortcut else Color("708477")

func _draw_water() -> void:
	pass

func _draw_details() -> void:
	pass
