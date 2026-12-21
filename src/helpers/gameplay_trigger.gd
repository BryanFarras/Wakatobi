@tool
class_name GameplayTrigger
extends Interactable

const GameplayHelper = preload("res://src/helpers/gameplay_helper.gd")

# ==============================================================================
# GameplayTrigger — Universal Inspector-Configured World Interaction Station
# Drop onto any map/scene to wire Fishing, Cooking, Diving, Vehicles, Almanac,
# Realm Shift, Item Grants, or Scene Transfers without writing custom scripts.
# ==============================================================================

enum ActionType {
	PRE_FISHING,
	DIRECT_FISHING,
	COOKING,
	DIVING,
	VEHICLE_SWITCH,
	OPEN_ALMANAC,
	REALM_SHIFT,
	GIVE_ITEM,
	SCENE_TRANSFER
}

enum VehicleChoice { ON_FOOT, BICYCLE, KAYAK }

@export var action_type: ActionType = ActionType.PRE_FISHING:
	set(value):
		action_type = value
		notify_property_list_changed()

@export_group("Conditions & Behavior")
@export var required_flag: String = ""
@export var one_shot: bool = false
@export var trigger_on_touch: bool = false

@export_group("Fishing Settings")
@export var fishing_difficulty: float = 1.0
@export var fishing_reward_item_id: String = "ikan_kakaktua"

@export_group("Cooking Settings")
@export var cooking_dish_name: String = "Sup Parende"
@export var cooking_ingredients: PackedStringArray = PackedStringArray(["ikan_kakaktua", "bawang", "serai", "cabai"])
@export var cooking_require_ingredients: bool = true

@export_group("Diving Settings")
@export_file("*.tscn") var diving_scene_path: String = "res://src/minigames/diving/diving_game_level.tscn"

@export_group("Vehicle Settings")
@export var vehicle_state: VehicleChoice = VehicleChoice.KAYAK

@export_group("Realm Shift Settings")
@export var realm_shift_toggle: bool = true
@export var realm_shift_value: bool = true

@export_group("Give Item Settings")
@export var give_item_ids: PackedStringArray = PackedStringArray(["ikan_kakaktua"])
@export var give_item_count: int = 1

@export_group("Scene Transfer Settings")
@export_file("*.tscn") var target_scene_path: String = ""
@export var target_door_id: String = ""

var _consumed: bool = false

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	if Engine.is_editor_hint():
		return
	if interactable_name.is_empty():
		interactable_name = ActionType.keys()[action_type].replace("_", " ").capitalize()
	interact = _on_interact
	if trigger_on_touch:
		body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if trigger_on_touch and (body.is_in_group("player") or body.name == "Player"):
		_on_interact()

func is_condition_satisfied() -> bool:
	if _consumed:
		return false
	var clean_flag = required_flag.strip_edges()
	if not clean_flag.is_empty():
		return StoryState.get_flag(clean_flag)
	return true

func _on_interact() -> void:
	if not is_condition_satisfied():
		GameplayHelper.notify("Syarat belum terpenuhi (%s)." % required_flag)
		return

	match action_type:
		ActionType.PRE_FISHING:
			GameplayHelper.start_pre_fishing()
		ActionType.DIRECT_FISHING:
			GameplayHelper.start_fishing(fishing_difficulty, fishing_reward_item_id)
		ActionType.COOKING:
			var ings: Array = []
			for s in cooking_ingredients:
				ings.append(s)
			GameplayHelper.start_cooking(cooking_dish_name, ings, cooking_require_ingredients)
		ActionType.DIVING:
			GameplayHelper.start_diving(diving_scene_path)
		ActionType.VEHICLE_SWITCH:
			var state_str = VehicleChoice.keys()[vehicle_state]
			GameplayHelper.set_vehicle(state_str)
		ActionType.OPEN_ALMANAC:
			GameplayHelper.open_almanac()
		ActionType.REALM_SHIFT:
			var target_val = realm_shift_value
			if realm_shift_toggle and GameplayManager.quest_world_manager:
				target_val = not GameplayManager.quest_world_manager.is_realm_shifted
			GameplayHelper.realm_shift(target_val)
		ActionType.GIVE_ITEM:
			var given_names: Array[String] = []
			for item_id in give_item_ids:
				GameplayHelper.give_item(item_id, give_item_count)
				given_names.append(item_id)
			GameplayHelper.notify("Dapat item: %s" % ", ".join(given_names))
		ActionType.SCENE_TRANSFER:
			if not target_scene_path.is_empty():
				if not target_door_id.is_empty():
					SceneManager.go_to_door(target_scene_path, target_door_id)
				else:
					SceneManager.go_to_scene_raw(target_scene_path)

	if one_shot:
		_consumed = true
		status = "Selesai"
