extends RefCounted
const Record = preload("res://campaign/data/content_record.gd")
const SCHEMA_VERSION := 1
const CONTENT_VERSION := 1
const SAVE_FAMILY := "authored_frontier_campaign_v1"
const REFUGE := "area.castle_refuge.outskirts_camp"
const FRONTIER := "area.woodland.refuge_road"
const CROSSING := "area.woodland.drowned_watch_road"
const EAST_GATE := "connection.frontier.watch_road"
const GATE := "connection.refuge.frontier_gate"
const DEFINITIONS := {
	"region":preload("res://campaign/data/region_definition.gd"), "area":preload("res://campaign/data/area_definition.gd"),
	"connection":preload("res://campaign/data/connection_definition.gd"), "quest":preload("res://campaign/data/quest_definition.gd"),
	"item":preload("res://campaign/data/item_definition.gd"), "npc":preload("res://campaign/data/npc_definition.gd"),
	"encounter":preload("res://campaign/data/encounter_definition.gd")}
static func records() -> Array:
	var result: Array = [
		{"id":"region.castle_refuge","name":"Castle Refuge","role":"hub","order":0,"areas":[REFUGE],"connections":[GATE],"music":"forest_theme","ambience":"","rest_points":[],"tags":[],"main_objective":"","crossing_unlocks":[],"map":{},"completion":{},"save_fields":["entered","areas"]},
		{"id":"region.frontier","name":"Frontier Woodland","role":"woodland","order":1,"areas":[FRONTIER,CROSSING],"connections":[GATE,EAST_GATE],"music":"AAPMusic01_Looped","ambience":"forest_night_ambience","rest_points":[],"tags":[],"main_objective":"","crossing_unlocks":[],"map":{},"completion":{},"save_fields":["entered","areas"]},
		{"id":REFUGE,"region":"region.castle_refuge","class":"hub_room","scene":"res://scenes/campaign/areas/outskirts_camp.tscn","anchors":{"hearth":[1250,480],"gate":[1040,480],"quartermaster":[1300,480],"healer":[1510,480],"scout":[920,480]},"bounds":[0,-80,2200,560],"recovery":"hearth","encounters":[],"discoveries":[],"rest_points":[],"hazards":[],"navigation":{},"route_tags":["required"]},
		{"id":FRONTIER,"region":"region.frontier","class":"crossing","scene":"res://scenes/campaign/areas/woodland_road.tscn","anchors":{"gate":[48,318],"east":[1248,240]},"bounds":[0,0,1280,480],"recovery":"gate","encounters":[],"discoveries":[],"rest_points":[],"hazards":[],"navigation":{},"route_tags":["required","opening"]},
		{"id":CROSSING,"region":"region.frontier","class":"crossing","scene":"res://scenes/campaign/areas/original_set1_module.tscn","anchors":{"west":[48,260]},"bounds":[0,-60,1600,540],"recovery":"west","encounters":[],"discoveries":[],"rest_points":[],"hazards":[],"navigation":{},"route_tags":["required"]},
		{"id":EAST_GATE,"source":FRONTIER,"destination":CROSSING,"source_anchor":"east","destination_anchor":"west","requirements":[],"directionality":"bidirectional","return_behavior":"exact_source_anchor","fiction":"Drowned watch-road east of the ruins","recovery":"source_anchor","critical":true,"cooldown":0.8,"suspension":{"input":true,"combat":true},"open_state":"","map_visibility":"always","alternate_return":""},
		{"id":GATE,"source":REFUGE,"destination":FRONTIER,"source_anchor":"gate","destination_anchor":"gate","requirements":[],"directionality":"bidirectional","return_behavior":"exact_source_anchor","fiction":"Castle gate road to the Frontier","recovery":"source_anchor","critical":true,"cooldown":0.8,"suspension":{"input":true,"combat":true},"open_state":"","map_visibility":"always","alternate_return":""}]
	for npc in preload("res://content/campaign/zerie_roster.gd").NPCS:
		result.append({"id":npc.id,"name":npc.name,"area":REFUGE,"anchor":npc.anchor,"roles":["friendly"],"services":[],"quests":[],"actions":{"idle":"Idle"},"save_fields":[],"actor":npc.actor,"scale":2.0})
	var encounter_ids: Array = []
	for orc in preload("res://content/campaign/zerie_roster.gd").ORCS:
		result.append({"id":orc.id,"area":FRONTIER,"actors":[orc.actor],"actions":{orc.actor:{"idle":"Idle","run":"Walk","attack":"Attack01","hurt":"Hurt","death":"Death"}},"bounds":[orc.bounds.x,0,orc.bounds.y-orc.bounds.x,480],"activation":"proximity","bypass":true,"renewal":"never","rewards":[],"boss":false,"save_fields":["health","position"]})
		encounter_ids.append(orc.id)
	for record in result:
		if record.get("id") == FRONTIER: record["encounters"] = encounter_ids
		record["schema_version"] = SCHEMA_VERSION
		record["content_version"] = CONTENT_VERSION
	return result
static func index(records_to_index: Array) -> Dictionary:
	var result := {}
	for record in records_to_index: result[record.id] = record.duplicate(true)
	return result
static func validate(entries: Array) -> Array[String]:
	var errors: Array[String] = []
	var by_id := {}
	for entry in entries:
		if not entry is Dictionary or not Record.plain(entry):
			errors.append("Noncanonical record")
			continue
		var id: Variant = entry.get("id", "")
		if not Record.valid_id(id):
			errors.append("Malformed ID")
			continue
		var domain: String = id.get_slice(".",0)
		if not DEFINITIONS.has(domain):
			errors.append("Unknown domain")
			continue
		errors.append_array(DEFINITIONS[domain].validate(entry))
		if by_id.has(id): errors.append("Duplicate ID " + id)
		by_id[id] = entry
	if not errors.is_empty(): return errors
	for id in by_id:
		var r: Dictionary = by_id[id]
		match id.get_slice(".",0):
			"region":
				for ref in r.areas + r.connections:
					if not by_id.has(ref): errors.append("Missing region reference")
			"area":
				if not by_id.has(r.region): errors.append("Missing region")
				if not r.scene is String or not r.scene.begins_with("res://scenes/campaign/") or ".." in r.scene or not ResourceLoader.exists(r.scene): errors.append("Invalid scene root")
				if not r.anchors is Dictionary or not r.anchors.has(r.recovery): errors.append("Invalid area recovery")
				for ref in r.encounters + r.discoveries:
					if not by_id.has(ref): errors.append("Missing area reference")
			"connection":
				if not by_id.has(r.source) or not by_id.has(r.destination): errors.append("Missing connection area")
				elif not by_id[r.source].anchors.has(r.source_anchor) or not by_id[r.destination].anchors.has(r.destination_anchor): errors.append("Missing anchor")
				if r.directionality not in ["bidirectional","one_way"] or r.return_behavior not in ["exact_source_anchor","alternate_return"] or r.fiction == "" or r.recovery != "source_anchor": errors.append("Invalid transition policy")
				if r.critical and r.directionality == "one_way":
					if not by_id.has(r.alternate_return) or not safe_return(r,by_id): errors.append("Critical one-way dead end")
				if r.suspension != {"input":true,"combat":true}: errors.append("Transition must suspend input/combat")
				for ref in r.requirements:
					if not by_id.has(ref): errors.append("Missing requirement")
			"quest":
				for ref in r.prerequisites + r.affected:
					if not by_id.has(ref): errors.append("Missing quest reference")
				for ref in r.prerequisites:
					if not ref.begins_with("quest."): errors.append("Prerequisite must be quest")
				for objective in r.objectives:
					if not objective is Dictionary or objective.get("kind") not in ["reach","interact","defeat","recover","activate","investigate","resolve"] or not by_id.has(objective.get("source")) or not objective.get("count") is int or objective.get("count",0) <= 0: errors.append("Impossible objective")
					elif not objective.source.get_slice(".",0) in {"reach":["area"],"interact":["npc"],"defeat":["encounter"],"recover":["item"],"activate":["connection"],"investigate":["area"],"resolve":["npc","area"]}[objective.kind]: errors.append("Objective source cannot perform kind")
				if r.objectives.is_empty() or r.states != ["unavailable","available","active","objective-complete","completed"]: errors.append("Invalid quest states/objectives")
				for reward in r.rewards:
					if not reward is Dictionary or not by_id.has(reward.get("item")) or not reward.get("count") is int or reward.count <= 0 or not Record.valid_id(reward.get("claim")): errors.append("Invalid reward")
					elif not reward.item.begins_with("item.") or reward.count > by_id[reward.item].stack_limit: errors.append("Invalid reward quantity/owner")
			"item":
				if r.category not in ["equipment","consumable","material","key_item","lore"] or r.acquisition.is_empty() or r.use.is_empty() or not r.stack_limit is int or r.stack_limit <= 0: errors.append("Invalid item paths/category")
				for ref in r.acquisition + r.use:
					if not by_id.has(ref): errors.append("Missing item path")
			"npc":
				if r.has("actor") and r.actor not in ["Swordsman","Priest","Archer"]: errors.append("Invalid Zerie NPC actor")
				if r.has("scale") and r.scale != 2.0: errors.append("Invalid NPC scale")
				if not by_id.has(r.area) or not by_id[r.area].anchors.has(r.anchor) or r.actions.is_empty(): errors.append("Invalid NPC placement/actions")
				for ref in r.quests + r.services:
					if not by_id.has(ref): errors.append("Missing NPC reference")
			"encounter":
				if not by_id.has(r.area) or r.actors.is_empty() or (r.boss and r.renewal != "never"): errors.append("Invalid encounter")
				for actor in r.actors:
					var expected := {"idle":"Idle","run":"Run" if actor == "Mushroom" else "Walk","attack":"Attack" if actor == "Mushroom" else "Attack01","hurt":"Take Hit" if actor == "Mushroom" else "Hurt","death":"Death"}
					if actor not in ["Orc","Armored Orc","Mushroom"] or r.actions.get(actor) != expected: errors.append("Missing exact actor actions")
				for reward in r.rewards:
					if not by_id.has(reward) or not reward.begins_with("item."): errors.append("Invalid encounter reward")
	var claims := []
	for id in by_id:
		if id.begins_with("quest."):
			if cycle(id,by_id,[]): errors.append("Quest prerequisite cycle")
			for reward in by_id[id].rewards:
				if reward is Dictionary and reward.has("claim"):
					if claims.has(reward.claim): errors.append("Duplicate reward claim")
					claims.append(reward.claim)
	return errors
static func cycle(id: String, entries: Dictionary, visiting: Array) -> bool:
	if visiting.has(id): return true
	if not entries.has(id) or not id.begins_with("quest."): return false
	var next := visiting.duplicate()
	next.append(id)
	for prerequisite in entries[id].prerequisites:
		if cycle(prerequisite,entries,next): return true
	return false

static func safe_return(connection: Dictionary, entries: Dictionary) -> bool:
	var alternate: Dictionary = entries[connection.alternate_return]
	if not alternate.has("source") or alternate.source != connection.destination: return false
	var queue: Array = [connection.destination]
	var seen: Array = []
	while not queue.is_empty():
		var current: String = queue.pop_front()
		if current == connection.source: return true
		if seen.has(current): continue
		seen.append(current)
		for id in entries:
			var edge: Dictionary = entries[id]
			if not id.begins_with("connection.") or id == connection.id or not edge.requirements.is_empty(): continue
			if edge.source == current: queue.append(edge.destination)
			elif edge.directionality == "bidirectional" and edge.destination == current: queue.append(edge.source)
	return false
