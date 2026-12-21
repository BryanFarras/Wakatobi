@tool
class_name CommandSetVehicle
extends EventCommand

enum VehicleMode { ON_FOOT, BICYCLE, KAYAK }

@export var target_state: VehicleMode = VehicleMode.ON_FOOT
@export var override_wind: bool = false
@export var wind_direction: Vector2 = Vector2.RIGHT
@export var wind_strength: float = 65.0

func execute() -> Signal:
	GameplayManager.transition_player_state(VehicleMode.keys()[target_state])
	if override_wind:
		GameplayManager.set_wind(wind_direction, wind_strength)
	return Engine.get_main_loop().process_frame

func _to_string() -> String:
	return "Set Vehicle: " + VehicleMode.keys()[target_state]
