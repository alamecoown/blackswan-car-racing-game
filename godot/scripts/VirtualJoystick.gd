extends Control
class_name VirtualJoystick

signal joystick_moved(vec: Vector2)

var radius: float = 112.0
var knob_radius: float = 48.0
var knob_pos: Vector2 = Vector2.ZERO
var touch_index: int = -1
var active: bool = false

func _ready() -> void:
	custom_minimum_size = Vector2(300, 270)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _draw() -> void:
	var center := Vector2(size.x * 0.48, size.y * 0.54)
	# Outer base ring with dark glass fill & glowing cyan rim
	draw_circle(center, radius, Color(0.04, 0.07, 0.14, 0.52))
	draw_arc(center, radius, 0.0, TAU, 48, Color(0.22, 0.86, 1.0, 0.90), 4.0)
	draw_arc(center, radius * 0.62, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.18), 2.0)

	# Directional ticks (Left / Right / Up / Down)
	var tick_col := Color(0.65, 0.92, 1.0, 0.65)
	draw_line(center + Vector2(-radius + 12, 0), center + Vector2(-radius + 28, 0), tick_col, 3.5)
	draw_line(center + Vector2(radius - 28, 0), center + Vector2(radius - 12, 0), tick_col, 3.5)
	draw_line(center + Vector2(0, -radius + 12), center + Vector2(0, -radius + 28), tick_col, 3.5)
	draw_line(center + Vector2(0, radius - 28), center + Vector2(0, radius - 12), tick_col, 3.5)

	# Large tactile fiery-orange thumb knob
	var kp := center + knob_pos
	draw_circle(kp, knob_radius, Color(1.0, 0.44, 0.06, 0.92))
	draw_circle(kp, knob_radius * 0.55, Color(1.0, 0.72, 0.25, 0.55))
	draw_arc(kp, knob_radius, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.95), 3.0)

func _gui_input(event: InputEvent) -> void:
	var center := Vector2(size.x * 0.48, size.y * 0.54)
	if event is InputEventScreenTouch:
		if event.pressed and touch_index == -1:
			touch_index = event.index
			active = true
			_update_knob(event.position - center)
			accept_event()
		elif not event.pressed and event.index == touch_index:
			_reset_knob()
			accept_event()
	elif event is InputEventScreenDrag and event.index == touch_index:
		_update_knob(event.position - center)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			active = true
			_update_knob(event.position - center)
			accept_event()
		else:
			_reset_knob()
			accept_event()
	elif event is InputEventMouseMotion and active:
		_update_knob(event.position - center)
		accept_event()

func _update_knob(delta_v: Vector2) -> void:
	if delta_v.length() > radius:
		delta_v = delta_v.normalized() * radius
	knob_pos = delta_v
	queue_redraw()
	emit_signal("joystick_moved", knob_pos / radius)

func _reset_knob() -> void:
	touch_index = -1
	active = false
	knob_pos = Vector2.ZERO
	queue_redraw()
	emit_signal("joystick_moved", Vector2.ZERO)
