extends Node

signal state_changed(key: StringName, value: Variant)

var flags: Dictionary = {}
var variables: Dictionary = {}
var _builtin_properties: Dictionary = {}

func _ready() -> void:
	for prop in get_property_list():
		_builtin_properties[prop.name] = true

func set_flag(name: String, value: bool) -> void:
	flags[name] = value
	state_changed.emit(StringName(name), value)

func get_flag(name: String, default: bool = false) -> bool:
	return flags.get(name, default)

func set_variable(name: String, value: Variant) -> void:
	variables[name] = value
	state_changed.emit(StringName(name), value)

func get_variable(name: String, default: Variant = null) -> Variant:
	return variables.get(name, default)

func reset() -> void:
	flags.clear()
	variables.clear()

const SAVE_PATH := "user://wakatobi_save.json"


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game(scene_path: String = "res://src/world/school/class_2A.tscn", spawn_pos: Vector2 = Vector2(415, 256)) -> bool:
	var payload := {
		"scene_path": scene_path,
		"spawn_x": spawn_pos.x,
		"spawn_y": spawn_pos.y,
		"flags": flags,
		"variables": variables,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	return true


func load_game() -> Dictionary:
	if not has_save():
		return {}
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary):
		return {}
	load_state(parsed)
	return parsed


func get_state() -> Dictionary:
	return {
		"flags": flags,
		"variables": variables
	}

func load_state(data: Dictionary) -> void:
	if data.has("flags") and data["flags"] is Dictionary:
		flags = data["flags"]
	if data.has("variables") and data["variables"] is Dictionary:
		variables = data["variables"]

# --- Dynamic Property Support ---
# This allows StoryState.some_flag = true, and if StoryState.some_flag: ...
# Note: Undefined properties return false by default.

func _get(property: StringName) -> Variant:
	if _builtin_properties.has(property):
		return null
	var prop_str = str(property)
	if flags.has(prop_str):
		return flags[prop_str]
	if variables.has(prop_str):
		return variables[prop_str]
	# Safe fallback for booleans
	return false

func _set(property: StringName, value: Variant) -> bool:
	if _builtin_properties.has(property):
		return false
	var prop_str = str(property)
	if typeof(value) == TYPE_BOOL:
		flags[prop_str] = value
		state_changed.emit(property, value)
		return true
	else:
		variables[prop_str] = value
		state_changed.emit(property, value)
		return true
