extends RefCounted
static func plain(value: Variant) -> bool:
	if value is Dictionary:
		for key in value:
			if not key is String or not plain(value[key]): return false
		return true
	if value is Array:
		for entry in value:
			if not plain(entry): return false
		return true
	return value == null or value is String or value is bool or value is int or (value is float and is_finite(value))
static func valid_id(value: Variant, domain: String = "") -> bool:
	if not value is String: return false
	var expression := RegEx.new()
	expression.compile("^[a-z][a-z0-9_]*(\\.[a-z][a-z0-9_]*)+$")
	return expression.search(value) != null and (domain == "" or value.begins_with(domain + "."))
static func validate(record: Dictionary, domain: String, fields: Array) -> Array[String]:
	var errors: Array[String] = []
	if not plain(record): errors.append("Noncanonical value")
	if not valid_id(record.get("id"), domain): errors.append("Malformed ID")
	if record.get("schema_version") != 1 or record.get("content_version") != 1: errors.append("Unsupported version")
	for field in fields:
		if not record.has(field): errors.append("Missing " + field)
	var types := {
		"region":{"rest_points":TYPE_ARRAY,"tags":TYPE_ARRAY,"main_objective":TYPE_STRING,"crossing_unlocks":TYPE_ARRAY,"map":TYPE_DICTIONARY,"name":TYPE_STRING,"role":TYPE_STRING,"order":TYPE_INT,"areas":TYPE_ARRAY,"connections":TYPE_ARRAY,"music":TYPE_STRING,"ambience":TYPE_STRING,"completion":TYPE_DICTIONARY,"save_fields":TYPE_ARRAY},
		"area":{"rest_points":TYPE_ARRAY,"hazards":TYPE_ARRAY,"navigation":TYPE_DICTIONARY,"region":TYPE_STRING,"class":TYPE_STRING,"scene":TYPE_STRING,"anchors":TYPE_DICTIONARY,"bounds":TYPE_ARRAY,"recovery":TYPE_STRING,"encounters":TYPE_ARRAY,"discoveries":TYPE_ARRAY,"route_tags":TYPE_ARRAY},
		"connection":{"suspension":TYPE_DICTIONARY,"open_state":TYPE_STRING,"map_visibility":TYPE_STRING,"alternate_return":TYPE_STRING,"source":TYPE_STRING,"destination":TYPE_STRING,"source_anchor":TYPE_STRING,"destination_anchor":TYPE_STRING,"requirements":TYPE_ARRAY,"directionality":TYPE_STRING,"return_behavior":TYPE_STRING,"fiction":TYPE_STRING,"recovery":TYPE_STRING,"critical":TYPE_BOOL},
		"quest":{"class":TYPE_STRING,"prerequisites":TYPE_ARRAY,"objectives":TYPE_ARRAY,"rewards":TYPE_ARRAY,"states":TYPE_ARRAY,"affected":TYPE_ARRAY},
		"item":{"category":TYPE_STRING,"acquisition":TYPE_ARRAY,"use":TYPE_ARRAY,"stack_limit":TYPE_INT,"properties":TYPE_DICTIONARY},
		"npc":{"name":TYPE_STRING,"area":TYPE_STRING,"anchor":TYPE_STRING,"roles":TYPE_ARRAY,"services":TYPE_ARRAY,"quests":TYPE_ARRAY,"actions":TYPE_DICTIONARY,"save_fields":TYPE_ARRAY},
		"encounter":{"area":TYPE_STRING,"actors":TYPE_ARRAY,"actions":TYPE_DICTIONARY,"bounds":TYPE_ARRAY,"activation":TYPE_STRING,"bypass":TYPE_BOOL,"renewal":TYPE_STRING,"rewards":TYPE_ARRAY,"boss":TYPE_BOOL,"save_fields":TYPE_ARRAY}}
	for field in types[domain]:
		if typeof(record.get(field)) != types[domain][field]: errors.append("Wrong field type " + field)
	var references := {"region":["areas","connections"],"area":["encounters","discoveries"],"connection":["requirements"],"quest":["prerequisites","affected"],"item":["acquisition","use"],"npc":["services","quests"],"encounter":["rewards"]}
	for field in references[domain]:
		if record.get(field) is Array:
			for ref in record[field]:
				if not valid_id(ref): errors.append("Malformed reference " + field)
	if domain == "connection" and (not (record.get("cooldown") is float or record.get("cooldown") is int) or record.get("cooldown",0) <= 0): errors.append("Invalid cooldown")
	if domain in ["area","encounter"]:
		var bounds: Variant = record.get("bounds")
		if not bounds is Array or bounds.size() != 4: errors.append("Invalid bounds")
		else:
			for number in bounds:
				if not (number is int or number is float): errors.append("Invalid bounds number")
	if domain == "area" and record.get("anchors") is Dictionary:
		for anchor in record.anchors:
			var pair: Variant = record.anchors[anchor]
			if not pair is Array or pair.size() != 2: errors.append("Invalid anchor pair")
			else:
				for number in pair:
					if not (number is int or number is float): errors.append("Invalid anchor number")
	return errors
