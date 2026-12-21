class_name GameplayHelper
extends RefCounted

# ==============================================================================
# GameplayHelper — Clean Static Developer Facade for All Wakatobi Mechanics
# Use this from any script, dialogue, trigger, or debug tool instead of manually
# wiring multiple autoloads or instantiating minigame scenes by hand.
# ==============================================================================

## Starts the 2-stage Fishing minigame (Pre-Fishing depth hook -> Reeling).
## Optional `spawn_counts` overrides species counts, e.g. {"ikan_kakaktua": 3}.
static func start_pre_fishing(spawn_counts: Dictionary = {}) -> void:
	GameplayManager.start_pre_fishing(spawn_counts)

## Starts the Reeling fishing minigame directly without the Pre-Fishing depth phase.
static func start_fishing(difficulty: float = 1.0, reward_item_id: String = "ikan_kakaktua") -> void:
	GameplayManager.start_fishing(difficulty, reward_item_id)

## Starts the Cooking minigame overlay.
## Pass empty `dish_name` to show the dish selection screen.
## Set `require_ingredients = false` to allow free practice/testing without inventory checks.
static func start_cooking(dish_name: String = "", ingredients: Array = [], require_ingredients: bool = true) -> void:
	GameplayManager.start_cooking(dish_name, ingredients, require_ingredients)

## Transitions to the Diving level and automatically returns the player when finished.
static func start_diving(
	diving_scene_path: String = "res://src/minigames/diving/diving_game_level.tscn",
	return_scene: String = "",
	return_pos: Vector2 = Vector2.INF
) -> void:
	GameplayManager.start_diving(diving_scene_path, return_scene, return_pos)

## Completes the active diving run and returns the player to the previous scene.
static func finish_diving(success: bool = true, score: int = 0, items: Array = []) -> void:
	GameplayManager.finish_diving(success, score, items)

## Switches the active player's vehicle/mobility mode: "ON_FOOT", "BICYCLE", "KAYAK", or "DIVING".
static func set_vehicle(state_name: String) -> void:
	GameplayManager.transition_player_state(state_name)

## Sets global Wind Waker sailing wind direction and strength on the active player.
static func set_wind(direction: Vector2, strength: float) -> void:
	GameplayManager.set_wind(direction, strength)

## Opens the Wakatobi Almanac (Encyclopedia & Travel Diary) and locks player movement.
static func open_almanac() -> void:
	GameplayManager.open_almanac()

## Closes the Almanac if open.
static func close_almanac() -> void:
	GameplayManager.close_almanac()

## Toggles the Almanac open/closed.
static func toggle_almanac() -> void:
	GameplayManager.toggle_almanac()

## Unlocks a fauna or culture entry in the Almanac (e.g. "ikan_kakaktua", "dugong", "legenda_imbu").
static func unlock_almanac(entry_id: String) -> void:
	GameplayManager.unlock_almanac(entry_id)

## Unlocks a travel diary entry in the Almanac (e.g. "day1", "day2", "day3").
static func log_diary(diary_id: String) -> void:
	GameplayManager.log_diary(diary_id)

## Adds (or subtracts) Pesisir reputation points and updates reputation level.
static func add_reputation(points: float) -> void:
	GameplayManager.add_reputation(points)

## Toggles the Walillah Realm Shift on the active QuestWorldManager.
static func realm_shift(active: bool = true) -> void:
	GameplayManager.trigger_realm_shift(active)

## Adds `count` copies of `item_id` into Inventory (creates fallback ItemData if no .tres exists).
static func give_item(item_id: String, count: int = 1) -> int:
	return GameplayManager.give_item(item_id, count)

## Removes `count` copies of `item_id` from Inventory.
static func remove_item(item_id: String, count: int = 1) -> void:
	GameplayManager.remove_item(item_id, count)

## Returns true if Inventory holds at least `count` copies of `item_id`.
static func has_item(item_id: String, count: int = 1) -> bool:
	return GameplayManager.has_item(item_id, count)

## Accepts a registered quest from QuestData.available_quest by ID (e.g. "Napoleon_1", "Papan!").
static func accept_quest(quest_id: String) -> bool:
	return QuestData.accept_quest_by_id(quest_id)

## Attempts to complete an active quest using current Inventory items.
static func complete_quest(quest_id: String) -> bool:
	return QuestData.try_complete_quest(quest_id)

## Sets a boolean StoryState flag.
static func set_flag(flag_name: String, value: bool) -> void:
	StoryState.set_flag(flag_name, value)

## Reads a boolean StoryState flag.
static func get_flag(flag_name: String, default: bool = false) -> bool:
	return StoryState.get_flag(flag_name, default)

## Shows an on-screen toast notification.
static func notify(message: String, duration: float = 2.5) -> void:
	GameplayManager.show_notification(message, duration)

## Returns the currently active Player node.
static func get_player() -> CharacterBody2D:
	return PlayerManager.get_player()

## Toggles the in-game F1 Developer Helper Panel.
static func toggle_dev_panel() -> void:
	GameplayManager.toggle_dev_panel()
