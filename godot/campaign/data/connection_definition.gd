extends RefCounted
const Record = preload("res://campaign/data/content_record.gd")
static func validate(record: Dictionary) -> Array[String]:
	return Record.validate(record, "connection", ["source", "destination", "source_anchor", "destination_anchor", "requirements", "directionality", "return_behavior", "fiction", "recovery", "critical", "cooldown", "suspension", "open_state", "map_visibility", "alternate_return"])
