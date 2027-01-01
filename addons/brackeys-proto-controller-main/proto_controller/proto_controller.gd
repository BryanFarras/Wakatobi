# ProtoController v1.0 by Brackeys (Adapted for Fixed 3rd-Person Isometric)
# CC0 License

extends CharacterBody3D

enum MovementAlignment {
	## W/S/A/D move Up/Down/Left/Right on screen; diagonals move along the 45° isometric grid axes.
	SCREEN_RELATIVE,
	## Single keys W/S/A/D move directly along the 45° diagonal isometric world axes (N/S/W/E).
	ISOMETRIC_DIAGONAL_AXES,
}

## Can we move around?
@export var can_move : bool = true
## Are we affected by gravity?
@export var has_gravity : bool = true
## Can we press to jump?
@export var can_jump : bool = true
## Can we hold to run?
@export var can_sprint : bool = true
## Can we press to enter freefly mode (noclip)?
@export var can_freefly : bool = false

@export_group("Speeds")
## Normal movement speed.
@export var base_speed : float = 7.0
## Speed of jump.
@export var jump_velocity : float = 5.0
## How fast do we run?
@export var sprint_speed : float = 11.0
## How fast do we freefly?
@export var freefly_speed : float = 25.0
## How quickly the facing indicator rotates toward movement direction.
@export var turn_speed : float = 20.0

@export_group("Isometric Camera")
## Keep camera locked at a fixed isometric angle (disables mouse rotation).
@export var fixed_camera_angle : bool = true
## Toggle true orthographic projection vs TOEM-style low-FOV isometric perspective.
@export var use_orthographic : bool = false
## Downward tilt angle in degrees (-35.264 is true mathematical isometric pitch).
@export_range(-80.0, -15.0, 0.001) var camera_pitch_degrees : float = -35.264
## Horizontal diagonal angle in degrees (-45 views North-East at an exact 45° isometric angle).
@export_range(-180.0, 180.0, 1.0) var camera_yaw_degrees : float = -45.0
## Distance from character pivot in perspective mode.
@export_range(8.0, 60.0, 0.5) var camera_distance : float = 26.0
## Low field-of-view in degrees for isometric perspective look.
@export_range(15.0, 60.0, 0.5) var camera_fov : float = 25.0
## Visible vertical size in meters when use_orthographic is true.
@export_range(5.0, 40.0, 0.5) var camera_ortho_size : float = 11.5
## Target offset above character feet.
@export var camera_target_offset : Vector3 = Vector3(0.0, 0.9, 0.0)
## Exponential smoothing factor for camera follow (0 = instant lock).
@export_range(0.0, 30.0, 0.5) var camera_follow_smoothing : float = 12.0

@export_group("Isometric Movement")
## Snap movement direction to exact 45° increments (8-directional isometric movement).
@export var snap_movement_to_45_degrees : bool = true
## How WASD maps onto the fixed 45° isometric camera.
@export var movement_alignment : MovementAlignment = MovementAlignment.SCREEN_RELATIVE

@export_group("Camera Zoom & Optional Orbit")
## Scroll mouse wheel to zoom in or out.
@export var allow_mouse_wheel_zoom : bool = true
## Zoom step per mouse wheel notch (meters in perspective, size units in orthographic).
@export_range(0.25, 8.0, 0.25) var zoom_step : float = 2.0
## Closest camera distance in perspective mode.
@export_range(5.0, 40.0, 0.5) var min_zoom_distance : float = 10.0
## Farthest camera distance in perspective mode.
@export_range(15.0, 100.0, 0.5) var max_zoom_distance : float = 55.0
## Closest orthographic size.
@export_range(3.0, 25.0, 0.5) var min_ortho_size : float = 5.0
## Farthest orthographic size.
@export_range(10.0, 60.0, 0.5) var max_ortho_size : float = 35.0
## Smoothing factor for camera zoom (0 = instant).
@export_range(0.0, 35.0, 0.5) var camera_control_smoothing : float = 18.0
## Hold Right Mouse Button to rotate camera (ignored while fixed_camera_angle is true).
@export var allow_right_click_rotate : bool = false
## Also tilt vertical pitch when dragging up/down with Right Mouse Button.
@export var allow_pitch_tilt : bool = false
## Mouse rotation sensitivity in degrees per pixel.
@export_range(0.05, 1.5, 0.01) var mouse_rotate_sensitivity : float = 0.25
## Minimum (steepest top-down) pitch angle in degrees.
@export_range(-85.0, -20.0, 0.5) var min_pitch_degrees : float = -70.0
## Maximum (shallowest) pitch angle in degrees.
@export_range(-70.0, -10.0, 0.5) var max_pitch_degrees : float = -20.0
## Capture & hide mouse cursor while holding right-click.
@export var capture_mouse_on_rotate : bool = true

@export_group("Direction Arrow")
## Show the 3D arrow showing facing / movement direction.
@export var show_direction_arrow : bool = true
## Arrow color while standing still (shows facing direction).
@export var arrow_idle_color : Color = Color(1.0, 0.84, 0.2, 1.0)
## Arrow color while actively moving.
@export var arrow_moving_color : Color = Color(0.25, 0.96, 0.62, 1.0)

@export_group("Input Actions")
## Name of Input Action to move Left.
@export var input_left : String = "ui_left"
## Name of Input Action to move Right.
@export var input_right : String = "ui_right"
## Name of Input Action to move Forward.
@export var input_forward : String = "ui_up"
## Name of Input Action to move Backward.
@export var input_back : String = "ui_down"
## Name of Input Action to Jump.
@export var input_jump : String = "ui_accept"
## Name of Input Action to Sprint.
@export var input_sprint : String = "sprint"
## Name of Input Action to toggle freefly mode.
@export var input_freefly : String = "freefly"

var move_speed : float = 0.0
var freeflying : bool = false
var facing_direction : Vector3 = Vector3(0.0, 0.0, -1.0)

var _arrow_material : StandardMaterial3D
var _is_rotating_camera : bool = false
var _saved_mouse_pos : Vector2 = Vector2.ZERO
var _target_yaw_degrees : float = -45.0
var _target_pitch_degrees : float = -35.264
var _target_distance : float = 26.0
var _target_ortho_size : float = 11.5

## IMPORTANT REFERENCES
@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var collider: CollisionShape3D = $Collider
@onready var direction_pivot: Node3D = $DirectionPivot
@onready var direction_arrow: Node3D = $DirectionPivot/DirectionArrow
@onready var arrow_shaft: MeshInstance3D = $DirectionPivot/DirectionArrow/ArrowShaft
@onready var arrow_head: MeshInstance3D = $DirectionPivot/DirectionArrow/ArrowHead


func _ready() -> void:
	check_input_mappings()
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_target_yaw_degrees = camera_yaw_degrees
	_target_pitch_degrees = camera_pitch_degrees
	_target_distance = camera_distance
	_target_ortho_size = camera_ortho_size
	_setup_direction_arrow()
	_configure_isometric_camera(true)


func _input(event: InputEvent) -> void:
	if _is_rotating_camera and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and not mb.pressed:
			_stop_camera_rotation()


func _unhandled_input(event: InputEvent) -> void:
	var can_orbit := (not fixed_camera_angle) and allow_right_click_rotate

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if can_orbit and mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_start_camera_rotation()
			else:
				_stop_camera_rotation()

		elif allow_mouse_wheel_zoom and mb.pressed:
			var step_factor := mb.factor if mb.factor > 0.0 else 1.0
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				if use_orthographic:
					_target_ortho_size = clampf(_target_ortho_size - zoom_step * 0.6 * step_factor, min_ortho_size, max_ortho_size)
				else:
					_target_distance = clampf(_target_distance - zoom_step * step_factor, min_zoom_distance, max_zoom_distance)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				if use_orthographic:
					_target_ortho_size = clampf(_target_ortho_size + zoom_step * 0.6 * step_factor, min_ortho_size, max_ortho_size)
				else:
					_target_distance = clampf(_target_distance + zoom_step * step_factor, min_zoom_distance, max_zoom_distance)

	elif _is_rotating_camera and can_orbit and event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_target_yaw_degrees -= mm.relative.x * mouse_rotate_sensitivity
		if allow_pitch_tilt:
			_target_pitch_degrees = clampf(
				_target_pitch_degrees - mm.relative.y * mouse_rotate_sensitivity,
				min_pitch_degrees,
				max_pitch_degrees
			)

	# Toggle freefly mode
	if can_freefly and InputMap.has_action(input_freefly) and Input.is_action_just_pressed(input_freefly):
		if not freeflying:
			enable_freefly()
		else:
			disable_freefly()


func _process(delta: float) -> void:
	if fixed_camera_angle and _is_rotating_camera:
		_stop_camera_rotation()
	elif _is_rotating_camera and DisplayServer.get_name() != "headless" and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_stop_camera_rotation()
	_update_camera_orbit_and_zoom(delta)


func _physics_process(delta: float) -> void:
	var input_dir := Vector2.ZERO
	if can_move:
		input_dir = Input.get_vector(input_left, input_right, input_forward, input_back)

	var move_dir := _get_isometric_move_dir(input_dir)
	var is_moving := move_dir.length_squared() > 0.0001

	if is_moving:
		facing_direction = move_dir.normalized()

	_update_direction_indicator(delta, is_moving)

	# If freeflying, handle freefly and nothing else
	if can_freefly and freeflying:
		var motion := move_dir * freefly_speed * delta
		move_and_collide(motion)
		_update_camera_follow(delta)
		return

	# Apply gravity to velocity
	if has_gravity and not is_on_floor():
		velocity += get_gravity() * delta

	# Apply jumping
	if can_jump and Input.is_action_just_pressed(input_jump) and is_on_floor():
		velocity.y = jump_velocity

	# Modify speed based on sprinting
	if can_sprint and Input.is_action_pressed(input_sprint):
		move_speed = sprint_speed
	else:
		move_speed = base_speed

	# Apply desired movement to velocity
	if can_move:
		if is_moving:
			var input_strength := 1.0 if snap_movement_to_45_degrees else clampf(input_dir.length(), 0.0, 1.0)
			velocity.x = facing_direction.x * move_speed * input_strength
			velocity.z = facing_direction.z * move_speed * input_strength
		else:
			velocity.x = move_toward(velocity.x, 0.0, move_speed)
			velocity.z = move_toward(velocity.z, 0.0, move_speed)
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	move_and_slide()
	_update_camera_follow(delta)


func _start_camera_rotation() -> void:
	_is_rotating_camera = true
	if capture_mouse_on_rotate and DisplayServer.get_name() != "headless":
		_saved_mouse_pos = get_viewport().get_mouse_position()
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _stop_camera_rotation() -> void:
	if not _is_rotating_camera:
		return
	_is_rotating_camera = false
	if capture_mouse_on_rotate and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		get_viewport().warp_mouse(_saved_mouse_pos)


func _configure_isometric_camera(snap_immediately: bool = false) -> void:
	# Decouple camera rig transform from character body so camera holds a fixed world isometric angle
	head.top_level = true
	head.rotation = Vector3(deg_to_rad(camera_pitch_degrees), deg_to_rad(camera_yaw_degrees), 0.0)
	if snap_immediately:
		head.global_position = global_position + camera_target_offset
	_apply_camera_projection()
	camera.make_current()


func _apply_camera_projection() -> void:
	camera.position = Vector3(0.0, 0.0, camera_distance)
	camera.rotation = Vector3.ZERO
	camera.near = 0.1
	camera.far = 250.0
	if use_orthographic:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = camera_ortho_size
	else:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = camera_fov


func _update_camera_orbit_and_zoom(delta: float) -> void:
	if fixed_camera_angle:
		_target_yaw_degrees = camera_yaw_degrees
		_target_pitch_degrees = camera_pitch_degrees

	if camera_control_smoothing <= 0.0:
		if not fixed_camera_angle:
			camera_yaw_degrees = _target_yaw_degrees
			camera_pitch_degrees = _target_pitch_degrees
		camera_distance = _target_distance
		camera_ortho_size = _target_ortho_size
	else:
		var weight := 1.0 - exp(-camera_control_smoothing * delta)
		if not fixed_camera_angle:
			var yaw_rad := lerp_angle(deg_to_rad(camera_yaw_degrees), deg_to_rad(_target_yaw_degrees), weight)
			camera_yaw_degrees = rad_to_deg(yaw_rad)
			_target_yaw_degrees = rad_to_deg(wrapf(deg_to_rad(_target_yaw_degrees), -PI, PI))
			camera_pitch_degrees = lerpf(camera_pitch_degrees, _target_pitch_degrees, weight)
		camera_distance = lerpf(camera_distance, _target_distance, weight)
		camera_ortho_size = lerpf(camera_ortho_size, _target_ortho_size, weight)

	head.rotation = Vector3(deg_to_rad(camera_pitch_degrees), deg_to_rad(camera_yaw_degrees), 0.0)
	_apply_camera_projection()


func _update_camera_follow(delta: float) -> void:
	var target_pos := global_position + camera_target_offset
	if camera_follow_smoothing <= 0.0:
		head.global_position = target_pos
	else:
		var weight := 1.0 - exp(-camera_follow_smoothing * delta)
		head.global_position = head.global_position.lerp(target_pos, weight)


func _get_isometric_move_dir(input_dir: Vector2) -> Vector3:
	if input_dir.length_squared() <= 0.0001:
		return Vector3.ZERO

	var raw_dir: Vector3
	if movement_alignment == MovementAlignment.ISOMETRIC_DIAGONAL_AXES:
		# Rotate input 45° so single keys align directly with world axes (45° diagonals on screen)
		var rot_input := input_dir.rotated(-PI / 4.0)
		var yaw_rad := deg_to_rad(camera_yaw_degrees)
		var cam_right := Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad))
		var cam_back := Vector3(sin(yaw_rad), 0.0, cos(yaw_rad))
		raw_dir = (cam_right * rot_input.x + cam_back * rot_input.y).normalized()
	else:
		# Exact camera-relative XZ vectors derived directly from camera_yaw_degrees (zero matrix drift)
		var yaw_rad := deg_to_rad(camera_yaw_degrees)
		var cam_right := Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad))
		var cam_back := Vector3(sin(yaw_rad), 0.0, cos(yaw_rad))
		raw_dir = (cam_right * input_dir.x + cam_back * input_dir.y).normalized()

	if snap_movement_to_45_degrees:
		var step := PI / 4.0 # Exact 45-degree increments
		var snapped_angle := roundf(atan2(raw_dir.x, raw_dir.z) / step) * step
		return Vector3(sin(snapped_angle), 0.0, cos(snapped_angle)).normalized()

	return raw_dir


func _setup_direction_arrow() -> void:
	if not is_instance_valid(direction_arrow):
		return
	direction_arrow.visible = show_direction_arrow
	_arrow_material = StandardMaterial3D.new()
	_arrow_material.albedo_color = arrow_idle_color
	_arrow_material.roughness = 0.35
	_arrow_material.emission_enabled = true
	_arrow_material.emission = arrow_idle_color * 0.35
	if is_instance_valid(arrow_shaft):
		arrow_shaft.material_override = _arrow_material
	if is_instance_valid(arrow_head):
		arrow_head.material_override = _arrow_material

	# Start facing camera-up (exact 45° away from camera on XZ plane)
	var yaw_rad := deg_to_rad(camera_yaw_degrees)
	var initial_forward := -Vector3(sin(yaw_rad), 0.0, cos(yaw_rad)).normalized()
	if initial_forward.length_squared() > 0.001:
		facing_direction = initial_forward
		direction_pivot.rotation.y = atan2(-facing_direction.x, -facing_direction.z)


func _update_direction_indicator(delta: float, is_moving: bool) -> void:
	if not is_instance_valid(direction_pivot) or not is_instance_valid(direction_arrow):
		return
	direction_arrow.visible = show_direction_arrow
	var target_yaw := atan2(-facing_direction.x, -facing_direction.z)
	var rot_weight := 1.0 - exp(-turn_speed * delta)
	direction_pivot.rotation.y = lerp_angle(direction_pivot.rotation.y, target_yaw, rot_weight)

	var target_scale_z := 1.15 if is_moving else 1.0
	direction_arrow.scale.z = lerpf(direction_arrow.scale.z, target_scale_z, 1.0 - exp(-14.0 * delta))

	if _arrow_material:
		var target_col := arrow_moving_color if is_moving else arrow_idle_color
		_arrow_material.albedo_color = _arrow_material.albedo_color.lerp(target_col, 1.0 - exp(-12.0 * delta))
		_arrow_material.emission = _arrow_material.albedo_color * 0.35


func enable_freefly() -> void:
	collider.disabled = true
	freeflying = true
	velocity = Vector3.ZERO


func disable_freefly() -> void:
	collider.disabled = false
	freeflying = false


## Checks if some Input Actions haven't been created.
## Disables functionality accordingly.
func check_input_mappings() -> void:
	if can_move and not InputMap.has_action(input_left):
		push_error("Movement disabled. No InputAction found for input_left: " + input_left)
		can_move = false
	if can_move and not InputMap.has_action(input_right):
		push_error("Movement disabled. No InputAction found for input_right: " + input_right)
		can_move = false
	if can_move and not InputMap.has_action(input_forward):
		push_error("Movement disabled. No InputAction found for input_forward: " + input_forward)
		can_move = false
	if can_move and not InputMap.has_action(input_back):
		push_error("Movement disabled. No InputAction found for input_back: " + input_back)
		can_move = false
	if can_jump and not InputMap.has_action(input_jump):
		push_error("Jumping disabled. No InputAction found for input_jump: " + input_jump)
		can_jump = false
	if can_sprint and not InputMap.has_action(input_sprint):
		push_error("Sprinting disabled. No InputAction found for input_sprint: " + input_sprint)
		can_sprint = false
	if can_freefly and not InputMap.has_action(input_freefly):
		push_error("Freefly disabled. No InputAction found for input_freefly: " + input_freefly)
		can_freefly = false
