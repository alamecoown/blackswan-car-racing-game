extends Control
class_name VirtualJoystick

signal joystick_moved(vec: Vector2)

var floating_mode: bool = false
var radius: float = 136.0 # 272px diameter for BIG_JOYSTICK!
var knob_radius: float = 58.0
var base_pos: Vector2 = Vector2.ZERO
var knob_pos: Vector2 = Vector2.ZERO
var touch_index: int = -1
var active: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_sync_base_pos()

func set_floating_mode(is_floating: bool) -> void:
	floating_mode = is_floating
	radius = 122.0 if is_floating else 136.0
	knob_radius = 52.0 if is_floating else 58.0
	_reset_knob()
	_sync_base_pos()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_sync_base_pos()

func _sync_base_pos() -> void:
	if not floating_mode:
		base_pos = Vector2(size.x * 0.46, size.y * 0.54)

func _draw() -> void:
	if floating_mode and not active:
		# Subtle PUBG-style left-screen hint ring so player knows they can touch anywhere on the left!
		var hint_c := Vector2(150.0, size.y - 140.0)
		draw_arc(hint_c, 74.0, 0.0, TAU, 36, Color(0.25, 0.86, 1.0, 0.30), 2.5)
		draw_circle(hint_c, 22.0, Color(1.0, 0.48, 0.08, 0.25))
		return

	var center := base_pos if floating_mode else Vector2(size.x * 0.46, size.y * 0.54)
	# Outer base ring with dark glass fill & crisp glowing cyan rim
	draw_circle(center, radius, Color(0.04, 0.07, 0.14, 0.52))
	draw_arc(center, radius, 0.0, TAU, 52, Color(0.22, 0.88, 1.0, 0.92), 4.5)
	draw_arc(center, radius * 0.60, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.18), 2.0)

	# Bold directional ticks
	var tick_col := Color(0.70, 0.95, 1.0, 0.72)
	draw_line(center + Vector2(-radius + 14, 0), center + Vector2(-radius + 34, 0), tick_col, 4.0)
	draw_line(center + Vector2(radius - 34, 0), center + Vector2(radius - 14, 0), tick_col, 4.0)
	draw_line(center + Vector2(0, -radius + 14), center + Vector2(0, -radius + 34), tick_col, 4.0)
	draw_line(center + Vector2(0, radius - 34), center + Vector2(0, radius - 14), tick_col, 4.0)

	# Extra-large tactile fiery-orange thumb knob
	var kp := center + knob_pos
	draw_circle(kp, knob_radius, Color(1.0, 0.44, 0.06, 0.94))
	draw_circle(kp, knob_radius * 0.56, Color(1.0, 0.74, 0.26, 0.58))
	draw_arc(kp, knob_radius, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.95), 3.5)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and touch_index == -1:
			touch_index = event.index
			active = true
			if floating_mode:
				base_pos = event.position
				knob_pos = Vector2.ZERO
				queue_redraw()
				emit_signal("joystick_moved", Vector2.ZERO)
			else:
				_update_knob(event.position - Vector2(size.x * 0.46, size.y * 0.54))
			accept_event()
		elif not event.pressed and event.index == touch_index:
			_reset_knob()
			accept_event()
	elif event is InputEventScreenDrag and event.index == touch_index:
		var center := base_pos if floating_mode else Vector2(size.x * 0.46, size.y * 0.54)
		_update_knob(event.position - center)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			active = true
			if floating_mode:
				base_pos = event.position
				knob_pos = Vector2.ZERO
				queue_redraw()
			else:
				_update_knob(event.position - Vector2(size.x * 0.46, size.y * 0.54))
			accept_event()
		else:
			_reset_knob()
			accept_event()
	elif event is InputEventMouseMotion and active:
		var center := base_pos if floating_mode else Vector2(size.x * 0.46, size.y * 0.54)
		_update_knob(event.position - center)
		accept_event()

func _update_knob(delta_v: Vector2) -> void:
	if delta_v.length() > radius:
		delta_v = delta_v.normalized() * radius
	knob_pos = delta_v
	queue_redraw()
	var norm := knob_pos / radius
	# Tight 0.06 deadzone + snappy curve for crisp high-sensitivity steering!
	if norm.length() < 0.06:
		emit_signal("joystick_moved", Vector2.ZERO)
	else:
		var curved := norm.normalized() * pow(norm.length(), 0.82)
		emit_signal("joystick_moved", curved)

func _reset_knob() -> void:
	touch_index = -1
	active = false
	knob_pos = Vector2.ZERO
	queue_redraw()
	emit_signal("joystick_moved", Vector2.ZERO)
