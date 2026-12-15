class_name TouchButton
extends Control
## Кнопка с настоящим мультитачем (обычные Button в Godot ловят только один палец).
## Нужна, чтобы одновременно держать джойстик и "Ракету".

signal pressed
signal released

var label: String = ""
var sub_label: String = ""
var color: Color = Color(0.2, 0.5, 0.9)
var held: bool = false
var fill: float = -1.0  # 0..1 - кольцо заряда (топливо), -1 = нет
var font_size: int = 22
var _idx: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	visibility_changed.connect(_on_vis)


func _on_vis() -> void:
	if not is_visible_in_tree() and held:
		_idx = -1
		_set_held(false)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event
		if t.pressed and _idx == -1:
			_idx = t.index
			_set_held(true)
			pressed.emit()
			accept_event()
		elif (not t.pressed) and t.index == _idx:
			_idx = -1
			_set_held(false)
			released.emit()
			accept_event()


func _set_held(v: bool) -> void:
	held = v
	queue_redraw()


func set_fill(v: float) -> void:
	fill = v
	queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.5 - 3.0
	var col: Color = color
	if held:
		col = col.lightened(0.35)
	draw_circle(c, r + 2.0, Color(0, 0, 0, 0.35))
	draw_circle(c, r, Color(col.r, col.g, col.b, 0.88 if not held else 1.0))
	draw_arc(c, r, 0.0, TAU, 40, Color(1, 1, 1, 0.65), 3.0, true)
	if fill >= 0.0:
		draw_arc(c, r - 7.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(fill, 0.0, 1.0), 40, Color(1, 0.95, 0.4, 0.95), 5.0, true)
	var font: Font = get_theme_default_font()
	if font == null:
		return
	var ty: float = c.y + font_size * 0.35
	if sub_label != "":
		ty = c.y + font_size * 0.1
	draw_string_outline(font, Vector2(0, ty), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, 5, Color(0, 0, 0, 0.7))
	draw_string(font, Vector2(0, ty), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, Color(1, 1, 1))
	if sub_label != "":
		var sy: float = ty + font_size * 0.95
		draw_string_outline(font, Vector2(0, sy), sub_label, HORIZONTAL_ALIGNMENT_CENTER, size.x, int(font_size * 0.65), 4, Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(0, sy), sub_label, HORIZONTAL_ALIGNMENT_CENTER, size.x, int(font_size * 0.65), Color(1, 1, 1, 0.9))
