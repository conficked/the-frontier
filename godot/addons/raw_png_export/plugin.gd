@tool
extends EditorPlugin

var _export: RawPngExport


func _enter_tree() -> void:
	_export = RawPngExport.new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null


class RawPngExport extends EditorExportPlugin:
	func _get_name() -> String:
		return "RawPngExport"

	func _export_file(path: String, _type: String, _features: PackedStringArray) -> void:
		if path.begins_with("res://assets/") and path.ends_with(".png"):
			add_file(path, FileAccess.get_file_as_bytes(path), false)
