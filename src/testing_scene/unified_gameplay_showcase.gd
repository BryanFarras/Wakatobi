extends "res://src/systems/quests/quest_world_manager.gd"

const GameplayHelper = preload("res://src/helpers/gameplay_helper.gd")
const CommandFishing = preload("res://src/modular_component/events/commands/fishing_command.gd")
const CommandCooking = preload("res://src/modular_component/events/commands/cooking_command.gd")
const CommandDiving = preload("res://src/modular_component/events/commands/diving_command.gd")
const CommandSetVehicle = preload("res://src/modular_component/events/commands/vehicle_command.gd")
const CommandAlmanac = preload("res://src/modular_component/events/commands/almanac_command.gd")
const CommandRealmShift = preload("res://src/modular_component/events/commands/realm_shift_command.gd")
const CommandInventory = preload("res://src/modular_component/events/commands/inventory_command.gd")

# ==============================================================================
# unified_gameplay_showcase.gd — Playable Hub + Automated Unified Test Suite
# Combines Walk/Bike/Kayak + Auto-Surf + Wind, Fishing (2-stage + Reel),
# Cooking, Diving, Almanac, QuestData, Inventory, EventCommands, & Realm Shift.
# ==============================================================================

@onready var spawn_point: Marker2D = $SpawnPoint

func _ready() -> void:
	super._ready()
	if not PlayerManager.get_player() or not is_instance_valid(PlayerManager.get_player()):
		PlayerManager.spawn(self, spawn_point.global_position)

	if DisplayServer.get_name() == "headless" or "--test" in OS.get_cmdline_args():
		_run_unified_tests()

func _run_unified_tests() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	print("[Unified Gameplay Test] Starting unified integration checks...")

	# 1. Unified Player + Vehicle + Wind checks
	var player = GameplayHelper.get_player()
	assert(player != null and is_instance_valid(player), "Player should spawn at SpawnPoint")
	assert(player.get_travel_state_name() == "ON_FOOT", "Initial travel state should be ON_FOOT")

	GameplayHelper.set_vehicle("BICYCLE")
	assert(player.get_travel_state_name() == "BICYCLE", "Player should switch to BICYCLE")

	GameplayHelper.set_vehicle("KAYAK")
	assert(player.get_travel_state_name() == "KAYAK", "Player should switch to KAYAK")
	GameplayHelper.set_wind(Vector2(0, 1), 90.0)
	assert(is_equal_approx(player.wind_strength, 90.0), "Wind strength should update to 90.0")

	GameplayHelper.set_vehicle("ON_FOOT")
	assert(player.get_travel_state_name() == "ON_FOOT", "Player should return to ON_FOOT")
	print("[Unified Gameplay Test] Test 1: Unified Player, Vehicle & Wind PASSED")

	# 2. Fishing 2-Stage (Pre-Fishing SubViewport -> Fishing Minigame -> Inventory & Almanac)
	Inventory.clear_all()
	StoryState.reset()
	QuestData.reset_all()

	var fishing_results: Array = []
	var fish_conn = func(success: bool, item_id: String):
		fishing_results.append({"success": success, "item_id": item_id})
	GameplayManager.fishing_completed.connect(fish_conn)

	GameplayHelper.start_pre_fishing({"ikan_kakaktua": 1})
	await get_tree().process_frame
	assert(GameplayManager.is_minigame_active == true, "Pre-fishing overlay should be active")
	var pre_level = GameplayManager._active_overlay.find_child("PreFishingLevel", true, false)
	assert(pre_level != null, "PreFishingLevel should instantiate inside SubViewport")
	pre_level.fish_hooked.emit("ikan_kakaktua", 1.2)
	await get_tree().process_frame

	var reel_ui = GameplayManager._active_overlay.find_child("FishingMinigame", true, false)
	assert(reel_ui != null, "FishingMinigame should open automatically when fish is hooked")
	reel_ui.end_game(true)
	await get_tree().process_frame

	assert(fishing_results.size() == 1 and fishing_results[0]["success"] == true, "fishing_completed(true) should emit")
	assert(GameplayHelper.has_item("ikan_kakaktua", 1), "Inventory should contain caught ikan_kakaktua")
	assert(StoryState.get_flag("almanac_ikan_kakaktua_unlocked") == true, "Almanac entry for ikan_kakaktua should unlock")
	assert(GameplayManager.is_minigame_active == false, "Minigame overlay should clean up")
	assert(player.is_interacting == false, "Player should unlock after fishing")
	GameplayManager.fishing_completed.disconnect(fish_conn)
	print("[Unified Gameplay Test] Test 2: 2-Stage Fishing -> Inventory -> Almanac PASSED")

	# 3. Cooking Minigame (Missing ingredient rejection + Success reward & diary)
	var cooking_results: Array = []
	var cook_conn = func(success: bool, dish: String):
		cooking_results.append({"success": success, "dish": dish})
	GameplayManager.cooking_completed.connect(cook_conn)

	# Missing ingredients check
	GameplayHelper.start_cooking("Sup Parende", ["ikan_kakaktua", "bawang", "serai", "cabai"], true)
	await get_tree().process_frame
	assert(cooking_results.size() == 1 and cooking_results[0]["success"] == false, "Cooking should fail when ingredients are missing")
	assert(GameplayManager.is_minigame_active == false, "Cooking overlay should not open when ingredients missing")

	# Provide missing ingredients & cook successfully
	GameplayHelper.give_item("bawang", 1)
	GameplayHelper.give_item("serai", 1)
	GameplayHelper.give_item("cabai", 1)
	GameplayHelper.start_cooking("Sup Parende", ["ikan_kakaktua", "bawang", "serai", "cabai"], true)
	await get_tree().process_frame
	var cook_ui = GameplayManager._active_overlay.find_child("CookingSystem", true, false)
	assert(cook_ui != null, "CookingSystem overlay should instantiate")
	cook_ui.dish_cooked.emit("Sup Parende Kakaktua", 95.0)
	await get_tree().process_frame

	assert(cooking_results.size() == 2 and cooking_results[1]["success"] == true, "Cooking should succeed with score > 70")
	assert(not GameplayHelper.has_item("bawang", 1), "Used ingredients should be consumed")
	assert(GameplayHelper.has_item("sup_parende", 1), "Cooked sup_parende should be added to inventory")
	assert(StoryState.get_flag("diary_day2_unlocked") == true, "Cooking should unlock diary_day2_unlocked")
	assert(float(StoryState.get_variable("reputation_points", 0.0)) > 65.0, "Reputation points should increase")
	GameplayManager.cooking_completed.disconnect(cook_conn)
	print("[Unified Gameplay Test] Test 3: Cooking Validation, Rewards & Diary PASSED")

	# 4. Almanac Open / Refresh / Close
	GameplayHelper.open_almanac()
	await get_tree().process_frame
	assert(GameplayManager.is_almanac_open() == true, "Almanac should be open")
	assert(player.is_interacting == true, "Player should be locked while Almanac is open")
	GameplayHelper.close_almanac()
	await get_tree().process_frame
	assert(GameplayManager.is_almanac_open() == false, "Almanac should close cleanly")
	assert(player.is_interacting == false, "Player should unlock when Almanac closes")
	print("[Unified Gameplay Test] Test 4: Almanac Open & Close PASSED")

	# 5. Realm Shift
	GameplayHelper.realm_shift(true)
	assert(is_realm_shifted == true, "Realm shift should activate")
	GameplayHelper.realm_shift(false)
	assert(is_realm_shifted == false, "Realm shift should deactivate")
	print("[Unified Gameplay Test] Test 5: Walillah Realm Shift PASSED")

	# 6. Fixed QuestData Resource Loading & Completion
	assert(GameplayHelper.accept_quest("Napoleon_1") == true, "QuestData.accept_quest_by_id('Napoleon_1') should succeed")
	assert(QuestData.get_quest_status("Napoleon_A") == "active", "Napoleon_A should be active")
	print("[Unified Gameplay Test] Test 6: QuestData Fixed Paths & Accept PASSED")

	# 7. Diving Loot & Scene Verification
	var dive_scene = load("res://src/minigames/diving/diving_game_level.tscn") as PackedScene
	assert(dive_scene != null, "Diving level scene should load cleanly")
	var dive_results: Array = []
	var dive_conn = func(success: bool, score: int, items: Array):
		dive_results.append({"success": success, "score": score, "items": items})
	GameplayManager.diving_completed.connect(dive_conn)
	GameplayManager._diving_return_scene = "" # Avoid async scene switch during test shutdown
	GameplayHelper.finish_diving(true, 500, [{"id": "golden_pearl", "name": "Golden Pearl", "weight": 1.0, "value": 800}])
	await get_tree().process_frame
	assert(dive_results.size() == 1 and dive_results[0]["success"] == true, "diving_completed signal should fire")
	assert(int(StoryState.get_variable("coins", 0)) == 500, "Coins should increase by diving score")
	assert(GameplayHelper.has_item("golden_pearl", 1), "Collected diving item should be added to Inventory")
	GameplayManager.diving_completed.disconnect(dive_conn)
	print("[Unified Gameplay Test] Test 7: Diving Rewards & Scene Load PASSED")

	# 8. All 7 New EventCommand Classes
	var cmds: Array[EventCommand] = [
		CommandFishing.new(),
		CommandCooking.new(),
		CommandDiving.new(),
		CommandSetVehicle.new(),
		CommandAlmanac.new(),
		CommandRealmShift.new(),
		CommandInventory.new()
	]
	for cmd in cmds:
		assert(not str(cmd).is_empty(), "EventCommand _to_string should return non-empty label")
	cmds[6].action = CommandInventory.InventoryAction.ADD
	cmds[6].item_id = "mutiara_wakatobi"
	cmds[6].quantity = 2
	await cmds[6].execute()
	assert(GameplayHelper.has_item("mutiara_wakatobi", 2), "CommandInventory should add items to Inventory")
	print("[Unified Gameplay Test] Test 8: New Event Commands Instantiation & Execution PASSED")

	# 9. World Prefab Helpers (GameplayTrigger & WaterTerrainZone)
	var shore_zone = $TerrainZones/ShoreZone
	var water_zone = $TerrainZones/WaterZone
	assert(shore_zone.is_in_group("shore"), "ShoreZone should auto-register to 'shore' group")
	assert(water_zone.is_in_group("water"), "WaterZone should auto-register to 'water' group")
	var fishing_trigger = $Triggers/FishingPierTrigger
	assert(fishing_trigger.collision_layer == 2, "GameplayTrigger should use interaction layer 2")
	print("[Unified Gameplay Test] Test 9: World Prefab Helpers (GameplayTrigger & WaterTerrainZone) PASSED")

	print("[Unified Gameplay Test] ALL TESTS PASSED SUCCESSFULLY!")
	get_tree().quit(0)
