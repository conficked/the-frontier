extends RefCounted
const Record = preload("res://campaign/data/content_record.gd")
static func validate(record: Dictionary) -> Array[String]:
	return Record.validate(record, "region", ["name", "role", "order", "areas", "connections", "music", "ambience", "completion", "save_fields", "rest_points", "tags", "main_objective", "crossing_unlocks", "map"])
