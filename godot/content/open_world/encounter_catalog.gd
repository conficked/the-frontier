extends RefCounted
const Descriptor = preload("res://model/open_world_descriptor.gd")
const ACTORS := {
	"Orc": {"pack":"pack01-full", "actions":["Idle","Walk","Attack01","Attack02","Hurt","Death"]},
	"Skeleton": {"pack":"pack01-full", "actions":["Idle","Walk","Attack01","Attack02","Hurt","Death","Block","Summon"]},
	"Black Knight_A": {"pack":"pack02-full", "actions":["Idle","Walk","Attack01","Attack02","Attack03","Hurt","Death"]},
	"Demon_E": {"pack":"pack02-full", "actions":["Idle","Walk","Attack01","Attack02","Attack03","Hurt","Death"]}}
const STATES := {"idle":"Idle","run":"Walk","attack":"Attack01","hurt":"Hurt","death":"Death"}
static func slots(world: Dictionary) -> Array:
	var result := []
	# Flat walking banks and interior foundations; arrivals and ramp/platform edges are excluded.
	var placements := [[1024,"Orc","sentry","guard"],[2816,"Orc","roamer","patrol"],[5632,"Orc","lurker","idle"],[6656,"Orc","roamer","patrol"],[8704,"Skeleton","sentry","guard"],[13312,"Skeleton","roamer","patrol"],[15360,"Skeleton","lurker","idle"],[17408,"Skeleton","sentry","guard"],[19968,"Skeleton","roamer","patrol"],[23808,"Skeleton","lurker","idle"],[14592,"Black Knight_A","elite","guard"],[22272,"Black Knight_A","elite","patrol"],[15616,"Demon_E","set_piece","guard"],[22784,"Demon_E","boss","guard"]]
	for index in range(placements.size()):
		var p: Array = placements[index]
		var underground: bool = index in [10,12]
		var x: float = p[0]
		var y: float = 1500 if underground else Descriptor.surface_height(world,x)
		var role: String = p[2]
		result.append({"id":"continuous-v1:encounter:%02d"%index,"position":[x,y],"owner":Descriptor.chunk_at(world,Vector2(x,y)),"actor":p[1],"role":role,"behavior":p[3],"biome":"ossuary" if underground else ("verdant" if x<4096 else ("floodplain" if x<12288 else ("grave_march" if x<21504 else "keep"))),"faction":"orc" if p[1]=="Orc" else ("undead" if p[1]=="Skeleton" else "keep"),"bounds":[x-96,x+96],"patrol_radius":32.0,"aggro_x":150.0,"aggro_y":64.0,"leash_radius":96.0,"facing":-1.0,"health":240 if role=="boss" else (100 if role in ["elite","set_piece"] else 44),"renewable":role in ["sentry","roamer","lurker"],"catalog_hook":"phase-2","enabled":true})
	return result
static func path(actor: String, action: String) -> String:
	return "res://assets/ported/open-world/actors/"+ACTORS[actor].pack+"/"+actor+"/"+actor+"_"+action+".png"
static func validate(records: Variant, world: Dictionary) -> bool:
	# Exact generated schema rejects extra keys, hostile nested values and changed ownership/bounds.
	return records is Array and records == slots(world)
