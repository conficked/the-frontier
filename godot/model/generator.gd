extends RefCounted
const Stream = preload("res://model/seed_stream.gd")
const Catalog = preload("res://model/catalog.gd")
const VERSION = "forest-sha256-v1"

static func generate(seed_text: String) -> Dictionary:
	var authored := Catalog.chunks()
	for i in range(authored.size() - 1, 0, -1):
		var j := Stream.integer(seed_text, "layout", i) % (i + 1)
		var swap: Dictionary = authored[i]
		authored[i] = authored[j]
		authored[j] = swap
	var offset := 0
	for i in range(authored.size()):
		var chunk: Dictionary = authored[i]
		chunk["id"] = "forest_%d" % i
		chunk["origin"] = [offset, 0]
		chunk["links"] = {"left": "forest_%d" % (i - 1) if i > 0 else "", "right": "forest_%d" % (i + 1) if i < 2 else ""}
		chunk["visual_stream"] = Stream.integer(seed_text, "scenery", i)
		offset += int(chunk.dimensions[0])
	return {"seed": seed_text, "generator_version": VERSION, "viewport": [960, 540], "entry": authored[0].id, "exit": authored[2].id, "chunks": authored, "dimensions": [offset, 600]}
