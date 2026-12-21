@tool
class_name CommandRealmShift
extends EventCommand

@export var active: bool = true

func execute() -> Signal:
	GameplayManager.trigger_realm_shift(active)
	return Engine.get_main_loop().process_frame

func _to_string() -> String:
	return "Realm Shift: " + ("WALILLAH ON" if active else "NORMAL OFF")
