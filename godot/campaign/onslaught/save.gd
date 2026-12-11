extends RefCounted

const Db = preload("res://campaign/onslaught/db.gd")
static var path := "user://frontier_onslaught_save.json"

var data := {}


func _init() -> void:
	data = _defaults()
	if FileAccess.file_exists(path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary and int(parsed.get("version", 0)) == 2:
			_merge(data, parsed)


func _defaults() -> Dictionary:
	return {
		"version": 2,
		"started": false,
		"class": "knight",
		"fires": [0],
		"band": ["iren"],
		"marched": [],
		"dismissed": [],
		"moments": [],
		"heard": {},
		"relics": [],
		"relics_on": [],
		"bestiary": {},
		"cleared": [],
		"materials": {},
		"upgrades": {"weapon": 0, "armor": 0, "flask": 0, "graze": 0, "step": 0, "seal": 0},
		"stats": {"expeditions": 0, "carts": 0, "kills": 0, "wardens": 0, "best_depth": 0},
		"settings": {"music": 0.8, "sfx": 0.9, "shake": 1.0, "fullscreen": false},
		"finale_seen": false,
	}


func _merge(into: Dictionary, src: Dictionary) -> void:
	for k in src:
		if into.has(k) and into[k] is Dictionary and src[k] is Dictionary:
			_merge(into[k], src[k])
		else:
			into[k] = src[k]


func write() -> void:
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
	data.stats.best_depth = maxi(int(data.stats.best_depth), region_i)


func is_cleared(region_i: int) -> bool:
	return region_i in data.cleared.map(func(v): return int(v))


func mark_cleared(region_i: int) -> void:
	if not is_cleared(region_i):
		data.cleared.append(region_i)
	if region_i + 1 < Db.REGIONS.size():
		light_fire(region_i + 1)
