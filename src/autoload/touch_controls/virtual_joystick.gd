class_name WakatobiJoystick
extends Control

## Multi-touch-safe on-screen analog joystick drawn crisply with Wakatobi coastal styling.

signal vector_changed(vec: Vector2)

@export var max_radius: float = 64.0
@export var knob_radius: float = 26.0
@export var deadzone: float = 0.12

var output_vector: Vector2 = Vector2.ZERO

var _touch_index: int = -1
var _mouse_dragging: bool = false
var _knob_offset: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func reset() -> void:
	_touch_index = -1
	_mouse_dragging = false
	_knob_offset = Vector2.ZERO
	if output_vector != Vector2.ZERO:
		output_vector = Vector2.ZERO
		vector_changed.emit(output_vector)
	queue_redraw()


func set_virtual_vector(vec: Vector2) -> void:
	var clamped := vec.limit_length(1.0)
	if clamped.length() < deadzone:
		clamped = Vector2.ZERO
	output_vector = clamped
	_knob_offset = clamped * max_radius
	vector_changed.emit(output_vector)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		if _touch_index != -1 or _mouse_dragging:
			reset()
		return

	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		var local_pos := ev.position - global_position
		if ev.pressed:
			if _touch_index == -1 and _is_point_inside(local_pos):
				_touch_index = ev.index
				_update_from_local_pos(local_pos)
				get_viewport().set_input_as_handled()
		elif ev.index == _touch_index:
			reset()
			get_viewport().set_input_as_handled()

	elif event is InputEventScreenDrag:
		var ev := event as InputEventScreenDrag
		if ev.index == _touch_index:
			var local_pos := ev.position - global_position
			_update_from_local_pos(local_pos)
			get_viewport().set_input_as_handled()

	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# Desktop test fallback when touchscreen isn't active (ignores touch-emulated mouse if real touch owns it)
		if _touch_index != -1:
			return
		var ev := event as InputEventMouseButton
		var local_pos := get_local_mouse_position()
		if ev.pressed:
			if _is_point_inside(local_pos):
				_mouse_dragging = true
				_update_from_local_pos(local_pos)
				get_viewport().set_input_as_handled()
		elif _mouse_dragging:
			reset()
			get_viewport().set_input_as_handled()

	elif event is InputEventMouseMotion and _mouse_dragging and _touch_index == -1:
		_update_from_local_pos(get_local_mouse_position())


func _is_point_inside(local_pos: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).grow(12.0).has_point(local_pos)


func _update_from_local_pos(local_pos: Vector2) -> void:
	var center := size * 0.5
	var delta := local_pos - center
	if delta.length() > max_radius:
		delta = delta.normalized() * max_radius
	_knob_offset = delta

	var raw_vec := delta / maxf(max_radius, 1.0)
	if raw_vec.length() < deadzone:
		output_vector = Vector2.ZERO
	else:
		var scaled := (raw_vec.length() - deadzone) / (1.0 - deadzone)
		output_vector = raw_vec.normalized() * clampf(scaled, 0.0, 1.0)

	vector_changed.emit(output_vector)
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	# Outer coastal glass disc + turmeric-gold ring
	draw_circle(center, max_radius, Color(0.06, 0.13, 0.2, 0.48))
	draw_arc(center, max_radius, 0.0, TAU, 48, Color(0.847, 0.651, 0.282, 0.78), 3.0, true)
	draw_arc(center, max_radius * deadzone, 0.0, TAU, 24, Color(0.957, 0.922, 0.851, 0.22), 1.5, true)

	# Directional subtle tick marks
	for ang in [0.0, PI * 0.5, PI, PI * 1.5]:
		var dir := Vector2.from_angle(ang)
		draw_line(center + dir * (max_radius - 10.0), center + dir * (max_radius - 3.0), Color(0.957, 0.922, 0.851, 0.5), 2.0)

	# Inner draggable knob
	var knob_pos := center + _knob_offset
	var active := (_touch_index != -1 or _mouse_dragging or output_vector != Vector2.ZERO)
	var fill_col := Color(0.20, 0.56, 0.74, 0.88) if active else Color(0.13, 0.42, 0.58, 0.78)
	draw_circle(knob_pos, knob_radius, fill_col)
	draw_arc(knob_pos, knob_radius, 0.0, TAU, 36, Color(0.957, 0.922, 0.851, 0.9), 2.5, true)
