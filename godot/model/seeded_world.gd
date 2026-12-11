extends RefCounted
const Stream = preload("res://model/seed_stream.gd")
const VERSION := "seeded-graph-v2"
const CONTENT := "verdant-depths-v1"
const PHASES := ["topology","composition","passages","landmarks_rewards","encounters"]

static func generate(text: String) -> Dictionary:
	var seed := text.strip_edges().to_lower()
	if seed.is_empty(): seed = "cruel-world"
	var world := topology(seed)
	compose(world)
	passages(world)
	landmarks_rewards(world)
	encounters(world)
	return world

static func topology(seed: String) -> Dictionary:
	var spaces: Array = []
	var specs := [["gate","Mourning Approach","forest",0,0],["ridge","Fernwall Ridge","forest",1,0],["grove","Hollowroot Grove","forest",2,0],["cave","Rootlit Cavern","cave",1,1],["crypt","Sunken Catacomb","crypt",2,2],["hall","Watchkeep Hall","keep",3,0],["tower","Broken Watchtower","keep",3,-1],["boss","Sovereign's Hollow","forest",4,0]]
	for i in range(specs.size()):
		var s: Array = specs[i]
		var width := 1280 + 160*(Stream.integer(seed,"topology",i)%3)
		spaces.append({"id":s[0],"title":s[1],"biome":s[2],"grid":[s[3],s[4]],"layer":s[4],"origin":[0,0],"dimensions":[width,720],"camera_bounds":[0,0,width,720],"spawn":[96,560],"collision":[],"terrain":[],"passages":[],"markers":[],"encounters":[],"modules":[],"variant":Stream.integer(seed,"terrain",i)%3,"cosmetic":Stream.integer(seed,"cosmetics",i)})
	return {"seed":seed,"generator_version":VERSION,"content_version":CONTENT,"phases":PHASES.duplicate(),"viewport":[960,540],"entry":"gate","exit":"boss","spaces":spaces,"streams":["topology","terrain","landmarks","encounters","rewards","cosmetics"]}

static func solid(room: Dictionary, rect: Array, role: String, one_way := false) -> void:
	room.collision.append({"rect":rect.duplicate(),"one_way":one_way})
	room.terrain.append({"rect":rect.duplicate(),"role":role,"one_way":one_way})

static func compose(world: Dictionary) -> void:
	for room in world.spaces:
		var width: int = room.dimensions[0]
		var v: int = room.variant
		solid(room,[0,0,16,720],"boundary")
		solid(room,[width-16,0,16,720],"boundary")
		if room.biome == "forest":
			# A low asymmetric knoll returns to level arrival bays at either end.
			var profile: Array = [[0,560],[352,560],[416,552],[480,536],[544,520],[608,520],[672,536],[736,552],[800,560],[width,560]]
			if v == 1: profile = [[0,560],[384,560],[448,544],[512,528],[608,528],[672,544],[768,560],[width,560]]
			if v == 2: profile = [[0,560],[368,560],[432,552],[496,536],[560,536],[624,544],[688,552],[752,560],[width,560]]
			for j in range(profile.size()-1): solid(room,[profile[j][0],profile[j][1],profile[j+1][0]-profile[j][0],720-profile[j][1]],"earth")
			room.modules.append({"kind":"knoll","rect":[352,520,448,200]})
		elif room.biome == "cave":
			solid(room,[0,560,width,160],"rock")
			for x in range(16,width-16,96):
				var depth := 112+32*((x/96+v)%3)
				solid(room,[x,0,mini(96,width-16-x),depth],"ceiling")
			solid(room,[432+v*32,528,192,192],"rock")
			room.modules.append({"kind":"rock_shelf","rect":[432+v*32,528,192,192]})
			for j in range(5):
				var choice := Stream.integer(world.seed,"cosmetics",j+80)
				var height := 80+16*(choice%5)
				room.modules.append({"kind":"cavern_boulder","rect":[64+j*272+choice%48,560-height,96+16*(choice%3),height],"frame":choice%3})
		elif room.biome == "crypt":
			solid(room,[0,560,width,160],"masonry")
			solid(room,[16,0,width-32,128],"ceiling")
			solid(room,[448,544,256+v*32,176],"masonry")
			for x in range(80,width-80,224): room.modules.append({"kind":"burial_bay","rect":[x,224,160,336]})
		else:
			solid(room,[0,560,width,160],"masonry")
			solid(room,[16,0,width-32,96],"ceiling")
			var gallery_y := 352 if room.id == "tower" else 400
			var gallery_x := 608 if room.id == "tower" else 544
			for j in range(3 if room.id == "tower" else 2):
				var y := 504-j*56
				solid(room,[352+j*80,y,64,16],"gallery",true)
				room.modules.append({"kind":"gallery","rect":[352+j*80,y,64,560-y]})
			solid(room,[gallery_x,gallery_y,192+v*32,16],"gallery",true)
			room.modules.append({"kind":"gallery","rect":[gallery_x,gallery_y,192+v*32,560-gallery_y]})
			for x in range(96,width-96,288): room.modules.append({"kind":"window_bay","rect":[x,160,192,400]})

static func passages(world: Dictionary) -> void:
	link(world,"gate","ridge","Woodland road")
	link(world,"ridge","grove","High forest trail")
	link(world,"grove","cave","Cave mouth")
	link(world,"cave","crypt","Descend into catacomb")
	link(world,"grove","hall","Watchkeep entrance")
	link(world,"hall","tower","Tower stair")
	link(world,"tower","boss","Sovereign road","sigil")
	link(world,"crypt","gate","Rootbound lift","shortcut")
	if Stream.integer(world.seed,"topology",99)%2 == 0: link(world,"crypt","hall","Buried keep stair")
	else: link(world,"cave","ridge","Ridge fissure")

static func landmarks_rewards(world: Dictionary) -> void:
	for i in range(world.spaces.size()):
		var room: Dictionary = world.spaces[i]
		var x := 80+16*(Stream.integer(world.seed,"landmarks",i)%3)
		room.markers.append({"id":room.id+"_stone","kind":"landmark","title":"Mourning Stone","position":[x,560]})
		room.landmark_slot = x
		room.reward_slot = 280+Stream.integer(world.seed,"rewards",i)%48

static func encounters(world: Dictionary) -> void:
	var seed: String = world.seed
	for id in ["ridge","hall"]:
		var room := space(world,id)
		room.encounters.append({"id":id+"_guard","actor":"Orc" if Stream.integer(seed,"encounters",world.spaces.find(room))%2 == 0 else "Armored Orc","boss":false,"position":[room.dimensions[0]-320-32*(Stream.integer(seed,"encounters",world.spaces.find(room)+32)%3),560]})
	for room in world.spaces:
		for slot in room.encounters:
			var left := 938.0
			var right: float = room.dimensions[0]-134
			for p in room.passages: right = minf(right,p.arrival[0]-52)
			if right<left: left = right-64
			slot.position[0] = clampf(slot.position[0],left,right)
			slot.merge({"behavior":"patrol" if Stream.integer(seed,"encounters",world.spaces.find(room)+64)%2 else "guard","patrol_radius":24,"aggro_x":150,"aggro_y":64,"leash_radius":96,"bounds":[left,right],"facing":-1})
	space(world,"boss").encounters.append({"id":"sovereign","actor":"Mushroom","boss":true,"position":[1000,560]})

static func space(world: Dictionary, id: String) -> Dictionary:
	for room in world.spaces:
		if room.id == id: return room
	return {}

static func link(world: Dictionary, a: String, b: String, title: String, lock := "") -> void:
	for pair in [[a,b],[b,a]]:
		var room := space(world,pair[0])
		var x: int = room.dimensions[0]-100-room.passages.size()*100
		if lock == "shortcut" and pair[0] == "gate": x = 200
		room.passages.append({"id":pair[0]+":"+pair[1],"target":pair[1],"reverse":pair[1]+":"+pair[0],"kind":"door","title":title,"anchor":[x,560],"arrival":[x-48,560],"lock":lock})

static func canonical(world: Dictionary) -> String:
	var immutable := world.duplicate(true)
	immutable.erase("dimensions")
	return JSON.stringify(immutable,"",true,true)

static func reachable(world: Dictionary, start: String, shortcut: bool = true) -> Array:
	var visited := []
	var queue := [start]
	while not queue.is_empty():
		var id: String = queue.pop_front()
		if visited.has(id): continue
		var room := space(world,id)
		if room.is_empty(): continue
		visited.append(id)
		for p in room.passages:
			if shortcut or p.lock != "shortcut": queue.append(p.target)
	return visited

static func distance(world: Dictionary, start: String, target: String, shortcuts: bool) -> int:
	var queue := [[start,0]]
	var visited := []
	while not queue.is_empty():
		var item: Array = queue.pop_front()
		if item[0] == target: return item[1]
		if visited.has(item[0]): continue
		visited.append(item[0])
		var room := space(world,item[0])
		if room.is_empty(): continue
		for p in room.passages:
			if shortcuts or p.lock != "shortcut": queue.append([p.target,item[1]+1])
	return -1

static func safe(point: Array, room: Dictionary) -> bool:
	var body := Rect2(point[0]-16,point[1]-64,32,64)
	if not Rect2(16,0,room.dimensions[0]-32,room.dimensions[1]).encloses(body): return false
	var supported := false
	for solid in room.collision:
		var r: Array = solid.rect
		var rect := Rect2(r[0],r[1],r[2],r[3])
		if body.intersects(rect): return false
		if absf(rect.position.y-body.end.y)<1 and rect.position.x <= body.position.x and rect.end.x >= body.end.x: supported = true
	return supported

static func validate(world: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if not world.get("spaces") is Array or not world.get("entry") is String or not world.get("exit") is String:
		return ["malformed"]
	for room in world.spaces:
		if not room is Dictionary or not room.get("id") is String or not room.get("passages") is Array or not room.get("collision") is Array or not room.get("markers") is Array or not room.get("encounters") is Array:
			return ["malformed"]
		for name in ["dimensions","spawn"]:
			if not preload("res://model/validator.gd").number_array(room.get(name),2): return ["malformed"]
		if not preload("res://model/validator.gd").number_array(room.get("camera_bounds"),4): return ["malformed"]
		for solid in room.collision:
			if not solid is Dictionary or not preload("res://model/validator.gd").number_array(solid.get("rect"),4): return ["malformed"]
		for marker in room.markers+room.encounters:
			if not marker is Dictionary or not preload("res://model/validator.gd").number_array(marker.get("position"),2): return ["malformed"]
		for p in room.passages:
			if not p is Dictionary: return ["malformed"]
			for name in ["id","target","reverse","kind","lock"]:
				if not p.get(name) is String: return ["malformed"]
			for name in ["anchor","arrival"]:
				if not preload("res://model/validator.gd").number_array(p.get(name),2): return ["malformed"]
	var seen := []
	for room in world.spaces:
		if seen.has(room.id): errors.append("duplicate")
		seen.append(room.id)
	for id in ["gate","ridge","grove","cave","crypt","hall","tower","boss"]:
		if space(world,id).is_empty(): errors.append("reachability")
	if not errors.is_empty(): return errors
	var ids := []
	if world.get("generator_version") != VERSION or world.get("content_version") != CONTENT or world.get("phases") != PHASES: errors.append("identity")
	for room in world.spaces:
		if ids.has(room.id): errors.append("duplicate")
		ids.append(room.id)
		if room.dimensions[0]<960 or room.dimensions[1]<540 or room.camera_bounds != [0,0,room.dimensions[0],room.dimensions[1]]: errors.append("viewport")
		if room.get("terrain",[]).size() != room.collision.size(): errors.append("composition")
		else:
			for i in range(room.collision.size()):
				var tile: Dictionary = room.terrain[i]
				if tile.get("rect") != room.collision[i].rect or tile.get("one_way",false) != room.collision[i].get("one_way",false) or tile.get("role") not in ["boundary","earth","rock","ceiling","masonry","gallery"]: errors.append("composition")
		for module in room.get("modules",[]):
			if not module is Dictionary or module.get("kind") not in ["knoll","rock_shelf","cavern_boulder","burial_bay","gallery","window_bay"] or not preload("res://model/validator.gd").number_array(module.get("rect"),4): errors.append("composition")
		if not safe(room.spawn,room): errors.append("checkpoint")
		for marker in room.markers:
			if not safe(marker.position,room): errors.append("checkpoint")
		for slot in room.encounters:
			if not safe(slot.position,room): errors.append("encounter")
		for p in room.passages:
			if not safe(p.anchor,room) or not safe(p.arrival,room): errors.append("landing")
			var target := space(world,p.target)
			var compatible := false
			if not target.is_empty():
				for reverse in target.passages:
					if reverse.id == p.reverse and reverse.target == room.id and reverse.reverse == p.id and reverse.kind == p.kind and reverse.lock == p.lock: compatible = true
			if not compatible: errors.append("passage")
	if reachable(world,world.entry,false).size() != world.spaces.size() or not reachable(world,world.exit,false).has(world.entry): errors.append("reachability")
	if space(world,"crypt").layer <= space(world,"cave").layer or space(world,"tower").layer >= 0: errors.append("layers")
	var shortcut_ok := false
	for p in space(world,"crypt").passages:
		if p.target == "gate" and p.lock == "shortcut": shortcut_ok = true
	if not shortcut_ok or distance(world,"crypt","gate",false) <= distance(world,"crypt","gate",true): errors.append("shortcut")
	var ordered := false
	for p in space(world,"tower").passages:
		if p.target == world.exit and p.lock == "sigil": ordered = true
	for room in world.spaces:
		for p in room.passages:
			if p.target == world.exit and p.lock != "sigil": ordered = false
	if not ordered: errors.append("progression")
	return errors
