extends RefCounted
const CampView = preload("res://runtime/camp_view.gd")
const Authored = preload("res://content/regions/verdant_ruins.gd")
var region_progress: Dictionary = {}
var seed := ""
var generator_version := ""
var location := "field"
var bound_rest := {"location": "field", "position": [80.0, 480.0], "id": ""}
var field_rest := [80.0, 480.0]
var last_field_position := [80.0, 480.0]
var active_chunk := "forest_0"
var claimed_landmarks: Array = []
var camp_state := {"visits": 0, "rests": 0, "conversations": 0}
var enemy_state: Array = []
var transition := {"target": "", "elapsed": 0.0, "midpoint": false, "cooldown": 0.0}

func setup(world: Dictionary, data: Dictionary = {}) -> void:
	region_progress = Authored.progress() if world.has("region") else {}
	seed = world.seed
	generator_version = world.generator_version
	field_rest = world.chunks[0].spawn.duplicate()
	last_field_position = field_rest.duplicate()
	bound_rest.position = field_rest.duplicate()
	active_chunk = world.entry
	if data.is_empty(): return
	if world.has("region"): region_progress = data.get("region_progress",region_progress).duplicate(true)
	location = data.get("location", "field")
	active_chunk = data.active_id
	claimed_landmarks = data.claimed_landmark_ids.duplicate()
	last_field_position = data.get("last_field_position", data.player_position).duplicate()
	field_rest = data.get("field_rest", field_rest).duplicate()
	bound_rest = data.get("bound_rest", bound_rest).duplicate(true)
	camp_state = data.get("camp_state", camp_state).duplicate(true)
	enemy_state = data.get("enemy_state", []).duplicate(true)
	if bound_rest.get("location") == "camp":
		bound_rest = {"location": "camp", "position": [CampView.HEARTH_APPROACH.x, CampView.HEARTH_APPROACH.y], "id": "camp_hearth"}
	if not data.has("schema_version"):
		for chunk in world.chunks:
			for marker in chunk.markers:
				if marker.kind == "landmark" and claimed_landmarks.has(marker.id):
					field_rest = [chunk.origin[0] + marker.position[0], 480.0]
					bound_rest = {"location": "field", "position": field_rest.duplicate(), "id": marker.id}

func snapshot(position: Vector2) -> Dictionary:
	return {"schema_version": 4 if not region_progress.is_empty() else 3, "seed": seed, "generator_version": generator_version,
		"player_position": [position.x, position.y], "active_id": active_chunk,
		"claimed_landmark_ids": claimed_landmarks.duplicate(), "location": location,
		"bound_rest": bound_rest.duplicate(true), "field_rest": field_rest.duplicate(),
		"last_field_position": last_field_position.duplicate(), "camp_state": camp_state.duplicate(true),
		"enemy_state": enemy_state.duplicate(true), "region_progress": region_progress.duplicate(true)}

