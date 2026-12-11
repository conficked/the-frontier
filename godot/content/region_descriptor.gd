extends RefCounted

# Authored geometry shares the streaming contract, not procedural placement policy.
static func chunks(region: Dictionary) -> Array:
	var result: Array = []
	for i in range(3):
		var start := i * 1280
		var collision: Array = [{"rect": [0, 560, 1280, 40]}]
		for p in region.platforms:
			var left := maxi(start, p[0])
			var right := mini(start + 1280, p[0] + p[2])
			if right > left: collision.append({"rect": [left - start, p[1], right - left, 16], "one_way": true})
		var markers: Array = []
		for x in region.checkpoints:
			if x >= start and x < start + 1280:
				markers.append(landmark("stone_%d" % x, "Mourning Stone", x - start, 560))
		result.append({"id": "verdant_%d" % i, "origin": [start, 0], "dimensions": [1280, 600], "spawn": [96, 560], "title": region.areas[i], "collision": collision, "markers": markers, "authored": true})
	return result

static func landmark(id: String, title: String, x: float, feet: float) -> Dictionary:
	return {"id": id, "kind": "landmark", "title": title, "position": [x, feet]}
