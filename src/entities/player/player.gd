extends CharacterBody2D

# ============================================================
# player.gd — Unified Player Controller (Walk/Run + Bicycle + Kayak + Wind + Inventory + Almanac)
# ============================================================

enum TravelState { ON_FOOT, BICYCLE, KAYAK }

signal travel_state_changed(state_name: String)

@export_group("Foot Movement")
@export var speed: float = 150.0
@export var run_speed: float = 250.0

@export_group("Vehicle & Mobility")
@export var current_state: TravelState = TravelState.ON_FOOT
@export var auto_surf_enabled: bool = true
@export var bike_speed: float = 270.0
@export var bike_acceleration: float = 12.0
@export var bike_friction: float = 8.0
@export var kayak_speed: float = 160.0
@export var kayak_acceleration: float = 2.0
@export var kayak_friction: float = 0.9

@export_group("Wind Waker Sailing Physics")
@export var wind_vector: Vector2 = Vector2.RIGHT
@export var wind_strength: float = 65.0
@export var wind_boost_factor: float = 0.5
@export var wind_penalty_factor: float = 0.4
@export var wind_drift_factor: float = 0.28

@export_group("Camera")
## Priority PCam inventory saat terbuka — lebih tinggi dari PCam gameplay (10)
@export var inventory_pcam_active_priority: int = 20
## Priority PCam inventory saat tertutup
@export var inventory_pcam_inactive_priority: int = 0

@onready var sprite: Sprite2D = get_node_or_null("Anim")
@onready var inventory_pcam: Node2D = get_node_or_null("InventoryPCam")
@onready var inventory_ui: CanvasLayer = get_node_or_null("InventoryUI")
@onready var animation_tree: AnimationTree = get_node_or_null("%AnimationTree")
@onready var animation_player: AnimationPlayer = get_node_or_null("AnimationPlayer")

# Vehicle & HUD nodes (optional for legacy test scenes like quest_flow_testing)
@onready var terrain_detector: Area2D = get_node_or_null("TerrainDetector")
@onready var vehicle_visuals: Node2D = get_node_or_null("VehicleVisuals")
@onready var bike_visual: Node2D = get_node_or_null("VehicleVisuals/BikeVisual")
@onready var kayak_visual: Polygon2D = get_node_or_null("VehicleVisuals/KayakVisual")
@onready var hud_layer: CanvasLayer = get_node_or_null("HUD")
@onready var wind_compass: Control = get_node_or_null("HUD/WindCompass")
@onready var compass_arrow: Line2D = get_node_or_null("HUD/WindCompass/VBox/CompassIcon/Arrow")
@onready var wind_label: Label = get_node_or_null("HUD/WindCompass/VBox/WindLabel")
@onready var mode_badge: Control = get_node_or_null("HUD/ModeBadge")
@onready var mode_label: Label = get_node_or_null("HUD/ModeBadge/ModeLabel")
@onready var alert_label: Label = get_node_or_null("HUD/AlertLabel")

var last_direction: Vector2 = Vector2.DOWN
var is_interacting: bool = false
var _is_inventory_open: bool = false

# Terrain checks
var is_in_water: bool = false
var is_near_water: bool = false
var _alert_fade_timer: float = 0.0

# External movement variables
var is_controlled_externally: bool = false
var external_direction: Vector2 = Vector2.ZERO
var external_move_timer: float = 0.0
var external_speed: float = 0.0

# Reference to AudioManager autoload
var audio_manager := AudioManager

# Track footstep state
var _was_moving: bool = false
var _current_surface: String = "sand" # TODO: Replace with actual surface detection

func _ready() -> void:
	add_to_group("player")
	if PlayerManager._player == null or not is_instance_valid(PlayerManager._player):
		PlayerManager._player = self
	if inventory_pcam:
		inventory_pcam.set_priority(inventory_pcam_inactive_priority)
		inventory_pcam.set_tween_on_load(false)
	if alert_label:
		alert_label.text = ""
	_update_vehicle_visuals()
	_update_vehicle_hud(0.0)

func _unhandled_input(event: InputEvent) -> void:
	if SceneManager.is_transitioning:
		return

	if event.is_action_pressed("inventory"):
		if _is_inventory_open:
			_close_inventory()
			get_viewport().set_input_as_handled()
		elif not is_interacting and not GameplayManager.is_minigame_active:
			_open_inventory()
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("almanac"):
		if not GameplayManager.is_minigame_active and (not is_interacting or GameplayManager.is_almanac_open()):
			GameplayManager.toggle_almanac()
			get_viewport().set_input_as_handled()
		return

	if is_interacting or GameplayManager.is_minigame_active:
		return

	if event.is_action_pressed("toggle_mount"):
		_toggle_mount()
		get_viewport().set_input_as_handled()
	elif current_state == TravelState.KAYAK and (event.is_action_pressed("rotate_wind") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R)):
		wind_vector = wind_vector.rotated(PI / 4.0)
		show_vehicle_alert("Arah angin: %s" % _get_wind_direction_string(wind_vector))
		get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	if is_controlled_externally:
		external_move_timer -= delta
		if external_move_timer <= 0:
			is_controlled_externally = false
			velocity = Vector2.ZERO
			_stop_footsteps()
			_handle_animation()
		else:
			last_direction = external_direction
			var active_speed = external_speed if external_speed > 0.0 else speed
			velocity = external_direction * active_speed
			if animation_player:
				animation_player.speed_scale = 1.0
			audio_manager.sfx_character.footstep_interval = 0.4
			if not _was_moving:
				audio_manager.play_footstep(_current_surface)
				_was_moving = true
			move_and_slide()
			_handle_animation()
		return

	if is_interacting or SceneManager.is_transitioning:
		velocity = Vector2.ZERO
		_stop_footsteps()
		_update_vehicle_hud(delta)
		return

	_check_terrain()

	if auto_surf_enabled:
		if (current_state == TravelState.ON_FOOT or current_state == TravelState.BICYCLE) and is_in_water:
			_transition_to_state(TravelState.KAYAK)
			show_vehicle_alert("Menunggangi Kayak (Auto-Surf)")
		elif current_state == TravelState.KAYAK and not is_in_water and not is_near_water:
			_transition_to_state(TravelState.ON_FOOT)
			show_vehicle_alert("Mendarat (Turun dari Kayak)")
			velocity = Vector2.ZERO

	var input_dir := Vector2(
		Input.get_axis("ui_left", "ui_right"),
		Input.get_axis("ui_up", "ui_down")
	)
	var touch_dir := TouchInputManager.get_move_vector() if TouchInputManager else Vector2.ZERO
	if touch_dir.length_squared() > input_dir.length_squared():
		input_dir = touch_dir

	match current_state:
		TravelState.ON_FOOT:
			_handle_foot_physics(input_dir)
		TravelState.BICYCLE:
			_stop_footsteps()
			_handle_bike_physics(input_dir, delta)
		TravelState.KAYAK:
			_stop_footsteps()
			_handle_kayak_physics(input_dir, delta)

	move_and_slide()
	_handle_animation()
	_update_vehicle_rotations(delta)
	_update_vehicle_hud(delta)

func _handle_foot_physics(input_dir: Vector2) -> void:
	var is_running := Input.is_key_pressed(KEY_SHIFT) or Input.is_action_pressed("sprint") or (TouchInputManager != null and TouchInputManager.is_sprint_held())
	var current_speed = run_speed if is_running else speed

	if input_dir.length() > 0:
		input_dir = input_dir.normalized()
		last_direction = input_dir
		velocity = input_dir * current_speed
		audio_manager.sfx_character.footstep_interval = 0.25 if is_running else 0.4
		if animation_player:
			animation_player.speed_scale = 1.6 if is_running else 1.0
		if not _was_moving:
			audio_manager.play_footstep(_current_surface)
			_was_moving = true
	else:
		velocity = velocity.move_toward(Vector2.ZERO, current_speed * 0.2)
		_stop_footsteps()

func _handle_bike_physics(input_dir: Vector2, delta: float) -> void:
	if input_dir.length() > 0:
		var move_dir := input_dir.normalized()
		last_direction = move_dir
		var target_vel = move_dir * bike_speed
		velocity = velocity.move_toward(target_vel, bike_acceleration * bike_speed * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, bike_friction * bike_speed * delta)

func _handle_kayak_physics(input_dir: Vector2, delta: float) -> void:
	var wind_dir = wind_vector.normalized()
	if wind_dir == Vector2.ZERO:
		wind_dir = Vector2.RIGHT

	if input_dir.length() > 0:
		var move_dir := input_dir.normalized()
		last_direction = move_dir
		var alignment = move_dir.dot(wind_dir)
		var speed_mod = 1.0
		if alignment > 0.0:
			speed_mod += alignment * wind_boost_factor * (wind_strength / 100.0)
		else:
			speed_mod -= abs(alignment) * wind_penalty_factor * (wind_strength / 100.0)
			speed_mod = max(0.35, speed_mod)
		var target_vel = move_dir * kayak_speed * speed_mod
		velocity = velocity.lerp(target_vel, kayak_acceleration * delta)
	else:
		velocity = velocity.lerp(Vector2.ZERO, kayak_friction * delta)

	var drift_force = wind_dir * wind_strength * wind_drift_factor
	velocity += drift_force * delta
	velocity = velocity.limit_length(kayak_speed * 1.5)

func _stop_footsteps() -> void:
	if _was_moving:
		audio_manager.sfx_character.stop_footstep()
		_was_moving = false
		if animation_player:
			animation_player.speed_scale = 1.0

func _check_terrain() -> void:
	is_in_water = false
	is_near_water = false
	if not terrain_detector:
		return
	for area in terrain_detector.get_overlapping_areas():
		if area.is_in_group("water"):
			is_in_water = true
		if area.is_in_group("shore"):
			is_near_water = true

func _toggle_mount() -> void:
	match current_state:
		TravelState.ON_FOOT:
			if is_in_water or is_near_water:
				_transition_to_state(TravelState.KAYAK)
				show_vehicle_alert("Menunggangi Kayak")
			else:
				_transition_to_state(TravelState.BICYCLE)
				show_vehicle_alert("Menunggangi Sepeda")
		TravelState.BICYCLE:
			_transition_to_state(TravelState.ON_FOOT)
			show_vehicle_alert("Turun dari Sepeda")
		TravelState.KAYAK:
			if is_near_water or not is_in_water:
				_transition_to_state(TravelState.ON_FOOT)
				velocity = Vector2.ZERO
				show_vehicle_alert("Turun dari Kayak")
			else:
				show_vehicle_alert("Tidak bisa turun di air dalam!")

func _transition_to_state(new_state: int) -> void:
	if new_state < 0 or new_state > TravelState.KAYAK:
		return
	current_state = new_state as TravelState
	if current_state != TravelState.ON_FOOT:
		_stop_footsteps()
	_update_vehicle_visuals()
	_update_vehicle_hud(0.0)
	travel_state_changed.emit(get_travel_state_name())

func set_travel_state(state_name: String) -> void:
	match state_name.to_upper():
		"ON_FOOT": _transition_to_state(TravelState.ON_FOOT)
		"BICYCLE": _transition_to_state(TravelState.BICYCLE)
		"KAYAK": _transition_to_state(TravelState.KAYAK)
		_: push_warning("Player: Unknown travel state '%s'" % state_name)

func get_travel_state_name() -> String:
	match current_state:
		TravelState.BICYCLE: return "BICYCLE"
		TravelState.KAYAK: return "KAYAK"
		_: return "ON_FOOT"

func set_wind(direction: Vector2, strength: float) -> void:
	if direction != Vector2.ZERO:
		wind_vector = direction.normalized()
	wind_strength = clamp(strength, 0.0, 150.0)
	_update_vehicle_hud(0.0)

func show_vehicle_alert(text: String) -> void:
	if alert_label:
		alert_label.text = text
		alert_label.modulate.a = 1.0
		_alert_fade_timer = 2.0

func _update_vehicle_visuals() -> void:
	if bike_visual:
		bike_visual.visible = (current_state == TravelState.BICYCLE)
	if kayak_visual:
		kayak_visual.visible = (current_state == TravelState.KAYAK)

func _update_vehicle_rotations(delta: float) -> void:
	if bike_visual and current_state == TravelState.BICYCLE:
		if abs(last_direction.x) > 0.1:
			bike_visual.scale.x = -1.0 if last_direction.x < 0.0 else 1.0
	if kayak_visual:
		if current_state == TravelState.KAYAK:
			if velocity.length() > 10.0:
				var target_rot = velocity.angle() + PI / 2.0
				kayak_visual.rotation = lerp_angle(kayak_visual.rotation, target_rot, 7.0 * delta)
		else:
			kayak_visual.rotation = 0.0

func _update_vehicle_hud(delta: float) -> void:
	if wind_compass:
		wind_compass.visible = (current_state == TravelState.KAYAK)
	if compass_arrow and current_state == TravelState.KAYAK:
		compass_arrow.rotation = wind_vector.angle()
	if wind_label and current_state == TravelState.KAYAK:
		wind_label.text = "Angin: %s (%d)\n[R] Putar Angin" % [_get_wind_direction_string(wind_vector), int(wind_strength)]
	if mode_badge and mode_label:
		if current_state == TravelState.ON_FOOT:
			mode_badge.visible = false
		else:
			mode_badge.visible = true
			var mode_str = "Sepeda" if current_state == TravelState.BICYCLE else "Kayak"
			mode_label.text = "Mode: %s (%d px/s) | [M] Turun" % [mode_str, int(velocity.length())]

	if alert_label and _alert_fade_timer > 0.0:
		_alert_fade_timer -= delta
		if _alert_fade_timer <= 0.0:
			alert_label.text = ""
		else:
			alert_label.modulate.a = clamp(_alert_fade_timer / 0.5, 0.0, 1.0)

func _get_wind_direction_string(vec: Vector2) -> String:
	var angle = rad_to_deg(vec.angle())
	if angle < 0: angle += 360.0
	if angle >= 337.5 or angle < 22.5: return "Timur"
	if angle >= 22.5 and angle < 67.5: return "Tenggara"
	if angle >= 67.5 and angle < 112.5: return "Selatan"
	if angle >= 112.5 and angle < 157.5: return "Barat Daya"
	if angle >= 157.5 and angle < 202.5: return "Barat"
	if angle >= 202.5 and angle < 247.5: return "Barat Laut"
	if angle >= 247.5 and angle < 292.5: return "Utara"
	return "Timur Laut"

# -------------------------------------------------------
# Inventory
# -------------------------------------------------------

func _open_inventory() -> void:
	if not inventory_ui:
		return
	is_interacting = true
	_is_inventory_open = true
	if inventory_pcam:
		inventory_pcam.set_priority(inventory_pcam_active_priority)
		var tween_duration: float = inventory_pcam.get_tween_duration()
		await get_tree().create_timer(tween_duration).timeout
	inventory_ui.show()

func _close_inventory() -> void:
	if not inventory_ui:
		_is_inventory_open = false
		is_interacting = false
		return
	inventory_ui.hide()
	_is_inventory_open = false
	if inventory_pcam:
		inventory_pcam.set_priority(inventory_pcam_inactive_priority)
		var tween_duration: float = inventory_pcam.get_tween_duration()
		await get_tree().create_timer(tween_duration).timeout
	is_interacting = false

# -------------------------------------------------------
# Animation & External Cutscene Movement
# -------------------------------------------------------

func move_externally(dir: Vector2, time: float, custom_speed: float = 0.0) -> void:
	external_direction = dir
	external_move_timer = time
	external_speed = custom_speed
	is_controlled_externally = true

func set_direction(dir: Vector2) -> void:
	last_direction = dir
	_handle_animation()

func _handle_animation() -> void:
	if not animation_tree:
		return
	var is_moving: bool = velocity.length() > 0.5 and current_state == TravelState.ON_FOOT
	animation_tree.set("parameters/conditions/walk", is_moving)
	animation_tree.set("parameters/conditions/idle", not is_moving)
	var blend_pos = Vector2(round(last_direction.x), round(last_direction.y))
	animation_tree.set("parameters/idle/blend_position", blend_pos)
	animation_tree.set("parameters/walk/blend_position", blend_pos)
