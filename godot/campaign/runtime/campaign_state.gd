extends RefCounted
const Catalog = preload("res://content/campaign/campaign_catalog.gd")
const Record = preload("res://campaign/data/content_record.gd")
const Store = preload("res://model/save_store.gd")
var data: Dictionary = {}
func _init() -> void:
	data = fresh()
static func fresh() -> Dictionary:
	return {"save_family":Catalog.SAVE_FAMILY,"schema_version":2,"content_version":1,
		"character":{"class":"warrior","actor":"Knight","health":150,"facing":1,"equipment":{}},
		"location":{"area":Catalog.REFUGE,"anchor":"hearth","position":[1250.0,480.0]},
		"quests":{},"items":{},"npcs":{},"encounters":{},"regions":{"region.castle_refuge":{"entered":true,"areas":[Catalog.REFUGE]},"region.frontier":{"entered":false,"areas":[]}},
		"discovery":[],"progression":{"claims":[],"connections":[]}}
static func validate(value: Variant) -> bool:
	if not value is Dictionary or not Record.plain(value): return false
	if value.keys().size() != fresh().keys().size(): return false
	for key in fresh():
		if not value.has(key): return false
	if value.save_family != Catalog.SAVE_FAMILY or value.schema_version != 2 or value.content_version != 1: return false
	var c: Variant = value.character
	if not c is Dictionary or c.keys().size() != 5 or c.get("class") != "warrior" or c.get("actor") != "Knight" or not Store.integer(c.get("health"),1,150) or c.get("equipment") != {} or not Store.number(c.get("facing"),-1,1) or absf(float(c.facing)) != 1: return false
	var entries := Catalog.index(Catalog.records())
	var location: Variant = value.location
	if not location is Dictionary or location.keys().size() != 3 or not entries.has(location.get("area")): return false
	var area: Dictionary = entries[location.area]
	if not area.has("anchors") or not area.anchors.has(location.get("anchor")) or not Store.pair(location.get("position")): return false
	var p: Array = location.position
	if not Store.number(p[0],12,area.bounds[0]+area.bounds[2]-12) or not Store.number(p[1],-16,area.bounds[1]+area.bounds[3]): return false
	# Friendly NPC identities are content; mutable service/dialogue state is deferred.
	for key in ["quests","items","npcs"]:
		if value[key] != {}: return false
	if not value.regions is Dictionary or value.regions.keys().size() != 2: return false
	for id in ["region.castle_refuge","region.frontier"]:
		if not value.regions.get(id) is Dictionary or value.regions[id].keys().size() != 2 or not value.regions[id].get("entered") is bool: return false
		if not Store.string_set(value.regions[id].get("areas"),entries[id].areas): return false
		if value.regions[id].entered != (not value.regions[id].areas.is_empty()): return false
	if not value.regions[area.region].areas.has(location.area): return false
	if not value.encounters is Dictionary: return false
	for id in value.encounters:
		if not entries.has(id) or not id.begins_with("encounter."): return false
		var enemy: Variant = value.encounters[id]
		if not enemy is Dictionary or enemy.keys().size() != 2 or not Store.integer(enemy.get("health"),0,44) or not Store.pair(enemy.get("position")): return false
		var record: Dictionary = entries[id]
		var host: Dictionary = entries[record.area]
		if not Store.number(enemy.position[0],record.bounds[0],record.bounds[0]+record.bounds[2]) or not Store.number(enemy.position[1],-16,host.bounds[1]+host.bounds[3]): return false
	if value.discovery != []: return false
	var progress: Variant = value.progression
	if not progress is Dictionary or progress.keys().size() != 2 or progress.get("claims") != [] or not Store.string_set(progress.get("connections"),[Catalog.GATE]): return false
	if progress.connections.has(Catalog.GATE) != value.regions["region.frontier"].entered: return false
	return true
func replace(value: Variant) -> bool:
	if not validate(value): return false
	data = value.duplicate(true)
	return true
func locate(area_id: String, anchor: String, position: Vector2) -> bool:
	var candidate := data.duplicate(true)
	candidate.location = {"area":area_id,"anchor":anchor,"position":[position.x,position.y]}
	var entries := Catalog.index(Catalog.records())
	if not area_id.begins_with("area.") or not entries.has(area_id): return false
	candidate.regions[entries[area_id].region].entered = true
	if not candidate.regions[entries[area_id].region].areas.has(area_id): candidate.regions[entries[area_id].region].areas.append(area_id)
	if area_id == Catalog.FRONTIER and not candidate.progression.connections.has(Catalog.GATE): candidate.progression.connections.append(Catalog.GATE)
	return replace(candidate)

func satisfies(requirements: Array) -> bool:
	var entries := Catalog.index(Catalog.records())
	for id in requirements:
		if not entries.has(id): return false
		match id.get_slice(".",0):
			"region":
				if not data.regions.get(id,{}).get("entered",false): return false
			"area":
				if not data.regions[entries[id].region].areas.has(id): return false
			"connection":
				if not data.progression.connections.has(id): return false
			"item":
				if data.items.get(id,0) <= 0: return false
			"quest":
				if data.quests.get(id,{}).get("state","") != "completed": return false
			_:
				return false
	return true
