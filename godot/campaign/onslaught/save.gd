extends RefCounted

const Db = preload("res://campaign/onslaught/db.gd")
static var path := "user://frontier_onslaught_save.json"

var data := {}


func _init() -> void:
	data = _defaults()
	if not path.is_empty() and FileAccess.file_exists(path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary and int(parsed.get("version", 0)) == 2:
			_merge(data, parsed)
			for v in data.cleared.duplicate():
				var nxt := Db.next_region(int(v))
				if nxt >= 0:
					light_fire(nxt)
			# Saves from before the solo flag: an empty band with dismissals behind it was a deliberate choice.
			if not parsed.has("solo"):
				data.solo = data.band.is_empty() and not data.dismissed.is_empty()


func _defaults() -> Dictionary:
	return {
		"version": 2,
		"started": false,
		"class": "knight",
		"fires": [0],
		"band": ["iren"],
		"marched": [],
		"dismissed": [],
		"solo": false,
		"moments": [],
		"heard": {},
		"refuge_dusk": false,
		"relics": [],
		"relics_on": [],
		"bestiary": {},
		"cleared": [],
		"materials": {},
		"upgrades": {"weapon": 0, "armor": 0, "flask": 0, "graze": 0, "step": 0, "seal": 0},
		"stats": {"expeditions": 0, "carts": 0, "kills": 0, "wardens": 0, "best_depth": 0},
		"settings": {"music": 0.8, "sfx": 0.9, "shake": 1.0, "fullscreen": false,
			"touch_size": 100, "touch_lift": 0, "touch_opacity": 80},
		"finale_seen": false,
	}


func _merge(into: Dictionary, src: Dictionary) -> void:
	for k in src:
		if into.has(k) and into[k] is Dictionary and src[k] is Dictionary:
			_merge(into[k], src[k])
		else:
			into[k] = src[k]


func write() -> void:
	if path.is_empty():
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, " "))


func reset() -> void:
	var keep: Dictionary = data.settings
	data = _defaults()
	data.settings = keep


func mat(id: String) -> int:
	return int(data.materials.get(id, 0))


func add_mat(id: String, n: int) -> void:
	data.materials[id] = mat(id) + n


func can_afford(cost: Dictionary) -> bool:
	for id in cost:
		if mat(id) < int(cost[id]):
			return false
	return true


func spend(cost: Dictionary) -> void:
	for id in cost:
		data.materials[id] = mat(id) - int(cost[id])


func upgrade(key: String) -> int:
	return int(data.upgrades.get(key, 0))


func fire_lit(region_i: int) -> bool:
	return region_i in data.fires.map(func(v): return int(v))


func light_fire(region_i: int) -> void:
	if not fire_lit(region_i):
		data.fires.append(region_i)
		data.fires.sort()
	if Db.ROUTE.find(region_i) > Db.ROUTE.find(int(data.stats.best_depth)):
		data.stats.best_depth = region_i


func is_cleared(region_i: int) -> bool:
	return region_i in data.cleared.map(func(v): return int(v))


func mark_cleared(region_i: int) -> void:
	if not is_cleared(region_i):
		data.cleared.append(region_i)
	var nxt := Db.next_region(region_i)
	if nxt >= 0:
		light_fire(nxt)


func story_count() -> int:
	return Db.story_count(data.cleared)


# First region along Db.ROUTE not yet cleared, or -1 once the road is done.
func next_wild() -> int:
	for i in Db.ROUTE:
		if not is_cleared(i):
			return i
	return -1
