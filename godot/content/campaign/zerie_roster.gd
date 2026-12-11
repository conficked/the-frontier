extends RefCounted
const SCALE := 2.0
const NPCS := [
	{"id":"npc.refuge.mara","actor":"Swordsman","name":"Mara · Quartermaster","anchor":"quartermaster","position":Vector2(1300,480)},
	{"id":"npc.refuge.iren","actor":"Priest","name":"Iren · Healer","anchor":"healer","position":Vector2(1510,480)},
	{"id":"npc.refuge.fenn","actor":"Archer","name":"Fenn · Woodland Scout","anchor":"scout","position":Vector2(920,480)}]
const ORCS := [
	{"id":"encounter.woodland.road_patrol","actor":"Orc","position":Vector2(780,382),"bounds":Vector2(758,809)},
	{"id":"encounter.woodland.ridge_guard","actor":"Armored Orc","position":Vector2(1183,286),"bounds":Vector2(1168,1192)}]
const ALPHA_ORCS := [
	{"id":"encounter.woodland.road_patrol","actor":"Orc","position":Vector2(812,376),"bounds":Vector2(660,940)},
	{"id":"encounter.woodland.ridge_guard","actor":"Armored Orc","position":Vector2(1260,248),"bounds":Vector2(1225,1475)}]
const WOODLAND_RESERVED := {"Elite Orc":"optional woodland elite", "Orc rider":"woodland mounted pursuit", "Mushroom":"Spore Sovereign / eventual woodland boss"}
# Full pack01/pack02 identities and reservations live in the provisioned provenance roster.
# Skeleton family is reserved for castle areas. Inferno placement remains undecided
# beyond the existing Cinder Dominion baseline, rather than inventing another region.
