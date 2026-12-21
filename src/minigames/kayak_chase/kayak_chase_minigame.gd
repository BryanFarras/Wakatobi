extends Control

signal chase_completed(success: bool)
signal chase_cancelled

const TEX_PROPS := preload("res://assets/textures/props/padang_lamun_props.png")
const SFX_SPLASH := preload("res://assets/audio/sfx/quest2/kayak_splash.wav")

enum HazardType { CORAL, NET, CURRENT }

@onready var play_area: Control = %PlayArea
@onready var player_kayak: TextureRect = %PlayerKayak
@onready var poacher_boat: TextureRect = %PoacherBoat
@onready var progress_bar: ProgressBar = %ProgressBar
@onready var status_label: Label = %StatusLabel
@onready var hearts_label: Label = %HeartsLabel
@onready var boost_btn: Button = %BtnBoost
@onready var left_btn: Button = %BtnLeft
@onready var right_btn: Button = %BtnRight
@onready var cancel_btn: Button = %BtnCancel
@onready var retry_modal: PanelContainer = %RetryModal
@onready var btn_retry: Button = %BtnRetry
@onready var btn_abort: Button = %BtnAbort
@onready var sfx_player: AudioStreamPlayer = %SfxPlayer

var _is_playing: bool = false
var _progress: float = 15.0
var _hearts: int = 3
var _invuln_timer: float = 0.0
var _boost_timer: float = 0.0
var _boost_cooldown: float = 0.0
var _current_bonus_timer: float = 0.0
var _spawn_timer: float = 0.55
var _elapsed: float = 0.0

var _target_x: float = -1.0
var _drag_touch_idx: int = -1
var _hold_left: bool = false
var _hold_right: bool = false
var _hazards: Array[Dictionary] = []

var _coral_atlas: AtlasTexture
var _net_atlas: AtlasTexture


func _ready() -> void:
	_coral_atlas = AtlasTexture.new()
	_coral_atlas.atlas = TEX_PROPS
	_coral_atlas.region = Rect2(64, 0, 64, 32)

	_net_atlas = AtlasTexture.new()
	_net_atlas.atlas = TEX_PROPS
	_net_atlas.region = Rect2(0, 32, 64, 32)

	cancel_btn.pressed.connect(func(): _abort_minigame())
	btn_abort.pressed.connect(func(): _abort_minigame())
	btn_retry.pressed.connect(_reset_and_start)

	left_btn.button_down.connect(func(): _hold_left = true; _target_x = -1.0)
	left_btn.button_up.connect(func(): _hold_left = false)
	right_btn.button_down.connect(func(): _hold_right = true; _target_x = -1.0)
	right_btn.button_up.connect(func(): _hold_right = false)
	boost_btn.pressed.connect(_activate_boost)

	play_area.gui_input.connect(_on_play_area_input)
	_apply_safe_area_margins()
	_reset_and_start()


func _apply_safe_area_margins() -> void:
	var margin := get_node_or_null("SafeMargin") as MarginContainer
	if margin == null:
		return
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if safe.size.x > 0 and win.x > 0:
		margin.add_theme_constant_override("margin_left", maxi(18, safe.position.x))
		margin.add_theme_constant_override("margin_right", maxi(18, win.x - (safe.position.x + safe.size.x)))
		margin.add_theme_constant_override("margin_top", maxi(14, safe.position.y))
		margin.add_theme_constant_override("margin_bottom", maxi(14, win.y - (safe.position.y + safe.size.y)))


func _reset_and_start() -> void:
	_clear_hazards()
	_progress = 15.0
	_hearts = 3
	_invuln_timer = 0.0
	_boost_timer = 0.0
	_boost_cooldown = 0.0
	_current_bonus_timer = 0.0
	_spawn_timer = 0.5
	_target_x = -1.0
	_drag_touch_idx = -1
	_hold_left = false
	_hold_right = false
	_is_playing = true
	retry_modal.hide()

	var aw := play_area.size.x if play_area.size.x > 100.0 else 1200.0
	var ah := play_area.size.y if play_area.size.y > 100.0 else 580.0
	player_kayak.position = Vector2(aw * 0.5 - player_kayak.size.x * 0.5, ah * 0.72)
	poacher_boat.position = Vector2(aw * 0.5 - poacher_boat.size.x * 0.5, 42.0)
	_update_hud()


func _clear_hazards() -> void:
	for h in _hazards:
		var node = h.get("node")
		if is_instance_valid(node):
			node.queue_free()
	_hazards.clear()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_playing:
		return
	if event.is_action_pressed("ui_cancel"):
		_abort_minigame()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("sprint"):
		_activate_boost()
		get_viewport().set_input_as_handled()


func _on_play_area_input(event: InputEvent) -> void:
	if not _is_playing:
		return
	if event is InputEventScreenTouch:
		var tev := event as InputEventScreenTouch
		if tev.pressed:
			_drag_touch_idx = tev.index
			_target_x = tev.position.x
		elif tev.index == _drag_touch_idx:
			_drag_touch_idx = -1
	elif event is InputEventScreenDrag:
		var dev := event as InputEventScreenDrag
		if dev.index == _drag_touch_idx:
			_target_x = dev.position.x
	elif event is InputEventMouseButton and _drag_touch_idx == -1:
		var mev := event as InputEventMouseButton
		if mev.button_index == MOUSE_BUTTON_LEFT and mev.pressed:
			_target_x = mev.position.x
	elif event is InputEventMouseMotion and _drag_touch_idx == -1 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_target_x = (event as InputEventMouseMotion).position.x


func _activate_boost() -> void:
	if not _is_playing or _boost_cooldown > 0.0:
		return
	_boost_timer = 1.15
	_boost_cooldown = 2.2
	if sfx_player:
		sfx_player.stream = SFX_SPLASH
		sfx_player.play()


func force_complete_for_test(success: bool) -> void:
	_is_playing = false
	_clear_hazards()
	if success:
		_progress = 100.0
		_update_hud()
		chase_completed.emit(true)
	else:
		_hearts = 0
		_update_hud()
		chase_completed.emit(false)


func _abort_minigame() -> void:
	_is_playing = false
	_clear_hazards()
	chase_cancelled.emit()


func _process(delta: float) -> void:
	if not _is_playing:
		return

	_elapsed += delta
	_invuln_timer = maxf(0.0, _invuln_timer - delta)
	_boost_timer = maxf(0.0, _boost_timer - delta)
	_boost_cooldown = maxf(0.0, _boost_cooldown - delta)
	_current_bonus_timer = maxf(0.0, _current_bonus_timer - delta)

	var area_w := maxf(play_area.size.x, 640.0)
	var area_h := maxf(play_area.size.y, 400.0)

	# 1. Steer player kayak (Keyboard + Virtual Buttons + Touch Drag)
	var steer_dir := Input.get_axis("ui_left", "ui_right")
	if _hold_left:
		steer_dir -= 1.0
	if _hold_right:
		steer_dir += 1.0
	steer_dir = clampf(steer_dir, -1.0, 1.0)

	var kayak_cx := player_kayak.position.x + player_kayak.size.x * 0.5
	var max_x := area_w - 60.0
	if absf(steer_dir) > 0.05:
		_target_x = -1.0
		kayak_cx += steer_dir * 420.0 * delta
	elif _target_x >= 0.0:
		kayak_cx = lerpf(kayak_cx, _target_x, minf(1.0, 11.0 * delta))

	kayak_cx = clampf(kayak_cx, 60.0, max_x)
	player_kayak.position.x = kayak_cx - player_kayak.size.x * 0.5
	player_kayak.position.y = area_h * 0.72 + sin(_elapsed * 6.0) * 3.0

	if _invuln_timer > 0.0:
		player_kayak.modulate.a = 0.45 if int(_elapsed * 16.0) % 2 == 0 else 1.0
	else:
		player_kayak.modulate.a = 1.0

	# 2. Catch-up speed & poacher boat sway
	var rate := 6.8
	if _boost_timer > 0.0:
		rate *= 1.85
	if _current_bonus_timer > 0.0:
		rate *= 1.75
	_progress = minf(100.0, _progress + rate * delta)

	var poach_x := area_w * 0.5 + sin(_elapsed * 1.45) * (area_w * 0.25) - poacher_boat.size.x * 0.5
	var poach_y := lerpf(36.0, area_h * 0.34, _progress / 100.0)
	poacher_boat.position = Vector2(clampf(poach_x, 48.0, area_w - 144.0), poach_y)

	# 3. Spawn & advance hazards / boost currents
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = randf_range(0.58, 0.92)
		_spawn_hazard(area_w)

	var scroll_speed := 285.0
	if _boost_timer > 0.0 or _current_bonus_timer > 0.0:
		scroll_speed *= 1.45

	var kayak_rect := Rect2(player_kayak.position + Vector2(12, 10), player_kayak.size - Vector2(24, 20))
	for i in range(_hazards.size() - 1, -1, -1):
		var h := _hazards[i]
		var node := h["node"] as Control
		if not is_instance_valid(node):
			_hazards.remove_at(i)
			continue
		node.position.y += scroll_speed * delta
		var hrect := Rect2(node.position + Vector2(6, 4), node.size - Vector2(12, 8))
		if kayak_rect.intersects(hrect):
			var htype := int(h["type"])
			node.queue_free()
			_hazards.remove_at(i)
			if htype == HazardType.CURRENT:
				_current_bonus_timer = 1.25
				_progress = minf(100.0, _progress + 4.5)
				if sfx_player:
					sfx_player.stream = SFX_SPLASH
					sfx_player.play()
			else:
				if _invuln_timer <= 0.0:
					_hearts -= 1
					_invuln_timer = 1.15
					_progress = maxf(5.0, _progress - 8.5)
					if _hearts <= 0:
						_hearts = 0
						_is_playing = false
						retry_modal.show()
						_update_hud()
						return
			continue

		if node.position.y > area_h + 60.0:
			node.queue_free()
			_hazards.remove_at(i)

	_update_hud()
	if _progress >= 100.0:
		force_complete_for_test(true)


func _spawn_hazard(area_w: float) -> void:
	var roll := randf()
	var lane_x := randf_range(64.0, maxf(120.0, area_w - 136.0))
	var node: Control
	var htype: int

	if roll < 0.34:
		htype = HazardType.CURRENT
		var panel := Panel.new()
		panel.custom_minimum_size = Vector2(72, 48)
		panel.size = Vector2(72, 48)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.24, 0.85, 0.92, 0.55)
		sb.border_color = Color(0.95, 0.98, 1.0, 0.9)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		panel.add_theme_stylebox_override("panel", sb)
		var lbl := Label.new()
		lbl.text = "ARUS ↑↑"
		lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		panel.add_child(lbl)
		node = panel
	else:
		htype = HazardType.CORAL if roll < 0.68 else HazardType.NET
		var tr := TextureRect.new()
		tr.texture = _coral_atlas if htype == HazardType.CORAL else _net_atlas
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.custom_minimum_size = Vector2(88, 44)
		tr.size = Vector2(88, 44)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node = tr

	node.position = Vector2(lane_x, -56.0)
	play_area.add_child(node)
	_hazards.append({"type": htype, "node": node})


func _update_hud() -> void:
	progress_bar.value = _progress
	var h_str := ""
	for i in range(3):
		h_str += "♥ " if i < _hearts else "♡ "
	hearts_label.text = "Stamina: " + h_str.strip_edges()

	if _boost_cooldown > 0.0:
		boost_btn.disabled = true
		boost_btn.text = "Dayung (%.1fs)" % _boost_cooldown
	else:
		boost_btn.disabled = false
		boost_btn.text = "DAYUNG CEPAT!"

	if _current_bonus_timer > 0.0 or _boost_timer > 0.0:
		status_label.text = "Kecepatan Arus Tinggi! Potong jalur perahu pemburu!"
	else:
		status_label.text = "Geser layar / A-D untuk hindari karang & jaring! Kejar pemburu!"
