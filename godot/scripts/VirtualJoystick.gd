extends Control
class_name VirtualJoystick

signal joystick_moved(vec: Vector2)

var radius: float = 68.0
var knob_pos: Vector2 = Vector2.ZERO
var touch_index: int = -1
var active: bool = false

func _ready() -> void:
	custom_minimum_size = Vector2(180, 180)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _draw() -> void:
	var center := size * 0.5
	draw_circle(center, radius, Color(0.05, 0.08, 0.14, 0.55))
	draw_arc(center, radius, 0.0, TAU, 48, Color(0.25, 0.85, 1.0, 0.85), 3.0)
	draw_circle(center + knob_pos, 26.0, Color(1.0, 0.45, 0.08, 0.92))
	draw_arc(center + knob_pos, 26.0, 0.0, TAU, 32, Color(1, 1, 1, 0.9), 2.5)

func _gui_input(event: InputEvent) -> void:
	var center := size * 0.5
	if event is InputEventScreenTouch:
		if event.pressed and touch_index == -1:
			touch_index = event.index
			active = true
			_update_knob(event.position - center)
		elif not event.pressed and event.index == touch_index:
			_reset_knob()
	elif event is InputEventScreenDrag and event.index == touch_index:
		_update_knob(event.position - center)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			active = true
			_update_knob(event.position - center)
		else:
			_reset_knob()
	elif event is InputEventMouseMotion and active:
		_update_knob(event.position - center)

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
