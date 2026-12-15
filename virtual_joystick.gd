class_name VirtualJoystick
extends Control
## Экранный джойстик. Вверх = вперёд, вправо = вправо.

signal changed(v: Vector2)

var value: Vector2 = Vector2.ZERO
var radius: float = 95.0
var _idx: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	visibility_changed.connect(_on_vis)


func _on_vis() -> void:
	if not is_visible_in_tree():
		_release()


func _release() -> void:
	_idx = -1
	value = Vector2.ZERO
	changed.emit(value)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event
		if t.pressed and _idx == -1:
			_idx = t.index
			_update(t.position)
			accept_event()
		elif (not t.pressed) and t.index == _idx:
			_release()
			accept_event()
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event
		if d.index == _idx:
			_update(d.position)
			accept_event()


func _update(p: Vector2) -> void:
	var v: Vector2 = (p - size * 0.5) / radius
	v = v.limit_length(1.0)
	if v.length() < 0.12:
		v = Vector2.ZERO
	value = v
	changed.emit(value)
	queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	draw_circle(c, radius + 6.0, Color(0, 0, 0, 0.22))
	draw_circle(c, radius, Color(1, 1, 1, 0.14))
	draw_arc(c, radius, 0.0, TAU, 48, Color(1, 1, 1, 0.5), 3.0, true)
	var k: Vector2 = c + value * radius * 0.85
	draw_circle(k, 42.0, Color(0.15, 0.3, 0.5, 0.55))
	draw_circle(k, 36.0, Color(1.0, 0.85, 0.3, 0.9 if _idx != -1 else 0.6))
	draw_arc(k, 36.0, 0.0, TAU, 32, Color(1, 1, 1, 0.8), 2.5, true)
