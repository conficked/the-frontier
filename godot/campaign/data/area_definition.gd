extends RefCounted
const Record = preload("res://campaign/data/content_record.gd")
static func validate(record: Dictionary) -> Array[String]:
	return Record.validate(record, "area", ["region", "class", "scene", "anchors", "bounds", "recovery", "encounters", "discoveries", "route_tags", "rest_points", "hazards", "navigation"])
