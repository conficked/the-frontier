extends RefCounted
const Record = preload("res://campaign/data/content_record.gd")
static func validate(record: Dictionary) -> Array[String]:
	return Record.validate(record, "encounter", ["area", "actors", "actions", "bounds", "activation", "bypass", "renewal", "rewards", "boss", "save_fields"])
