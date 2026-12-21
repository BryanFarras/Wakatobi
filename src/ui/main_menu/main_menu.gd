extends Control

const SETTINGS_PATH := "user://settings.cfg"

@onready var bg_texture: TextureRect = %BgTexture
@onready var btn_play: Button = %BtnPlay
@onready var btn_continue: Button = %BtnContinue
@onready var btn_settings: Button = %BtnSettings
@onready var btn_credits: Button = %BtnCredits
@onready var btn_exit: Button = %BtnExit

@onready var settings_modal: PanelContainer = %SettingsModal
@onready var about_modal: PanelContainer = %AboutModal
@onready var master_slider: HSlider = %MasterSlider
@onready var bgm_slider: HSlider = %BgmSlider
@onready var touch_option: OptionButton = %TouchOption
@onready var fullscreen_check: CheckButton = %FullscreenCheck
@onready var btn_close_settings: Button = %BtnCloseSettings
@onready var btn_close_about: Button = %BtnCloseAbout
@onready var bgm_player: AudioStreamPlayer = %BgmPlayer

var _saved_data: Dictionary = {}
var _bgm_volume: float = 0.75


func _ready() -> void:
	add_to_group("no_player_spawn")
	PlayerManager.despawn_player()

	_apply_safe_area_margins()
	_load_user_settings()
	_refresh_continue_button()

	btn_play.pressed.connect(_on_play_pressed)
	btn_continue.pressed.connect(_on_continue_pressed)
	btn_settings.pressed.connect(_on_settings_pressed)
	btn_credits.pressed.connect(_on_credits_pressed)
	btn_exit.pressed.connect(_on_exit_pressed)

	btn_close_settings.pressed.connect(func(): settings_modal.hide())
	btn_close_about.pressed.connect(func(): about_modal.hide())

	master_slider.value_changed.connect(_on_master_volume_changed)
	bgm_slider.value_changed.connect(_on_bgm_volume_changed)
	touch_option.item_selected.connect(_on_touch_mode_changed)
	fullscreen_check.toggled.connect(_on_fullscreen_toggled)

	if OS.has_feature("mobile"):
		fullscreen_check.visible = false
		btn_exit.text = "Keluar"

	if DisplayServer.get_name() != "headless":
		_start_bg_animation()
		if bgm_player and bgm_player.stream:
			bgm_player.play()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if settings_modal.visible:
			settings_modal.hide()
		elif about_modal.visible:
			about_modal.hide()
		else:
			get_tree().quit()


func _apply_safe_area_margins() -> void:
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if safe.size.x > 0 and win.x > 0:
		var margin_node := get_node_or_null("SafeMargin") as MarginContainer
		if margin_node:
			var left_pad: int = maxi(24, safe.position.x)
			var right_pad: int = maxi(24, win.x - (safe.position.x + safe.size.x))
			var top_pad: int = maxi(20, safe.position.y)
			var bottom_pad: int = maxi(20, win.y - (safe.position.y + safe.size.y))
			margin_node.add_theme_constant_override("margin_left", left_pad)
			margin_node.add_theme_constant_override("margin_right", right_pad)
			margin_node.add_theme_constant_override("margin_top", top_pad)
			margin_node.add_theme_constant_override("margin_bottom", bottom_pad)


func _refresh_continue_button() -> void:
	if StoryState.has_save():
		var file := FileAccess.open(StoryState.SAVE_PATH, FileAccess.READ)
		if file:
			var parsed = JSON.parse_string(file.get_as_text())
			if parsed is Dictionary:
				_saved_data = parsed
	if _saved_data.is_empty():
		btn_continue.disabled = true
		btn_continue.text = "Lanjutkan"
	else:
		btn_continue.disabled = false
		var saved_name := "Player"
		if _saved_data.has("variables") and _saved_data["variables"] is Dictionary:
			saved_name = str(_saved_data["variables"].get("player_name", "Player"))
		btn_continue.text = "Lanjutkan (%s)" % saved_name


func _start_bg_animation() -> void:
	if bg_texture == null:
		return
	var tw := create_tween().set_loops()
	tw.tween_property(bg_texture, "modulate", Color(0.95, 0.98, 1.0, 1.0), 4.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(bg_texture, "modulate", Color(0.82, 0.88, 0.96, 1.0), 4.0).set_trans(Tween.TRANS_SINE)


func _on_play_pressed() -> void:
	if SceneManager.is_transitioning:
		return
	StoryState.reset()
	PlayerManager.despawn_player()
	if bgm_player:
		bgm_player.stop()
	SceneManager.go_to_scene_raw("res://src/world/intro/intro_cutscene.tscn")


func _on_continue_pressed() -> void:
	if SceneManager.is_transitioning:
		return
	var data := StoryState.load_game()
	if data.is_empty():
		return
	var target_scene := str(data.get("scene_path", "res://src/world/school/class_2A.tscn"))
	var spawn_pos := Vector2(
		float(data.get("spawn_x", 415.0)),
		float(data.get("spawn_y", 256.0))
	)
	if bgm_player:
		bgm_player.stop()
	SceneManager.go_to_scene_position(target_scene, spawn_pos)


func _on_settings_pressed() -> void:
	about_modal.hide()
	settings_modal.visible = not settings_modal.visible


func _on_credits_pressed() -> void:
	settings_modal.hide()
	about_modal.visible = not about_modal.visible


func _on_exit_pressed() -> void:
	get_tree().quit()


func _load_user_settings() -> void:
	var cfg := ConfigFile.new()
	var master_val := 0.85
	var touch_mode := 0
	var fs := false
	if cfg.load(SETTINGS_PATH) == OK:
		master_val = float(cfg.get_value("audio", "master", 0.85))
		_bgm_volume = float(cfg.get_value("audio", "bgm", 0.75))
		touch_mode = int(cfg.get_value("controls", "touch_mode", 0))
		fs = bool(cfg.get_value("display", "fullscreen", false))

	master_slider.set_value_no_signal(master_val)
	bgm_slider.set_value_no_signal(_bgm_volume)
	if touch_option.item_count >= 3:
		touch_option.select(clampi(touch_mode, 0, 2))
	fullscreen_check.set_pressed_no_signal(fs)

	_apply_master_volume(master_val)
	_apply_bgm_volume(_bgm_volume)
	StoryState.set_variable("touch_controls_mode", touch_mode)


func _save_user_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_slider.value)
	cfg.set_value("audio", "bgm", bgm_slider.value)
	cfg.set_value("controls", "touch_mode", touch_option.selected)
	cfg.set_value("display", "fullscreen", fullscreen_check.button_pressed)
	cfg.save(SETTINGS_PATH)


func _apply_master_volume(linear_val: float) -> void:
	var bus := AudioServer.get_bus_index("Master")
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(linear_val, 0.001)))
		AudioServer.set_bus_mute(bus, linear_val <= 0.01)


func _apply_bgm_volume(linear_val: float) -> void:
	_bgm_volume = linear_val
	if bgm_player:
		bgm_player.volume_db = linear_to_db(maxf(linear_val, 0.001)) - 4.0


func _on_master_volume_changed(val: float) -> void:
	_apply_master_volume(val)
	_save_user_settings()


func _on_bgm_volume_changed(val: float) -> void:
	_apply_bgm_volume(val)
	_save_user_settings()


func _on_touch_mode_changed(idx: int) -> void:
	StoryState.set_variable("touch_controls_mode", idx)
	_save_user_settings()


func _on_fullscreen_toggled(toggled: bool) -> void:
	if OS.has_feature("mobile"):
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if toggled else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(mode)
	_save_user_settings()
