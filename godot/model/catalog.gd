extends RefCounted

static func chunks() -> Array:
	return [
		make_chunk("ashen_gate", "Ashen Gate", 1280, [{"rect": [390, 400, 150, 18]}], "landmark", "The Mourning Stone", 710),
		make_chunk("thorn_watch", "Thorn Watch", 1440, [{"rect": [480, 390, 180, 18]}, {"rect": [950, 410, 140, 18]}], "encounter", "Silent Watchers", 800),
		make_chunk("hollow_roots", "Hollow Roots", 1360, [{"rect": [320, 405, 160, 18]}], "dungeon", "Rootbound Crypt", 930)
	]

static func make_chunk(id: String, title: String, width: int, platforms: Array, kind: String, marker_title: String, x: int) -> Dictionary:
	var geometry := [{"rect": [0, 480, width, 120]}]
	geometry.append_array(platforms)
	return {
		"catalog_id": id, "title": title, "dimensions": [width, 600],
		"biome_tags": ["forest", "surface", "dark_fantasy"],
		"collision": geometry,
		"spawn": [80, 458],
		"passages": {"left": {"position": [32, 458], "type": "forest_path"}, "right": {"position": [width - 32, 458], "type": "forest_path"}},
		"markers": [{"id": id + "_marker", "kind": kind, "title": marker_title, "position": [x, 458]}]
	}
