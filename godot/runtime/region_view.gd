extends "res://runtime/chunk_view.gd"
const Region = preload("res://content/regions/verdant_ruins.gd")
const TILES = preload("res://assets/ported/forest/Tiles.png")
const BUILDINGS = preload("res://assets/ported/forest/Buildings.png")
const INTERIOR = preload("res://assets/ported/forest/Interior-01.png")
const SCENES = [preload("res://assets/ported/regions/forest-0.png"),preload("res://assets/ported/regions/forest-1.png"),preload("res://assets/ported/regions/forest-2.png")]
const WATER = preload("res://assets/ported/regions/water.png")
const FALLS = preload("res://assets/ported/regions/falls.png")
var backdrop_layer: Node2D
var woodland_layer: Node2D
var structure_layer: Node2D
var terrain_layer: Node2D
var foreground_layer: Node2D
var surface_rects: Array[Rect2] = []
var progress: Dictionary
var water_layer: Node2D
var detail_layer: Node2D
var animation_frame := -1
var detail_state: Array = []
var static_sprite_draws := 0
var terrain_draws := 0
var water_draws := 0
var detail_draws := 0

func setup(chunk: Dictionary, seed_text: String) -> void:
	super.setup(chunk, seed_text)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	backdrop_layer = layer("Atmosphere", -30)
	woodland_layer = layer("Woodland", -20)
	structure_layer = layer("Ruins", -10)
	terrain_layer = layer("Route", -5)
	water_layer = layer("Water", -4)
	water_layer.draw.connect(_draw_water)
	detail_layer = layer("Progress", -3)
	detail_layer.draw.connect(_draw_details)
	foreground_layer = layer("Foreground", 5)
	compose_static()

func layer(label: String, depth: int) -> Node2D:
	var node := Node2D.new()
	node.name = label
	node.z_index = depth
	add_child(node)
	return node

func piece(parent: Node2D, sheet: Texture2D, source: Rect2, target: Rect2, tint := Color.WHITE, flipped := false) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = sheet
	sprite.region_enabled = true
	sprite.region_rect = source
	sprite.region_filter_clip_enabled = true
	sprite.centered = false
	sprite.position = target.position
	sprite.scale = target.size / source.size
	sprite.modulate = tint
	sprite.flip_h = flipped
	sprite.draw.connect(_static_sprite_drawn)
	parent.add_child(sprite)
	return sprite

func _static_sprite_drawn() -> void:
	static_sprite_draws += 1

func tiled(parent: Node2D, sheet: Texture2D, source: Rect2, target: Rect2, tint := Color.WHITE) -> void:
	# Crop partial edge tiles, including the ledge split across the stream boundary.
	for y in range(int(target.position.y), int(target.end.y), int(source.size.y * 2)):
		for x in range(int(target.position.x), int(target.end.x), int(source.size.x * 2)):
			var size := Vector2(minf(source.size.x * 2, target.end.x-x), minf(source.size.y * 2, target.end.y-y))
			piece(parent, sheet, Rect2(source.position,size/2), Rect2(Vector2(x,y),size), tint)

func compose_static() -> void:
	var offset: int = int(descriptor.origin[0])
	# Each background uses the same world phase, rather than restarting at a chunk edge.
	for x in range(offset / 960 * 960, offset+1280, 960):
		var left := maxi(x,offset)
		var right := mini(x+960,offset+1280)
		piece(backdrop_layer,FOREST_BG,Rect2((left-x)/2.0,0,(right-left)/2.0,272),Rect2(left-offset,0,right-left,560))
	# Whole tree frames, varied in scale and silhouette; ownership is by trunk position.
	for world_x in range(0,3840,96):
		if world_x < offset or world_x >= offset+1280: continue
		var index := world_x / 96
		var height := 360 + index%4 * 48
		piece(woodland_layer,DARK_TREE,Rect2(index%3*112,0,112,384),Rect2(world_x-offset-60,560-height,112*height/384.0,height),Color(0.75,0.94,0.87,0.48),bool(index%2))
	for world_x in range(64,3840,224):
		if world_x < offset or world_x >= offset+1280: continue
		var index := world_x / 224
		var height := 560 + index%3*48
		piece(woodland_layer,DARK_TREE,Rect2(index%3*112,0,112,384),Rect2(world_x-offset-64,560-height,112*height/384.0,height),Color(0.83,0.91,0.74,0.92),bool(index%2))
	if offset != 0:
		piece(structure_layer,SCENES[offset/1280],Rect2(0,0,600,220),Rect2(0,120,1200,440))
	else:
		# Ruined stone trestles support the exact one-way ledges. They are scenery,
		# so the canonical climb/drop route remains open in front of the piers.
		for platform in Region.PLATFORMS:
			if platform[0] >= 1280 or platform[0] == 768: continue
			for x in [platform[0]+16,platform[0]+platform[2]-48]:
				tiled(structure_layer,BUILDINGS,Rect2(344,64,16,16),Rect2(x,platform[1]+16,32,560-platform[1]-16),Color("899781"))
				tiled(structure_layer,BUILDINGS,Rect2(344,64,16,16),Rect2(x-8,platform[1]+16,48,16),Color("a5ac8b"))
				tiled(structure_layer,BUILDINGS,Rect2(344,64,16,16),Rect2(x-8,544,48,16),Color("899781"))
			# Complete crossbeam underneath the mossy walking surface.
			tiled(structure_layer,INTERIOR,Rect2(0,144,16,8),Rect2(platform[0],platform[1]+16,platform[2],16),Color("a6ae91"))
		piece(structure_layer,BUILDINGS,Rect2(272,240,112,112),Rect2(800,400,224,224))
	for world_x in range(384,3640,560):
		if world_x < offset or world_x >= offset+1280: continue
		var index := (world_x-384)/560
		if world_x == 944: continue
		piece(structure_layer,ROCKS,Rect2(0,80,64,80),Rect2(world_x+index%3*24-offset,400,128,160),Color(1,1,1,0.65),bool(index%2))
	for solid in descriptor.collision:
		var r: Array = solid.rect
		var surface := Rect2(r[0],r[1],r[2],minf(32,r[3]))
		surface_rects.append(surface)
		tiled(terrain_layer,TILES,Rect2(16,16,16,surface.size.y/2),surface)
		if r[3] > 32: tiled(terrain_layer,TILES,Rect2(16,48,16,16),Rect2(r[0],r[1]+32,r[2],r[3]-32))
	for c in Region.CLIMBS:
		if c[0] < offset or c[0] >= offset+1280: continue
		for y in range(c[1],c[1]+c[2],16):
			piece(terrain_layer,INTERIOR,Rect2(96,32,8,16),Rect2(c[0]-offset,y,8,16))
			piece(terrain_layer,INTERIOR,Rect2(96,32,8,16),Rect2(c[0]+16-offset,y,8,16))
			piece(terrain_layer,INTERIOR,Rect2(96,16,16,4),Rect2(c[0]+4-offset,y+7,16,4))
	for h in Region.HAZARDS:
		if h[0] < offset or h[0] >= offset+1280: continue
		for x in range(h[0],h[0]+h[2],16):
			var spike := Polygon2D.new()
			spike.polygon = PackedVector2Array([Vector2(x-offset,560),Vector2(x+8-offset,544),Vector2(x+16-offset,560)])
			spike.color = Color("b1cc9b")
			terrain_layer.add_child(spike)
	# Low foreground clusters give occlusion without hiding enemies or climb cues.
	for world_x in [0,416,704,1168,1264,1712,2320,2640,3200,3792]:
		if world_x < offset or world_x >= offset+1280: continue
		piece(foreground_layer,TILES,Rect2(272,0,128,48),Rect2(world_x-offset-32,546,96,36),Color("869975"),bool(world_x%3))

func update_visuals(ticks: int) -> void:
	var offset: int = int(descriptor.origin[0])
	var state: Array = []
	for prop in Region.BREAKABLES:
		if prop[1] >= offset and prop[1] < offset+1280:
			state.append(progress.get("mechanisms", []).has(str(prop[1])))
	if offset == 0: state.append(progress.get("claims", []).has("cache"))
	if offset == 2560: state.append(progress.get("objective", false))
	if state != detail_state:
		detail_state = state
		detail_layer.queue_redraw()
	# Only the flooded grove has animated art. Keep its phase on the field clock,
	# including when it re-enters the camera after being streamed or off screen.
	if offset != 1280 or not is_visible_in_tree(): return
	var camera_rect := get_canvas_transform().affine_inverse() * get_viewport_rect()
	if not camera_rect.intersects(Rect2(position, Vector2(1280,600))): return
	var frame := ticks / 8 % 6
	if frame != animation_frame:
		animation_frame = frame
		water_layer.queue_redraw()

func _draw() -> void:
	terrain_draws += 1

func _draw_water() -> void:
	water_draws += 1
	var offset: float = descriptor.origin[0]
	for water in Region.WATER:
		if water[0] < offset or water[0] >= offset+1280: continue
		var sheet: Texture2D = WATER
		for x in range(water[0],water[0]+water[2],64):
			water_layer.draw_texture_rect_region(sheet,Rect2(x-offset,548,mini(64,water[0]+water[2]-x),12),Rect2(maxi(animation_frame,0)*32,0,32,6))
	for x in [1380,2130]:
		if x < offset or x >= offset+1280: continue
		var falls: Texture2D = FALLS
		water_layer.draw_texture_rect_region(falls,Rect2(x-offset,304,64,256),Rect2(maxi(animation_frame,0)*32,0,32,128))

func _draw_details() -> void:
	detail_draws += 1
	var offset: float = descriptor.origin[0]
	var area := int(offset / 1280)
	for marker in descriptor.markers:
		var p := Vector2(marker.position[0],560)
		detail_layer.draw_line(p,p-Vector2(0,50),Color("87e4b1"),3)
		detail_layer.draw_colored_polygon(PackedVector2Array([p-Vector2(0,50),p+Vector2(26,-42),p-Vector2(0,29)]),Color("87e4b1"))
	for prop in Region.BREAKABLES:
		if prop[1] < offset or prop[1] >= offset+1280: continue
		if progress.get("mechanisms",[]).has(str(prop[1])): continue
		var x: float = prop[1]-offset
		if prop[0] == "vine":
			for j in range(4):
				detail_layer.draw_polyline(PackedVector2Array([Vector2(x+j*10,560),Vector2(x+j*10+6,512),Vector2(x+j*10-3,500)]),Color("527640"),4)
				for y in range(508,560,14): detail_layer.draw_colored_polygon(PackedVector2Array([Vector2(x+j*10,y),Vector2(x+j*10-8,y-5),Vector2(x+j*10+2,y+6)]),Color("527640"))
		else:
			detail_layer.draw_circle(Vector2(x+20,536),18,Color("527640"))
			detail_layer.draw_line(Vector2(x+8,522),Vector2(x+32,522),Color("2e3343"),6)
	if area == 0:
		var cache_x := 840-offset
		detail_layer.draw_rect(Rect2(cache_x-18,531,36,29),Color("69614c"))
		detail_layer.draw_line(Vector2(cache_x-14,539),Vector2(cache_x+14,539),Color("bdb589"),2)
		if not progress.get("claims",[]).has("cache"): detail_layer.draw_circle(Vector2(cache_x,521),3,Color("c2d5a1"))
	if area == 2:
		detail_layer.draw_rect(Rect2(2780-offset,392,164,168),Color("a1dacd") if progress.get("objective",false) else Color("748166"),false,3)
		detail_layer.draw_texture_rect_region(INTERIOR,Rect2(3712-offset,432,96,128),Rect2(128,4,48,64))
