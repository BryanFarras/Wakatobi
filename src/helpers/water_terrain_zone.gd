@tool
class_name WaterTerrainZone
extends Area2D

# ==============================================================================
# WaterTerrainZone — Drop-in Shore / Deep Water Zone for Auto-Surf & Kayak
# Automatically configures collision_layer = 2 and adds itself to "water" or
# "shore" group so Player's TerrainDetector detects it seamlessly.
# ==============================================================================

@export_enum("water", "shore") var zone_type: String = "water":
	set(value):
		zone_type = value
		_sync_zone_config()

func _ready() -> void:
	_sync_zone_config()

func _sync_zone_config() -> void:
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	if Engine.is_editor_hint():
		return
	remove_from_group("water")
	remove_from_group("shore")
	add_to_group(zone_type)
