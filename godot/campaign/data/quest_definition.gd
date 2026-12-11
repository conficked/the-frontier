extends RefCounted
const Record = preload("res://campaign/data/content_record.gd")
static func validate(record: Dictionary) -> Array[String]:
	return Record.validate(record, "quest", ["class", "prerequisites", "objectives", "rewards", "states", "affected"])
