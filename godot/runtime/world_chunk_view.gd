extends Node2D
const Catalog = preload("res://content/open_world/presentation_catalog.gd")
const Composition = preload("res://runtime/world_presentation.gd")
var descriptor: Dictionary
var static_builds := 0
var biome_fields: Array = []
var composition: Node2D
var seed := "cruel-world"

func setup(data: Dictionary, biomes: Array = []) -> void:
	descriptor=data
	biome_fields=biomes
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	composition=Composition.new()
	add_child(composition)
	composition.setup(data,biomes,seed)
	static_builds+=1

func blend_at(x: float) -> Color:
	return Catalog.palette(x,biome_fields)
