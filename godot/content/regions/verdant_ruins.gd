extends RefCounted
const Descriptor = preload("res://content/region_descriptor.gd")
const VERSION := "verdant-live-633a453-v1"
const PLATFORMS := [[160,464,224],[448,368,224],[768,448,256],[1120,400,224],[1456,304,224],[1744,448,256],[2672,448,224],[3008,400,224],[3472,464,192]]
const CLIMBS := [[272,464,96],[560,368,192],[1568,304,256],[3120,400,160]]
const HAZARDS := [[1024,544,64,16],[2048,544,64,16]]
const WATER := [[1280,548,400,12],[1920,548,360,12]]
const ZONES := [640,1840,3340]
const CHECKPOINTS := [96,1280,3024]
const BREAKABLES := [["vine",1180,18],["vine",2350,18],["urn",640,18]]

static func generate(seed_text: String) -> Dictionary:
	var region := {"id": "verdant_ruins", "width": 3840, "platforms": PLATFORMS, "climbs": CLIMBS, "hazards": HAZARDS, "water": WATER, "zones": ZONES, "checkpoints": CHECKPOINTS, "breakables": BREAKABLES, "discovery_x": 840, "objective_x": 2840, "areas": ["Ruined approach", "Flooded grove", "Overgrown sanctuary"]}
	return {"seed": seed_text, "generator_version": VERSION, "region": region, "entry": "verdant_0", "exit": "verdant_2", "dimensions": [3840,600], "chunks": Descriptor.chunks(region)}

static func progress() -> Dictionary:
	return {"checkpoint": 96, "wave": 1, "phase": "travel", "transition_ticks": 0, "spawn_ticks": 0, "spawned": 0, "clears": [], "boss": "unseen", "claims": [], "kill_claims": [], "mechanisms": [], "objective": false, "score": 0}
