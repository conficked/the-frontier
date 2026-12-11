extends RefCounted
const ROOT := "res://assets/ported/open-world/"
const Stream = preload("res://model/seed_stream.gd")
const LAYERS := {"far_background":-40,"midground":-20,"terrain":-5,"supports":-4,"decoration":-3,"foreground":5,"ambient":-2}
const ASSETS := {
	"tiles":"foreground/forest/Tiles.png", "trees":"foreground/forest/Dark-Tree.png",
	"rocks":"foreground/forest/Props-Rocks.png", "buildings":"foreground/forest/Buildings.png",
	"interior":"foreground/forest/Interior-01.png", "graves":"atmosphere/browser-alpha/graveyard-0.png",
	"cave":"atmosphere/browser-alpha/cave-0.png", "statue":"foreground/regions/statue.png",
	"cell":"foreground/regions/cell.png", "cupboard":"foreground/regions/cupboard.png",
	"water":"foreground/regions/water.png",
	"wyrdwood":"atmosphere/wyrdwood/01_the_eaves.png", "hollow":"atmosphere/wyrdwood/02_the_hollow.png",
	"riverwake":"atmosphere/riverwake/04_the_far_shore.png", "bank":"atmosphere/riverwake/01_the_bank.png",
	"moonwake":"atmosphere/moonwake/01_the_rise.png", "vigil":"atmosphere/moonwake/02_the_vigil.png",
	"ossuary":"atmosphere/ossuary/02_the_gallery.png", "throne":"atmosphere/ossuary/04_the_throne.png"}
const PALETTES := {"verdant":Color("819580"),"floodplain":Color("779b9e"),"grave_march":Color("77829c"),"keep":Color("968d86")}
static func weights(x: float, fields: Array) -> Dictionary:
	var result := {}
	for field in fields: result[field.id]=0.0
	for i in range(1,fields.size()):
		if x<=fields[i].center:
			var t:=clampf((x-fields[i-1].center)/float(fields[i].center-fields[i-1].center),0,1)
			result[fields[i-1].id]=1-t
			result[fields[i].id]=t
			return result
	result[fields[-1].id]=1.0
	return result
static func palette(x: float, fields: Array) -> Color:
	var color:=Color(0,0,0,1)
	var influence:=weights(x,fields)
	for id in influence:
		color.r+=PALETTES[id].r*influence[id]
		color.g+=PALETTES[id].g*influence[id]
		color.b+=PALETTES[id].b*influence[id]
	return color
static func module(seed: String, index: int) -> Dictionary:
	# One seed offset plus a cyclic family guarantees unlike adjacent silhouettes.
	var offset:=int(Stream.integer(seed,"presentation/silhouette",0)%3)
	var variant:=int(Stream.integer(seed,"presentation/detail",index)%7)
	return {"index":index,"x":index*384+96,"silhouette":posmod(index+offset,3),"variant":variant,"vista_variant":posmod(index+offset,2),"height":220+variant*17,"cue":posmod(index,4)}
static func wing(seed: String) -> int:
	return int(Stream.integer(seed,"presentation/keep-wing",0)%3)
static func atmosphere_sources(x: float, fields: Array) -> Dictionary:
	var w:=weights(x,fields)
	return {"wyrdwood":w.verdant,"riverwake":w.floodplain,"moonwake":w.grave_march}
