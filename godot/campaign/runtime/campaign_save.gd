extends RefCounted
const State = preload("res://campaign/runtime/campaign_state.gd")
const Store = preload("res://model/save_store.gd")
const PATH := "user://authored_frontier_campaign_v1.json"
const BLOCKED_MESSAGE := "Save unavailable during transition/combat death"
const SCHEMA_MESSAGE := "Save rejected: campaign schema invalid"
enum Kind { WRITTEN, BLOCKED, REJECTED, FAILED }
class Outcome:
	var kind: int
	var error: Error
	var snapshot: Dictionary = {}
	var message: String = ""
static func read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if State.validate(parsed) else {}
static func read(path: String = PATH) -> Dictionary:
	var primary := read_file(path)
	return primary if not primary.is_empty() else read_file(Store.backup_path(path))
static func write(state: Dictionary, path: String = PATH) -> Error:
	if not State.validate(state): return ERR_INVALID_DATA
	if path == Store.PATH or not path.get_file().begins_with("authored_frontier_campaign_v1"): return ERR_INVALID_PARAMETER
	return Store.write_physical(state,path,not read_file(path).is_empty(),true)
static func commit(snapshot: Dictionary, path: String = PATH) -> Outcome:
	var outcome := Outcome.new()
	if snapshot.is_empty():
		outcome.kind = Kind.BLOCKED
		outcome.error = ERR_INVALID_DATA
		outcome.message = BLOCKED_MESSAGE
		return outcome
	outcome.error = write(snapshot, path)
	if outcome.error == OK:
		outcome.kind = Kind.WRITTEN
		outcome.snapshot = snapshot.duplicate(true)
		return outcome
	if outcome.error == ERR_INVALID_DATA:
		outcome.kind = Kind.REJECTED
		outcome.message = SCHEMA_MESSAGE
		return outcome
	outcome.kind = Kind.FAILED
	outcome.message = "Save failed: %s" % error_string(outcome.error)
	return outcome
