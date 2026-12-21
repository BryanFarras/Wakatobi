@tool
class_name CommandDiving
extends EventCommand

@export_file("*.tscn") var diving_scene_path: String = "res://src/minigames/diving/diving_game_level.tscn"

func execute() -> Signal:
	GameplayManager.start_diving(diving_scene_path)
	return Engine.get_main_loop().process_frame

func _to_string() -> String:
	return "Diving: " + diving_scene_path.get_file()
