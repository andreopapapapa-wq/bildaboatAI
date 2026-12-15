class_name UITheme
extends RefCounted
## Одна тема на весь интерфейс: крупные кнопки для пальцев, читаемый шрифт.

static func _box(bg: Color, border: Color = Color(0, 0, 0, 0), bw: int = 0, radius: int = 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	s.anti_aliasing = true
	return s


static func make() -> Theme:
	var t := Theme.new()
	var f: FontFile = load("res://font.ttf")
	t.default_font = f
	t.default_font_size = 18

	var normal: StyleBoxFlat = _box(Color(0.10, 0.18, 0.30, 0.88), Color(0.45, 0.75, 1.0, 0.55), 2)
	var hover: StyleBoxFlat = _box(Color(0.16, 0.27, 0.43, 0.92), Color(0.6, 0.85, 1.0, 0.8), 2)
	var pressed: StyleBoxFlat = _box(Color(0.95, 0.58, 0.12, 0.96), Color(1.0, 0.9, 0.5, 1.0), 3)
	var disabled: StyleBoxFlat = _box(Color(0.15, 0.15, 0.18, 0.6))
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("hover_pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color(1, 1, 1))
	t.set_color("font_hover_color", "Button", Color(1, 1, 1))
	t.set_color("font_pressed_color", "Button", Color(0.1, 0.07, 0.0))
	t.set_color("font_hover_pressed_color", "Button", Color(0.1, 0.07, 0.0))
	t.set_color("icon_normal_color", "Button", Color(1, 1, 1))
	t.set_color("icon_pressed_color", "Button", Color(1, 1, 1))
	t.set_color("icon_hover_color", "Button", Color(1, 1, 1))
	t.set_color("icon_hover_pressed_color", "Button", Color(1, 1, 1))
	t.set_constant("h_separation", "Button", 6)

	t.set_stylebox("panel", "PanelContainer", _box(Color(0.05, 0.10, 0.18, 0.82), Color(0.45, 0.75, 1.0, 0.35), 2, 18))
	t.set_stylebox("panel", "Panel", _box(Color(0.05, 0.10, 0.18, 0.82), Color(0.45, 0.75, 1.0, 0.35), 2, 18))

	t.set_color("font_color", "Label", Color(1, 1, 1))
	t.set_color("font_outline_color", "Label", Color(0.04, 0.08, 0.15, 0.95))
	t.set_constant("outline_size", "Label", 5)

	var bg: StyleBoxFlat = _box(Color(0.05, 0.1, 0.18, 0.75), Color(1, 1, 1, 0.25), 2, 10)
	var fill: StyleBoxFlat = _box(Color(1.0, 0.78, 0.15, 1.0), Color(0, 0, 0, 0), 0, 10)
	t.set_stylebox("background", "ProgressBar", bg)
	t.set_stylebox("fill", "ProgressBar", fill)
	t.set_color("font_color", "ProgressBar", Color(1, 1, 1))
	t.set_color("font_outline_color", "ProgressBar", Color(0, 0, 0, 0.9))
	t.set_constant("outline_size", "ProgressBar", 4)

	var sc: StyleBoxEmpty = StyleBoxEmpty.new()
	t.set_stylebox("scroll", "HScrollBar", _box(Color(1, 1, 1, 0.1), Color(0, 0, 0, 0), 0, 6))
	t.set_stylebox("grabber", "HScrollBar", _box(Color(1, 1, 1, 0.5), Color(0, 0, 0, 0), 0, 6))
	t.set_stylebox("grabber_highlight", "HScrollBar", _box(Color(1, 1, 1, 0.7), Color(0, 0, 0, 0), 0, 6))
	t.set_stylebox("grabber_pressed", "HScrollBar", _box(Color(1, 0.8, 0.3, 0.9), Color(0, 0, 0, 0), 0, 6))
	t.set_stylebox("panel", "ScrollContainer", sc)
	return t
