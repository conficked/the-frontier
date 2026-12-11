extends RefCounted
const Record = preload("res://campaign/data/content_record.gd")
static func validate(record: Dictionary) -> Array[String]:
	var errors := Record.validate(record, "item", ["category","acquisition","use","stack_limit","properties"])
	if not errors.is_empty(): return errors
	var properties: Dictionary = record.properties
	var required := {
		"equipment":{"slot":TYPE_STRING,"classes":TYPE_ARRAY,"mechanics":TYPE_DICTIONARY,"upgrades":TYPE_ARRAY,"duplicates":TYPE_STRING,"storage":TYPE_STRING,"tradeoff":TYPE_STRING},
		"consumable":{"context":TYPE_STRING,"effect":TYPE_DICTIONARY,"duration":TYPE_INT,"invalid_use":TYPE_STRING},
		"material":{"renewable":TYPE_BOOL,"unique":TYPE_BOOL},
		"key_item":{"retain":TYPE_BOOL,"duplicate_prevention":TYPE_BOOL},
		"lore":{"text_key":TYPE_STRING,"tags":TYPE_ARRAY,"interpretation":TYPE_STRING}}
	if not required.has(record.category):
		errors.append("Unknown item category")
		return errors
	for field in required[record.category]:
		if typeof(properties.get(field)) != required[record.category][field]: errors.append("Invalid item property " + field)
	return errors
