extends CanvasLayer

const SETTINGS_PATH := "user://settings.cfg"

enum ControlMode { HIDDEN, OVERLAY, DIVING, EXPLORATION }

@onready var safe_margin: MarginContainer = %SafeMargin
@onready var controls_root: Control = %ControlsRoot
@onready var joystick: WakatobiJoystick = %VirtualJoystick
@onready var exploration_right: Control = %ExplorationRight
@onready var diving_right: Control = %DivingRight
@onready var top_right_bar: HBoxContainer = %TopRightBar

@onready var btn_interact: Button = %BtnInteract
@onready var btn_sprint: Button = %BtnSprint
@onready var btn_mount: Button = %BtnMount
@onready var btn_wind: Button = %BtnWind

@onready var btn_dive_interact: Button = %BtnDiveInteract
@onready var btn_dive_dash: Button = %BtnDiveDash
@onready var btn_surface: Button = %BtnSurface

@onready var btn_inventory: Button = %BtnInventory
@onready var btn_journal: Button = %BtnJournal
@onready var btn_menu: Button = %BtnMenu

@onready var pause_modal: Control = %PauseModal
@onready var btn_resume: Button = %BtnResume
@onready var btn_save_game: Button = %BtnSaveGame
@onready var btn_main_menu: Button = %BtnMainMenu

var _touch_mode_setting: int = 0
var _sprint_held: bool = false
var _current_mode: ControlMode = ControlMode.HIDDEN
var _dialogue_active: bool = false


func _ready() -> void:
	layer = 90
	_load_touch_setting()
	_apply_safe_area_margins()

	if StoryState and StoryState.has_signal("state_changed"):
		StoryState.state_changed.connect(_on_story_state_changed)
	if Engine.has_singleton("DialogueManager") or get_node_or_null("/root/DialogueManager"):
		var dm := get_node_or_null("/root/DialogueManager")
		if dm:
			if dm.has_signal("dialogue_started"):
				dm.dialogue_started.connect(func(_res): _dialogue_active = true)
			if dm.has_signal("dialogue_ended"):
				dm.dialogue_ended.connect(func(_res): _dialogue_active = false)

	btn_interact.pressed.connect(func(): trigger_action(&"interact"))
	btn_dive_interact.pressed.connect(func(): trigger_action(&"interact"))
	btn_mount.pressed.connect(func(): trigger_action(&"toggle_mount"))
	btn_wind.pressed.connect(func(): trigger_action(&"rotate_wind"))
	btn_surface.pressed.connect(func(): trigger_action(&"ui_cancel"))

	btn_sprint.button_down.connect(func(): _set_sprint_held(true))
	btn_sprint.button_up.connect(func(): _set_sprint_held(false))
	btn_dive_dash.button_down.connect(func(): _set_sprint_held(true))
	btn_dive_dash.button_up.connect(func(): _set_sprint_held(false))

	btn_inventory.pressed.connect(func(): trigger_action(&"inventory"))
	btn_journal.pressed.connect(func(): trigger_action(&"almanac"))
	btn_menu.pressed.connect(_open_pause_modal)

	btn_resume.pressed.connect(func(): pause_modal.hide())
	btn_save_game.pressed.connect(_on_save_game_pressed)
	btn_main_menu.pressed.connect(_on_return_main_menu_pressed)

	pause_modal.hide()
	_update_context_visibility()


func _process(_delta: float) -> void:
	_update_context_visibility()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		reset_inputs()
		_auto_save_on_background()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_android_back()


func is_touch_enabled() -> bool:
	match _touch_mode_setting:
		1:
			return true
		2:
			return false
		_:
			return (
				DisplayServer.is_touchscreen_available()
				or OS.has_feature("mobile")
				or OS.has_feature("android")
				or OS.has_feature("ios")
			)


func get_move_vector() -> Vector2:
	if not is_touch_enabled() or _current_mode in [ControlMode.HIDDEN, ControlMode.OVERLAY]:
		return Vector2.ZERO
	if pause_modal and pause_modal.visible:
		return Vector2.ZERO
	return joystick.output_vector if joystick else Vector2.ZERO


func is_sprint_held() -> bool:
	return _sprint_held and is_touch_enabled() and _current_mode in [ControlMode.EXPLORATION, ControlMode.DIVING]


func get_current_mode() -> ControlMode:
	return _current_mode


func trigger_action(action_name: StringName) -> void:
	var ev_press := InputEventAction.new()
	ev_press.action = action_name
	ev_press.pressed = true
	ev_press.strength = 1.0
	Input.parse_input_event(ev_press)

	var ev_release := InputEventAction.new()
	ev_release.action = action_name
	ev_release.pressed = false
	ev_release.strength = 0.0
	Input.parse_input_event(ev_release)


func reset_inputs() -> void:
	if joystick:
		joystick.reset()
	_set_sprint_held(false)


func _set_sprint_held(held: bool) -> void:
	_sprint_held = held
	if InputMap.has_action("sprint"):
		if held:
			Input.action_press("sprint")
		else:
			Input.action_release("sprint")


func _load_touch_setting() -> void:
	var mode_val = StoryState.get_variable("touch_controls_mode", null)
	if mode_val != null:
		_touch_mode_setting = int(mode_val)
		return
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		_touch_mode_setting = int(cfg.get_value("controls", "touch_mode", 0))
		StoryState.set_variable("touch_controls_mode", _touch_mode_setting)
	else:
		_touch_mode_setting = 0


func _on_story_state_changed(key: StringName, value: Variant) -> void:
	if key == &"touch_controls_mode":
		_touch_mode_setting = int(value)
		if not is_touch_enabled():
			reset_inputs()
		_update_context_visibility()


func _apply_safe_area_margins() -> void:
	if safe_margin == null:
		return
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if safe.size.x > 0 and win.x > 0:
		safe_margin.add_theme_constant_override("margin_left", maxi(20, safe.position.x))
		safe_margin.add_theme_constant_override("margin_right", maxi(20, win.x - (safe.position.x + safe.size.x)))
		safe_margin.add_theme_constant_override("margin_top", maxi(16, safe.position.y))
		safe_margin.add_theme_constant_override("margin_bottom", maxi(16, win.y - (safe.position.y + safe.size.y)))


func _compute_mode() -> ControlMode:
	if not is_touch_enabled():
		return ControlMode.HIDDEN

	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return ControlMode.HIDDEN
	var scene := tree.current_scene
	if scene.is_in_group("no_player_spawn"):
		return ControlMode.HIDDEN
	if SceneManager and SceneManager.is_transitioning:
		return ControlMode.HIDDEN
	if GameplayManager and GameplayManager.is_minigame_active:
		return ControlMode.HIDDEN
	if _dialogue_active:
		return ControlMode.HIDDEN

	var player := PlayerManager.get_player()
	if player and is_instance_valid(player):
		if "_is_inventory_open" in player and player._is_inventory_open:
			return ControlMode.OVERLAY
	if GameplayManager and GameplayManager.is_almanac_open():
		return ControlMode.OVERLAY

	if player and is_instance_valid(player):
		if "current_oxygen" in player:
			return ControlMode.DIVING
		if "is_interacting" in player and player.is_interacting:
			return ControlMode.HIDDEN

	return ControlMode.EXPLORATION


func _update_context_visibility() -> void:
	var new_mode := _compute_mode()
	if new_mode != _current_mode:
		if new_mode in [ControlMode.HIDDEN, ControlMode.OVERLAY]:
			reset_inputs()
		_current_mode = new_mode

	var show_any := _current_mode != ControlMode.HIDDEN
	controls_root.visible = show_any
	visible = show_any or pause_modal.visible
	if not show_any:
		return

	joystick.visible = _current_mode in [ControlMode.EXPLORATION, ControlMode.DIVING]
	exploration_right.visible = _current_mode == ControlMode.EXPLORATION
	diving_right.visible = _current_mode == ControlMode.DIVING
	top_right_bar.visible = _current_mode in [ControlMode.EXPLORATION, ControlMode.OVERLAY]
	btn_inventory.visible = _current_mode in [ControlMode.EXPLORATION, ControlMode.OVERLAY]
	btn_journal.visible = _current_mode in [ControlMode.EXPLORATION, ControlMode.OVERLAY]
	btn_menu.visible = _current_mode == ControlMode.EXPLORATION

	if _current_mode == ControlMode.EXPLORATION:
		_refresh_exploration_labels()


func _refresh_exploration_labels() -> void:
	var player := PlayerManager.get_player()
	if not (player and is_instance_valid(player)):
		btn_wind.visible = false
		btn_mount.visible = true
		btn_mount.text = "Sepeda"
		btn_interact.modulate = Color(1, 1, 1, 0.72)
		return

	# Check TravelState dynamically
	if "current_state" in player:
		var st := int(player.current_state)
		# 0 = ON_FOOT, 1 = BICYCLE, 2 = KAYAK
		btn_wind.visible = (st == 2)
		if st == 0:
			btn_mount.text = "Sepeda"
			btn_mount.visible = true
		elif st == 1:
			btn_mount.text = "Turun"
			btn_mount.visible = true
		else:
			btn_mount.text = "Kayak"
			btn_mount.visible = false
	else:
		btn_wind.visible = false
		btn_mount.visible = false

	# Highlight Interaksi button when an interactable object is in range
	var nearby := false
	var ic := player.get_node_or_null("InteractingComponent")
	if ic and ic.has_method("has_nearby_interactable"):
		nearby = ic.has_nearby_interactable()
	btn_interact.modulate = Color(1.0, 0.96, 0.7, 1.0) if nearby else Color(0.9, 0.95, 1.0, 0.76)


func _open_pause_modal() -> void:
	reset_inputs()
	pause_modal.show()


func _on_save_game_pressed() -> void:
	_auto_save_on_background()
	pause_modal.hide()
	if GameplayManager:
		GameplayManager.show_notification("Progres permainan tersimpan!")


func _on_return_main_menu_pressed() -> void:
	pause_modal.hide()
	reset_inputs()
	_auto_save_on_background()
	PlayerManager.despawn_player()
	SceneManager.go_to_scene_raw("res://src/ui/main_menu/main_menu.tscn")


func _auto_save_on_background() -> void:
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return
	var scene := tree.current_scene
	if scene.is_in_group("no_player_spawn") or scene.scene_file_path.is_empty():
		return
	var player := PlayerManager.get_player()
	if player and is_instance_valid(player) and not ("current_oxygen" in player):
		StoryState.save_game(scene.scene_file_path, player.global_position)


func _handle_android_back() -> void:
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return
	if tree.current_scene.is_in_group("no_player_spawn"):
		return
	if pause_modal.visible:
		pause_modal.hide()
		return
	if GameplayManager and GameplayManager.is_almanac_open():
		GameplayManager.close_almanac()
		return
	var player := PlayerManager.get_player()
	if player and is_instance_valid(player) and "_is_inventory_open" in player and player._is_inventory_open:
		trigger_action(&"inventory")
		return
	if _current_mode == ControlMode.DIVING or (GameplayManager and GameplayManager.is_minigame_active):
		trigger_action(&"ui_cancel")
		return
	_open_pause_modal()
