extends Node

# ==============================================================================
# GameplayManager.gd — Centralized Global Gameplay Coordinator (Autoload Singleton)
# Unifies Fishing (Pre-Fishing + Reel), Diving, Cooking, Vehicles/Wind, Almanac,
# Quest, Realm Shift, Inventory, Notifications, and Developer Helper Panel.
# ==============================================================================

# Bridges to global systems / autoloads
var InventorySystem: LocalInventorySystem = null
var QuestSystem: LocalQuestSystem = null
var AlmanacSystem: LocalAlmanacSystem = null

# Custom gameplay signals for quest and trigger tracking
signal fishing_completed(success: bool, item_id: String)
signal cooking_completed(success: bool, dish_name: String)
signal kayak_chase_completed(success: bool)
signal diving_completed(success: bool, score: int, collected_items: Array)
signal realm_shifted(active: bool)
signal almanac_toggled(is_open: bool)
signal vehicle_state_changed(new_state: String)
signal gameplay_notification(message: String)

# Scene & state tracking
var quest_world_manager: Node = null
var is_minigame_active: bool = false

var _active_overlay: Node = null
var _almanac_canvas: CanvasLayer = null
var _almanac_ui: Control = null
var _toast_canvas: CanvasLayer = null
var _toast_label: Label = null
var _toast_panel: PanelContainer = null
var _toast_tween: Tween = null
var _dev_panel: CanvasLayer = null
var _objective_canvas: CanvasLayer = null
var _objective_panel: PanelContainer = null
var _objective_label: Label = null
var _banner_canvas: CanvasLayer = null
var _banner_title: Label = null
var _banner_subtitle: Label = null
var _manuscript_canvas: CanvasLayer = null
var _manuscript_title: Label = null
var _manuscript_body: Label = null
var _manuscript_badge_box: HBoxContainer = null
var _manuscript_menu_btn: Button = null
var _manuscript_on_closed: Callable = Callable()

var _diving_return_scene: String = ""
var _diving_return_pos: Vector2 = Vector2.INF
var _is_diving: bool = false

# ==============================================================================
# Local Bridges
# ==============================================================================

class LocalInventorySystem:
	var parent: Node

	func _init(p: Node) -> void:
		parent = p

	var slots: Array:
		get:
			var inv = parent.get_node_or_null("/root/Inventory")
			if inv:
				return inv.slots
			return []

	func add_item(item_id: String) -> bool:
		var inv = parent.get_node_or_null("/root/Inventory")
		if inv:
			var path = "res://src/resources/items/" + item_id + ".tres"
			var item_data: ItemData = null
			if ResourceLoader.exists(path):
				item_data = load(path) as ItemData
			if not item_data:
				item_data = ItemData.new()
				item_data.id = item_id
				item_data.item_name = item_id.replace("_", " ").capitalize()
				print("[InventorySystem Bridge] Created dynamic ItemData for ID: ", item_id)
			elif item_data.id.is_empty():
				item_data = item_data.duplicate()
				item_data.id = item_id
				if item_data.item_name.is_empty():
					item_data.item_name = item_id.replace("_", " ").capitalize()
			return inv.add_item(item_data)
		else:
			push_warning("[InventorySystem Bridge] Inventory autoload not found!")
			return false

	func remove_item(item_id: String) -> void:
		var inv = parent.get_node_or_null("/root/Inventory")
		if inv:
			inv.erase(item_id)
			print("[InventorySystem Bridge] Erased item: ", item_id)
		else:
			push_warning("[InventorySystem Bridge] Inventory autoload not found!")

class LocalQuestSystem:
	var parent: Node

	func _init(p: Node) -> void:
		parent = p

	func update_objective(type: String, item_id: String) -> void:
		var qd = parent.get_node_or_null("/root/QuestData")
		if qd:
			print("[QuestSystem Bridge] Objective advanced: type='%s', target='%s'" % [type, item_id])
			for quest_id in qd.active_quests.keys():
				if qd.try_complete_quest(quest_id):
					print("[QuestSystem Bridge] Quest completed: ", quest_id)
					parent.show_notification("Quest Selesai: %s!" % quest_id)
		else:
			push_warning("[QuestSystem Bridge] QuestData autoload not found!")

class LocalAlmanacSystem:
	var parent: Node

	func _init(p: Node) -> void:
		parent = p

	func unlock_entry(entry_id: String) -> void:
		var story_state = parent.get_node_or_null("/root/StoryState")
		if story_state:
			var clean_id = entry_id
			if clean_id == "ikan_kakatua":
				clean_id = "ikan_kakaktua"
			var flag = clean_id if clean_id.begins_with("almanac_") else "almanac_" + clean_id
			if not flag.ends_with("_unlocked"):
				flag += "_unlocked"
			story_state.set_flag(flag, true)
			print("[AlmanacSystem Bridge] Unlocked Almanac Entry flag: ", flag)
		else:
			push_warning("[AlmanacSystem Bridge] StoryState autoload not found!")

	func log_diary(diary_id: String) -> void:
		var story_state = parent.get_node_or_null("/root/StoryState")
		if story_state:
			var flag = diary_id if diary_id.begins_with("diary_") else "diary_" + diary_id
			if not flag.ends_with("_unlocked"):
				flag += "_unlocked"
			story_state.set_flag(flag, true)
			print("[AlmanacSystem Bridge] Unlocked Almanac Diary flag: ", flag)
		else:
			push_warning("[AlmanacSystem Bridge] StoryState autoload not found!")

func _ready() -> void:
	InventorySystem = LocalInventorySystem.new(self)
	QuestSystem = LocalQuestSystem.new(self)
	AlmanacSystem = LocalAlmanacSystem.new(self)
	_setup_toast_ui()
	_setup_objective_hud()
	_setup_quest_banner()
	if StoryState and StoryState.has_signal("state_changed"):
		StoryState.state_changed.connect(_on_story_state_changed_for_hud)
	fishing_completed.connect(_on_fishing_completed_quest1)
	cooking_completed.connect(_on_cooking_completed_quest1)
	if OS.is_debug_build() and DisplayServer.get_name() != "headless":
		_setup_dev_panel()
	refresh_objective_hud()
	print("[GameplayManager] Centralized Global Gameplay Coordinator Autoload Initialized.")

func _process(_delta: float) -> void:
	_update_objective_hud_visibility()

func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event.is_action_pressed("dev_helper"):
		toggle_dev_panel()
		get_viewport().set_input_as_handled()

# ==============================================================================
# Player Locking & Overlay Safety
# ==============================================================================

func _set_player_locked(locked: bool) -> void:
	var player = PlayerManager.get_player()
	if player and is_instance_valid(player) and "is_interacting" in player:
		player.is_interacting = locked

func _clear_active_overlay() -> void:
	if _active_overlay and is_instance_valid(_active_overlay):
		_active_overlay.queue_free()
	_active_overlay = null
	is_minigame_active = false

# ==============================================================================
# Fishing Minigame (2-Stage Pre-Fishing + Direct Reeling)
# ==============================================================================

## Launches the 2-stage Fishing flow: Pre-Fishing (depth hook) -> Reeling Minigame.
func start_pre_fishing(spawn_counts: Dictionary = {}) -> void:
	if is_minigame_active:
		push_warning("[GameplayManager] Another minigame overlay is already active.")
		return

	var scene_path = "res://src/minigames/fishing/pre_fishing_level.tscn"
	var pre_scene = load(scene_path) as PackedScene
	if not pre_scene:
		push_error("[GameplayManager] Pre-fishing scene not found at path: " + scene_path)
		return

	is_minigame_active = true
	_set_player_locked(true)

	var canvas = CanvasLayer.new()
	canvas.layer = 100
	_active_overlay = canvas

	var container = SubViewportContainer.new()
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_STOP
	canvas.add_child(container)

	var viewport = SubViewport.new()
	viewport.handle_input_locally = true
	viewport.size = Vector2i(1152, 648)
	container.add_child(viewport)

	var pre_instance = pre_scene.instantiate()
	pre_instance.managed_by_gameplay_manager = true
	if not spawn_counts.is_empty() and pre_instance.has_method("configure"):
		pre_instance.configure(spawn_counts)
	viewport.add_child(pre_instance)

	get_tree().current_scene.add_child(canvas)

	if pre_instance.has_signal("fish_hooked"):
		pre_instance.fish_hooked.connect(func(item_id: String, difficulty: float):
			_clear_active_overlay()
			start_fishing(difficulty, item_id)
		)

	if pre_instance.has_signal("pre_fishing_cancelled"):
		pre_instance.pre_fishing_cancelled.connect(func():
			_clear_active_overlay()
			_set_player_locked(false)
			fishing_completed.emit(false, "")
		)

## Instantiates the Fishing Reeling Minigame overlay and registers completion callbacks.
func start_fishing(difficulty: float = 1.0, reward_item_id: String = "ikan_kakaktua") -> void:
	if is_minigame_active and _active_overlay != null:
		_clear_active_overlay()

	print("[GameplayManager] Invoking start_fishing (Difficulty: %.2f, Reward: '%s')" % [difficulty, reward_item_id])

	var scene_path = "res://src/minigames/fishing/fishing_minigame.tscn"
	var fishing_scene = load(scene_path) as PackedScene
	if not fishing_scene:
		push_error("[GameplayManager] Fishing minigame scene not found at path: " + scene_path)
		_set_player_locked(false)
		return

	is_minigame_active = true
	_set_player_locked(true)

	var canvas = CanvasLayer.new()
	canvas.layer = 100
	_active_overlay = canvas

	var fishing_instance = fishing_scene.instantiate()
	canvas.add_child(fishing_instance)
	get_tree().current_scene.add_child(canvas)

	var profile_idx := 1 # MEDIUM_SMOOTH
	if difficulty < 0.5:
		profile_idx = 0 # EASY_LAZY
	elif difficulty < 1.0:
		profile_idx = 1 # MEDIUM_SMOOTH
	elif difficulty < 1.5:
		profile_idx = 2 # HARD_ERRATIC
	else:
		profile_idx = 3 # LEGENDARY_CHAOTIC

	if fishing_instance.has_method("set_difficulty"):
		fishing_instance.set_difficulty(profile_idx)
	elif "selected_profile" in fishing_instance:
		fishing_instance.selected_profile = profile_idx

	if "fish_speed_base" in fishing_instance:
		fishing_instance.fish_speed_base *= max(0.3, difficulty)
	if fishing_instance.has_method("start_game"):
		fishing_instance.start_game()

	var clean_reward_id = reward_item_id
	if clean_reward_id == "ikan_kakatua":
		clean_reward_id = "ikan_kakaktua"

	if fishing_instance.has_signal("fishing_success"):
		fishing_instance.fishing_success.connect(func():
			print("[GameplayManager] Fishing Minigame SUCCESS! Rewarding player...")
			InventorySystem.add_item(clean_reward_id)
			AlmanacSystem.unlock_entry(clean_reward_id)
			QuestSystem.update_objective("fish_caught", clean_reward_id)
			show_notification("Berhasil menangkap %s!" % clean_reward_id.replace("_", " ").capitalize())
			_clear_active_overlay()
			_set_player_locked(false)
			fishing_completed.emit(true, clean_reward_id)
		)

	if fishing_instance.has_signal("fishing_failed"):
		fishing_instance.fishing_failed.connect(func():
			print("[GameplayManager] Fishing Minigame FAILED.")
			show_notification("Ikan terlepas...")
			_clear_active_overlay()
			_set_player_locked(false)
			fishing_completed.emit(false, clean_reward_id)
		)

# ==============================================================================
# Cooking Minigame
# ==============================================================================

## Initiates the Cooking Simulation scene overlay after optionally verifying ingredients.
func start_cooking(dish_name: String = "", ingredients: Array = [], require_ingredients: bool = true) -> void:
	if is_minigame_active:
		push_warning("[GameplayManager] Another minigame overlay is already active.")
		return

	print("[GameplayManager] Invoking start_cooking (Dish: '%s', Ingredients: %s, Require: %s)" % [dish_name, str(ingredients), str(require_ingredients)])

	if require_ingredients and ingredients.size() > 0:
		var temp_inv = []
		for slot in InventorySystem.slots:
			if slot != null:
				temp_inv.append(slot.id)

		var missing = []
		for ing in ingredients:
			var idx = temp_inv.find(ing)
			if idx != -1:
				temp_inv.remove_at(idx)
			else:
				missing.append(ing)

		if missing.size() > 0:
			var missing_msg = "Bahan kurang untuk %s: %s" % [dish_name if not dish_name.is_empty() else "masak", ", ".join(missing)]
			print("[GameplayManager] Cannot start cooking. ", missing_msg)
			show_notification(missing_msg, 3.0)
			cooking_completed.emit(false, dish_name)
			return

	var scene_path = "res://src/minigames/cooking/cooking_system.tscn"
	var cooking_scene = load(scene_path) as PackedScene
	if not cooking_scene:
		push_error("[GameplayManager] Cooking simulation scene not found at path: " + scene_path)
		return

	is_minigame_active = true
	_set_player_locked(true)

	var canvas = CanvasLayer.new()
	canvas.layer = 100
	_active_overlay = canvas

	var cooking_instance = cooking_scene.instantiate()
	if "award_reputation_directly" in cooking_instance:
		cooking_instance.award_reputation_directly = false
	canvas.add_child(cooking_instance)
	get_tree().current_scene.add_child(canvas)

	if not dish_name.strip_edges().is_empty():
		if cooking_instance.has_method("start_dish"):
			cooking_instance.start_dish(dish_name)
		elif cooking_instance.has_method("_start_dish"):
			if dish_name.to_lower().contains("kasuami"):
				cooking_instance._start_dish("kasuami")
			elif dish_name.to_lower().contains("parende"):
				cooking_instance._start_dish("parende")

	if cooking_instance.has_signal("dish_cooked"):
		cooking_instance.dish_cooked.connect(func(final_dish_name: String, score: float):
			var resolved_dish = dish_name if not dish_name.is_empty() else final_dish_name
			if score > 70.0:
				print("[GameplayManager] Cooking SUCCESS (Score: %.1f%%)! Processing rewards..." % score)
				if require_ingredients:
					for ing in ingredients:
						InventorySystem.remove_item(ing)

				var dish_id = "kasuami"
				if final_dish_name.to_lower().contains("parende") or resolved_dish.to_lower().contains("parende"):
					dish_id = "sup_parende"
				InventorySystem.add_item(dish_id)

				add_reputation(10.0)
				AlmanacSystem.log_diary("day2")
				QuestSystem.update_objective("dish_cooked", dish_id)
				show_notification("Hidangan selesai: %s (%d%%)!" % [final_dish_name, int(score)])
				_clear_active_overlay()
				_set_player_locked(false)
				cooking_completed.emit(true, resolved_dish)
			else:
				print("[GameplayManager] Cooking FAILED due to low quality score (%.1f%%)." % score)
				show_notification("Kualitas masakan kurang (%d%%). Coba lagi!" % int(score))
				_clear_active_overlay()
				_set_player_locked(false)
				cooking_completed.emit(false, resolved_dish)
		)

	if cooking_instance.has_signal("cooking_cancelled"):
		cooking_instance.cooking_cancelled.connect(func():
			_clear_active_overlay()
			_set_player_locked(false)
			cooking_completed.emit(false, dish_name)
		)

# ==============================================================================
# Kayak Sea Chase Minigame (Quest 2)
# ==============================================================================

func start_kayak_chase() -> void:
	if is_minigame_active:
		push_warning("[GameplayManager] Another minigame overlay is already active.")
		return

	var scene_path := "res://src/minigames/kayak_chase/kayak_chase_minigame.tscn"
	var chase_scene := load(scene_path) as PackedScene
	if chase_scene == null:
		push_error("[GameplayManager] Kayak chase scene not found at path: " + scene_path)
		return

	is_minigame_active = true
	_set_player_locked(true)

	var canvas := CanvasLayer.new()
	canvas.layer = 100
	_active_overlay = canvas

	var chase_instance := chase_scene.instantiate()
	canvas.add_child(chase_instance)
	get_tree().current_scene.add_child(canvas)

	if chase_instance.has_signal("chase_completed"):
		chase_instance.chase_completed.connect(func(success: bool):
			_clear_active_overlay()
			_set_player_locked(false)
			kayak_chase_completed.emit(success)
		)
	if chase_instance.has_signal("chase_cancelled"):
		chase_instance.chase_cancelled.connect(func():
			_clear_active_overlay()
			_set_player_locked(false)
			kayak_chase_completed.emit(false)
		)

# ==============================================================================
# Diving Minigame
# ==============================================================================

## Transitions to the diving level while remembering where to return the player afterwards.
func start_diving(diving_scene_path: String = "res://src/minigames/diving/diving_game_level.tscn", return_scene_path: String = "", return_position: Vector2 = Vector2.INF) -> void:
	if _is_diving:
		return

	var current_scene = get_tree().current_scene
	if return_scene_path.is_empty() and current_scene:
		_diving_return_scene = current_scene.scene_file_path
	else:
		_diving_return_scene = return_scene_path

	if return_position != Vector2.INF:
		_diving_return_pos = return_position
	else:
		var player = PlayerManager.get_player()
		if player and is_instance_valid(player):
			_diving_return_pos = player.global_position
		else:
			_diving_return_pos = Vector2(500, 350)

	_is_diving = true
	print("[GameplayManager] Starting Diving. Return target: '%s' @ %s" % [_diving_return_scene, str(_diving_return_pos)])

	var scene_manager = get_node_or_null("/root/SceneManager")
	if scene_manager and scene_manager.has_method("go_to_scene_raw"):
		scene_manager.go_to_scene_raw(diving_scene_path)
	else:
		get_tree().change_scene_to_file(diving_scene_path)

## Completes the diving run, awards collected cargo/coins, and returns to the previous scene.
func finish_diving(success: bool, score: int = 0, collected_items: Array = []) -> void:
	_is_diving = false

	if success:
		for entry in collected_items:
			if entry is Dictionary and entry.has("id"):
				InventorySystem.add_item(str(entry["id"]))
		var story_state = get_node_or_null("/root/StoryState")
		if story_state and score > 0:
			var coins = story_state.get_variable("coins", 0)
			story_state.set_variable("coins", int(coins) + score)
		QuestSystem.update_objective("diving_complete", "")
		show_notification("Menyelam selesai! +%d Koin, %d Item" % [score, collected_items.size()], 3.0)
	else:
		show_notification("Kembali ke darat tanpa hasil menyelam.", 2.5)

	diving_completed.emit(success, score, collected_items)

	if not _diving_return_scene.is_empty():
		var target_scene = _diving_return_scene
		var target_pos = _diving_return_pos
		_diving_return_scene = ""
		_diving_return_pos = Vector2.INF
		var scene_manager = get_node_or_null("/root/SceneManager")
		if scene_manager and scene_manager.has_method("go_to_scene_position"):
			scene_manager.go_to_scene_position(target_scene, target_pos)
		else:
			get_tree().change_scene_to_file(target_scene)

# ==============================================================================
# Vehicle, Wind, Almanac & Realm Shift
# ==============================================================================

## Switches the player between foot and vehicle navigation, or launches the diving minigame.
func transition_player_state(new_state: String) -> void:
	print("[GameplayManager] Transitioning player state to: ", new_state)
	var upper_state = new_state.to_upper()

	if upper_state == "DIVING":
		start_diving()
		return

	var player = PlayerManager.get_player()
	if player and is_instance_valid(player):
		if player.has_method("set_travel_state"):
			player.set_travel_state(upper_state)
			vehicle_state_changed.emit(upper_state)
		elif player.has_method("_transition_to_state"):
			var state_enum = -1
			if upper_state == "ON_FOOT":
				state_enum = 0
			elif upper_state == "BICYCLE":
				state_enum = 1
			elif upper_state == "KAYAK":
				state_enum = 2
			if state_enum != -1:
				player._transition_to_state(state_enum)
				vehicle_state_changed.emit(upper_state)
	else:
		push_warning("[GameplayManager] Active player node not registered in PlayerManager. State transition skipped: " + new_state)

func set_wind(direction: Vector2, strength: float) -> void:
	var player = PlayerManager.get_player()
	if player and is_instance_valid(player) and player.has_method("set_wind"):
		player.set_wind(direction, strength)

func trigger_realm_shift(active: bool = true) -> void:
	if quest_world_manager and is_instance_valid(quest_world_manager):
		quest_world_manager.trigger_realm_shift(active)
		realm_shifted.emit(active)
	else:
		push_warning("[GameplayManager] quest_world_manager not registered! Cannot trigger realm shift.")

func _ensure_almanac_instance() -> Control:
	if _almanac_ui and is_instance_valid(_almanac_ui):
		return _almanac_ui

	var packed = load("res://src/systems/almanac/almanac_system.tscn") as PackedScene
	if not packed:
		push_error("[GameplayManager] Failed to load almanac_system.tscn")
		return null

	_almanac_canvas = CanvasLayer.new()
	_almanac_canvas.layer = 95
	add_child(_almanac_canvas)

	_almanac_ui = packed.instantiate()
	_almanac_ui.hide()
	_almanac_canvas.add_child(_almanac_ui)

	if _almanac_ui.has_signal("almanac_closed"):
		_almanac_ui.almanac_closed.connect(func():
			_set_player_locked(false)
			almanac_toggled.emit(false)
		)
	return _almanac_ui

func is_almanac_open() -> bool:
	return _almanac_ui != null and is_instance_valid(_almanac_ui) and _almanac_ui.visible

func open_almanac() -> void:
	var ui = _ensure_almanac_instance()
	if not ui:
		return
	if ui.has_method("refresh_ui"):
		ui.refresh_ui()
	ui.modulate.a = 1.0
	ui.show()
	_set_player_locked(true)
	almanac_toggled.emit(true)

func close_almanac() -> void:
	if is_almanac_open():
		if _almanac_ui.has_method("_on_close_book_pressed"):
			_almanac_ui._on_close_book_pressed()
		else:
			_almanac_ui.hide()
			_set_player_locked(false)
			almanac_toggled.emit(false)

func toggle_almanac() -> void:
	if is_almanac_open():
		close_almanac()
	else:
		open_almanac()

# ==============================================================================
# Ergonomic Helpers (Items, Reputation, Notifications, Dev Panel)
# ==============================================================================

func give_item(item_id: String, count: int = 1) -> int:
	var added := 0
	for i in range(max(1, count)):
		if InventorySystem.add_item(item_id):
			added += 1
	return added

func remove_item(item_id: String, count: int = 1) -> void:
	for i in range(max(1, count)):
		InventorySystem.remove_item(item_id)

func has_item(item_id: String, count: int = 1) -> bool:
	var inv = get_node_or_null("/root/Inventory")
	if inv and inv.has_method("get_item_count"):
		return inv.get_item_count(item_id) >= count
	return false

func add_reputation(points: float) -> void:
	var story_state = get_node_or_null("/root/StoryState")
	if not story_state:
		return
	var current_rep: float = float(story_state.get_variable("reputation_points", 65.0))
	var next_rep: float = clamp(current_rep + points, 0.0, 100.0)
	story_state.set_variable("reputation_points", next_rep)
	var level := 1
	if next_rep >= 85.0:
		level = 4
	elif next_rep >= 60.0:
		level = 3
	elif next_rep >= 30.0:
		level = 2
	story_state.set_variable("reputation_level", level)

func unlock_almanac(entry_id: String) -> void:
	AlmanacSystem.unlock_entry(entry_id)

func log_diary(diary_id: String) -> void:
	AlmanacSystem.log_diary(diary_id)

func _setup_toast_ui() -> void:
	_toast_canvas = CanvasLayer.new()
	_toast_canvas.layer = 110
	add_child(_toast_canvas)

	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast_panel.offset_left = 260
	_toast_panel.offset_right = -260
	_toast_panel.offset_top = 18
	_toast_panel.offset_bottom = 58
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.hide()

	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.14, 0.22, 0.92)
	sb.border_color = Color(0.25, 0.78, 0.72, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_toast_panel.add_theme_stylebox_override("panel", sb)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 15)
	_toast_label.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	_toast_panel.add_child(_toast_label)
	_toast_canvas.add_child(_toast_panel)

func show_notification(message: String, duration: float = 2.5) -> void:
	gameplay_notification.emit(message)
	print("[Notification] ", message)
	if not _toast_panel or not _toast_label:
		return
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_label.text = message
	_toast_panel.modulate.a = 1.0
	_toast_panel.show()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(duration)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(_toast_panel.hide)

func _setup_dev_panel() -> void:
	var panel_script = load("res://src/helpers/dev_gameplay_panel.gd")
	if panel_script:
		_dev_panel = panel_script.new()
		add_child(_dev_panel)

func toggle_dev_panel() -> void:
	if _dev_panel == null:
		_setup_dev_panel()
	if _dev_panel and _dev_panel.has_method("toggle_panel"):
		_dev_panel.toggle_panel()

# ==============================================================================
# Quest 1 Stage Machine & Cross-Platform Objective Tracker HUD
# ==============================================================================

func get_quest1_stage() -> int:
	var ss = get_node_or_null("/root/StoryState")
	if ss == null:
		return 0
	return int(ss.get_variable("quest1_stage", 0))


func advance_quest1_stage(new_stage: int) -> void:
	var ss = get_node_or_null("/root/StoryState")
	if ss == null:
		return
	var cur := get_quest1_stage()
	if new_stage > cur:
		ss.set_variable("quest1_stage", new_stage)
	refresh_objective_hud()


func count_inventory_item(item_id: String) -> int:
	var inv = get_node_or_null("/root/Inventory")
	if inv and inv.has_method("get_item_count"):
		return int(inv.get_item_count(item_id))
	var cnt := 0
	for slot in InventorySystem.slots:
		if slot != null and slot.id == item_id:
			cnt += 1
	return cnt


func get_quest2_stage() -> int:
	var ss = get_node_or_null("/root/StoryState")
	if ss == null:
		return 0
	return int(ss.get_variable("quest2_stage", 0))


func advance_quest2_stage(new_stage: int) -> void:
	var ss = get_node_or_null("/root/StoryState")
	if ss == null:
		return
	var cur := get_quest2_stage()
	if new_stage > cur:
		ss.set_variable("quest2_stage", new_stage)
	refresh_objective_hud()


func get_quest2_objective_text() -> String:
	var st := get_quest2_stage()
	if st <= 0:
		return "Quest 2: Pergi ke Teluk Sombu di pantai timur Kota Wangi-Wangi"
	elif st == 1:
		return "Quest 2: Susuri Teluk Sombu & temukan Dugong di Padang Lamun"
	elif st == 2:
		return "Quest 2: Naiki Kayak di pesisir untuk mengejar perahu pemburu!"
	elif st == 3:
		return "Quest 2: Saksikan kemunculan penjaga laut di Teluk Sombu"
	elif st == 4:
		return "Quest 2: Kembali ke Kota Wangi-Wangi & temui Wa Ode"
	else:
		return "Quest 2 Selesai! Nantikan misteri Gerbang Walillah (Quest 3)"


func get_quest3_stage() -> int:
	var ss = get_node_or_null("/root/StoryState")
	if ss == null:
		return 0
	return int(ss.get_variable("quest3_stage", 0))


func advance_quest3_stage(new_stage: int) -> void:
	var ss = get_node_or_null("/root/StoryState")
	if ss == null:
		return
	var cur := get_quest3_stage()
	if new_stage > cur:
		ss.set_variable("quest3_stage", new_stage)
	refresh_objective_hud()


func get_quest3_objective_text() -> String:
	var st := get_quest3_stage()
	if st <= 0:
		return "Quest 2 Selesai! Temui Tetua Adat di Pantai Wambuliga (Quest 3)"
	elif st == 1:
		return "Quest 3: Temui Tetua Adat di Pantai Wambuliga saat senja"
	elif st == 2:
		return "Quest 3 (1/4): Temukan Tempurung Air di Mata Air Moli'i (Hutan Bungi)"
	elif st == 3:
		return "Quest 3 (2/4): Temukan Cap Musyawarah di Balai Sara (Kota Wangi-Wangi)"
	elif st == 4:
		return "Quest 3 (3/4): Temukan Batu Sumpah di Pantai Wambuliga"
	elif st == 5:
		return "Quest 3 (4/4): Temukan Pecahan Kaca Rindi Walillah di bibir Pantai Wambuliga"
	elif st == 6:
		return "Quest 3: Susuri cahaya di Negeri Walillah & buka Peti Kebenaran"
	elif st == 7:
		return "Quest 3: Kembali ke Pantai Wambuliga untuk Pemulihan & Epilog"
	else:
		return "TAMAT — Penjaga Wakatobi! Jelajahi seluruh Wakatobi secara bebas"


func get_quest1_objective_text() -> String:
	var ss = get_node_or_null("/root/StoryState")
	if ss == null:
		return ""
	if ss.get_flag("QUEST_2_COMPLETED", false) or get_quest3_stage() > 0:
		return get_quest3_objective_text()
	if ss.get_flag("QUEST_1_COMPLETED", false) or get_quest2_stage() > 0:
		return get_quest2_objective_text()
	var stage := get_quest1_stage()
	if stage <= 0:
		return "Quest 1: Temui Wa Ode di halaman sekolah"
	elif stage == 1:
		return "Quest 1: Bersepeda ke Kota Wangi-Wangi -> Rumah Wa Ode"
	elif stage == 2:
		return "Quest 1: Bicara dengan Wa Ode & Ibu Nurhayati"
	elif stage == 3:
		var fish_cnt: int = maxi(int(ss.get_variable("quest1_kakaktua_count", 0)), count_inventory_item("ikan_kakaktua"))
		return "Quest 1: Pancing Ikan Kakaktua di Pelabuhan (%d/3)" % mini(fish_cnt, 3)
	elif stage == 4:
		return "Quest 1: Kembali ke Dapur Rumah Wa Ode -> Masak Kasuami"
	elif stage == 5:
		return "Quest 1: Masak Sup Parende di Dapur Rumah Wa Ode"
	elif stage == 6:
		var fest_cnt: int = int(ss.get_variable("quest1_festival_talk_count", 0))
		if fest_cnt < 3:
			return "Quest 1: Sapa warga Festival Karia'a di Kota (%d/3)" % fest_cnt
		return "Quest 1: Temui Kakek Asing di dekat gerbang kota"
	else:
		return "Quest 1 Selesai! Kunjungi Teluk Sombu (Quest 2)"


func refresh_objective_hud() -> void:
	if _objective_label:
		_objective_label.text = get_quest1_objective_text()


func _on_story_state_changed_for_hud(key: StringName, _val: Variant) -> void:
	var ks := str(key)
	if ks.begins_with("quest1") or ks.begins_with("quest2") or ks.begins_with("quest3") or ks.begins_with("QUEST_") or ks.begins_with("STORY_") or ks.begins_with("ACHIEVEMENT_"):
		refresh_objective_hud()


func _on_fishing_completed_quest1(success: bool, item_id: String) -> void:
	if not success or (item_id != "ikan_kakaktua" and item_id != "ikan_kakatua"):
		return
	var ss = get_node_or_null("/root/StoryState")
	if ss == null or get_quest1_stage() != 3:
		return
	var prev_count := int(ss.get_variable("quest1_kakaktua_count", 0))
	var next_count := maxi(prev_count + 1, count_inventory_item("ikan_kakaktua"))
	ss.set_variable("quest1_kakaktua_count", next_count)
	if next_count >= 3:
		advance_quest1_stage(4)
		show_notification("3/3 Ikan Kakaktua terkumpul! Kembali ke Rumah Wa Ode untuk memasak Kasuami.", 3.5)
	else:
		refresh_objective_hud()


func _on_cooking_completed_quest1(success: bool, dish_name: String) -> void:
	if not success:
		return
	var ss = get_node_or_null("/root/StoryState")
	if ss == null:
		return
	var lower := dish_name.to_lower()
	var stage := get_quest1_stage()
	if lower.contains("kasuami") and stage == 4:
		ss.set_flag("QUEST_1_KASUAMI_DONE", true)
		advance_quest1_stage(5)
		show_notification("Kasuami matang! Sekarang masak Sup Parende di Dapur Tungku.", 3.5)
	elif lower.contains("parende") and stage == 5:
		ss.set_flag("QUEST_1_PARENDE_DONE", true)
		show_notification("Sup Parende selesai! Jamuan Karia'a siap disajikan.", 3.0)
		refresh_objective_hud()


func _setup_objective_hud() -> void:
	_objective_canvas = CanvasLayer.new()
	_objective_canvas.layer = 85
	add_child(_objective_canvas)

	_objective_panel = PanelContainer.new()
	_objective_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)

	var left_pad := 16
	var top_pad := 16
	var safe := DisplayServer.get_display_safe_area()
	if safe.size.x > 0:
		left_pad = maxi(16, safe.position.x + 8)
		top_pad = maxi(16, safe.position.y + 8)
	_objective_panel.offset_left = left_pad
	_objective_panel.offset_top = top_pad
	_objective_panel.offset_right = left_pad + 470
	_objective_panel.offset_bottom = top_pad + 42

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0627, 0.1255, 0.1961, 0.86)
	sb.border_color = Color(0.8471, 0.6510, 0.2824, 0.92)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	_objective_panel.add_theme_stylebox_override("panel", sb)

	_objective_label = Label.new()
	_objective_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_label.add_theme_font_size_override("font_size", 14)
	_objective_label.add_theme_color_override("font_color", Color(0.9569, 0.9216, 0.8510, 1.0))
	_objective_panel.add_child(_objective_label)
	_objective_canvas.add_child(_objective_panel)
	_objective_canvas.visible = false


func _update_objective_hud_visibility() -> void:
	if _objective_canvas == null:
		return
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		_objective_canvas.visible = false
		return
	var scene := tree.current_scene
	if scene.is_in_group("no_player_spawn"):
		_objective_canvas.visible = false
		return
	if is_minigame_active or is_almanac_open() or is_manuscript_modal_open() or _is_diving:
		_objective_canvas.visible = false
		return
	if SceneManager and SceneManager.is_transitioning:
		_objective_canvas.visible = false
		return
	_objective_canvas.visible = true


func _setup_quest_banner() -> void:
	_banner_canvas = CanvasLayer.new()
	_banner_canvas.layer = 115
	_banner_canvas.visible = false
	add_child(_banner_canvas)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.05, 0.09, 0.72)
	_banner_canvas.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -250
	panel.offset_right = 250
	panel.offset_top = -135
	panel.offset_bottom = 135

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0627, 0.1255, 0.1961, 0.96)
	sb.border_color = Color(0.8471, 0.6510, 0.2824, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", sb)
	_banner_canvas.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	_banner_title = Label.new()
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_title.add_theme_font_size_override("font_size", 24)
	_banner_title.add_theme_color_override("font_color", Color(0.8471, 0.6510, 0.2824, 1.0))
	vbox.add_child(_banner_title)

	_banner_subtitle = Label.new()
	_banner_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_subtitle.add_theme_font_size_override("font_size", 15)
	_banner_subtitle.add_theme_color_override("font_color", Color(0.9569, 0.9216, 0.8510, 1.0))
	vbox.add_child(_banner_subtitle)

	var btn_ok := Button.new()
	btn_ok.text = "Lanjutkan Petualangan"
	btn_ok.custom_minimum_size = Vector2(220, 48)
	btn_ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_ok.pressed.connect(func(): _banner_canvas.visible = false)
	vbox.add_child(btn_ok)


func show_quest_complete_banner(title: String, subtitle: String) -> void:
	if _banner_canvas == null:
		_setup_quest_banner()
	_banner_title.text = title
	_banner_subtitle.text = subtitle
	_banner_canvas.visible = true


func _setup_manuscript_modal() -> void:
	_manuscript_canvas = CanvasLayer.new()
	_manuscript_canvas.layer = 118
	_manuscript_canvas.visible = false
	add_child(_manuscript_canvas)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.08, 0.80)
	_manuscript_canvas.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -330
	panel.offset_right = 330
	panel.offset_top = -230
	panel.offset_bottom = 230

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0627, 0.1255, 0.1961, 0.97)
	sb.border_color = Color(0.8471, 0.6510, 0.2824, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", sb)
	_manuscript_canvas.add_child(panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	panel.add_child(root_vbox)

	_manuscript_title = Label.new()
	_manuscript_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_manuscript_title.add_theme_font_size_override("font_size", 22)
	_manuscript_title.add_theme_color_override("font_color", Color(0.8471, 0.6510, 0.2824, 1.0))
	root_vbox.add_child(_manuscript_title)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(hbox)

	var scroll_art := TextureRect.new()
	scroll_art.texture = load("res://assets/textures/story/naskah_warisan_wakatobi.png")
	scroll_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scroll_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scroll_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	scroll_art.custom_minimum_size = Vector2(160, 192)
	hbox.add_child(scroll_art)

	var right_vbox := VBoxContainer.new()
	right_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vbox.add_theme_constant_override("separation", 10)
	hbox.add_child(right_vbox)

	var body_scroll := ScrollContainer.new()
	body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vbox.add_child(body_scroll)

	_manuscript_body = Label.new()
	_manuscript_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_manuscript_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_manuscript_body.add_theme_font_size_override("font_size", 15)
	_manuscript_body.add_theme_color_override("font_color", Color(0.9569, 0.9216, 0.8510, 1.0))
	body_scroll.add_child(_manuscript_body)

	_manuscript_badge_box = HBoxContainer.new()
	_manuscript_badge_box.add_theme_constant_override("separation", 10)
	_manuscript_badge_box.visible = false
	right_vbox.add_child(_manuscript_badge_box)

	var badge_icon := TextureRect.new()
	badge_icon.texture = load("res://assets/textures/story/badge_penjaga_wakatobi.png")
	badge_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	badge_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge_icon.custom_minimum_size = Vector2(52, 52)
	_manuscript_badge_box.add_child(badge_icon)

	var badge_pill := PanelContainer.new()
	var pill_sb := StyleBoxFlat.new()
	pill_sb.bg_color = Color(0.24, 0.19, 0.06, 0.95)
	pill_sb.border_color = Color(0.95, 0.78, 0.30, 1.0)
	pill_sb.set_border_width_all(2)
	pill_sb.set_corner_radius_all(8)
	pill_sb.content_margin_left = 10
	pill_sb.content_margin_right = 10
	pill_sb.content_margin_top = 6
	pill_sb.content_margin_bottom = 6
	badge_pill.add_theme_stylebox_override("panel", pill_sb)
	_manuscript_badge_box.add_child(badge_pill)

	var badge_lbl := Label.new()
	badge_lbl.text = "ACHIEVEMENT: PENJAGA WAKATOBI"
	badge_lbl.add_theme_font_size_override("font_size", 13)
	badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45, 1.0))
	badge_pill.add_child(badge_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	root_vbox.add_child(btn_row)

	var btn_continue := Button.new()
	btn_continue.name = "BtnManuscriptContinue"
	btn_continue.text = "Lanjutkan"
	btn_continue.custom_minimum_size = Vector2(210, 48)
	btn_continue.pressed.connect(close_manuscript_modal)
	btn_row.add_child(btn_continue)

	_manuscript_menu_btn = Button.new()
	_manuscript_menu_btn.name = "BtnManuscriptMainMenu"
	_manuscript_menu_btn.text = "Menu Utama"
	_manuscript_menu_btn.custom_minimum_size = Vector2(180, 48)
	_manuscript_menu_btn.visible = false
	_manuscript_menu_btn.pressed.connect(func():
		_manuscript_on_closed = Callable()
		close_manuscript_modal()
		var sm = get_node_or_null("/root/SceneManager")
		if sm and sm.has_method("get_scene_path"):
			var menu_path: String = sm.get_scene_path("main_menu")
			if not menu_path.is_empty():
				sm.go_to_scene_raw(menu_path)
	)
	btn_row.add_child(_manuscript_menu_btn)


func show_manuscript_modal(
	title: String,
	body_text: String,
	show_badge: bool = false,
	show_main_menu_btn: bool = false,
	on_closed: Callable = Callable()
) -> void:
	if _manuscript_canvas == null:
		_setup_manuscript_modal()
	_manuscript_title.text = title
	_manuscript_body.text = body_text
	_manuscript_badge_box.visible = show_badge
	_manuscript_menu_btn.visible = show_main_menu_btn
	_manuscript_on_closed = on_closed
	_manuscript_canvas.visible = true
	_set_player_locked(true)


func close_manuscript_modal() -> void:
	if _manuscript_canvas == null:
		return
	_manuscript_canvas.visible = false
	_set_player_locked(false)
	var cb := _manuscript_on_closed
	_manuscript_on_closed = Callable()
	if cb.is_valid():
		cb.call()


func is_manuscript_modal_open() -> bool:
	return _manuscript_canvas != null and is_instance_valid(_manuscript_canvas) and _manuscript_canvas.visible
