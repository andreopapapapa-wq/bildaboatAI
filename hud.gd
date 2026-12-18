class_name HUD
extends CanvasLayer
## Весь интерфейс: режим стройки (палитра, инструменты) и режим плавания (кнопки действий).

signal play_pressed
signal clear_pressed
signal undo_pressed
signal back_pressed
signal reset_pressed
signal next_pressed
signal seat_toggled
signal jump_pressed
signal resize_requested(axis: int, step: float)
signal resize_reset
signal quality_pressed
signal sit_pressed
signal tool_changed(tool: int)
signal block_selected(type: String)
signal color_selected(c: Color)

enum Tool { PLACE, REMOVE, ROTATE, PAINT, CONFIG, SCALE }

const TOOL_NAMES: Array[String] = ["Поставить", "Убрать", "Повернуть", "Красить", "Настроить", "Размер"]
const COLORS: Array[Color] = [
	Color(0, 0, 0, 0),
	Color(0.90, 0.22, 0.22), Color(0.98, 0.55, 0.15), Color(1.0, 0.85, 0.2),
	Color(0.35, 0.78, 0.3), Color(0.2, 0.7, 0.7), Color(0.25, 0.5, 0.95),
	Color(0.55, 0.35, 0.85), Color(0.95, 0.5, 0.75), Color(0.95, 0.95, 0.95),
	Color(0.45, 0.47, 0.52), Color(0.15, 0.15, 0.18),
]

var root: Control
var joystick: VirtualJoystick
var jump_btn: TouchButton
var rocket_btn: TouchButton
var fire_btn: TouchButton
var action_btn: TouchButton
var size_panel: PanelContainer
var size_label: Label
var sail_jump_btn: TouchButton
var build_ui: Control
var sail_ui: Control

var coins_label: Label
var blocks_label: Label
var info_label: Label
var sail_coins_label: Label
var speed_label: Label
var integrity_label: Label
var progress: ProgressBar
var toast_label: Label
var win_panel: PanelContainer
var win_title: Label
var win_text: Label
var next_btn: Button
var palette_box: HBoxContainer
var cat_buttons: Array[Button] = []
var item_buttons: Dictionary = {}
var tool_buttons: Array[Button] = []
var current_cat: int = 0
var quality_btns: Array[Button] = []
var _toast_tween: Tween


func _ready() -> void:
	layer = 10
	root = Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.make()
	add_child(root)
	_build_common()
	_build_build_ui()
	_build_sail_ui()
	_build_win_panel()
	show_build()
	_bake_icons.call_deferred()


# ------------------------------------------------------------------ общее

func _margin_ctrl(parent: Control) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


func _build_common() -> void:
	joystick = VirtualJoystick.new()
	joystick.name = "Joystick"
	joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joystick.offset_left = 28
	joystick.offset_bottom = -22
	joystick.offset_top = -22 - 240
	joystick.offset_right = 28 + 240
	joystick.radius = 100.0
	root.add_child(joystick)

	toast_label = Label.new()
	toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_label.anchor_left = 0.0
	toast_label.anchor_right = 1.0
	toast_label.offset_top = 150
	toast_label.offset_bottom = 210
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 26)
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_label.modulate.a = 0.0
	root.add_child(toast_label)


func toast(text: String, seconds: float = 2.2) -> void:
	toast_label.text = text
	toast_label.modulate.a = 1.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.5)


func _mk_button(text: String, w: float, h: float, font: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_font_size_override("font_size", font)
	b.focus_mode = Control.FOCUS_NONE
	return b


# ------------------------------------------------------------------ стройка

func _build_build_ui() -> void:
	build_ui = _margin_ctrl(root)
	build_ui.name = "BuildUI"

	# Верхняя левая панель
	var tl := PanelContainer.new()
	tl.position = Vector2(14, 10)
	build_ui.add_child(tl)
	var tlv := VBoxContainer.new()
	tl.add_child(tlv)
	coins_label = Label.new()
	coins_label.text = "Остров: 1"
	tlv.add_child(coins_label)
	blocks_label = Label.new()
	blocks_label.text = "Блоков: 0"
	tlv.add_child(blocks_label)
	var qb: Button = _mk_button("Графика", 150, 40, 16)
	qb.pressed.connect(func() -> void: quality_pressed.emit())
	tlv.add_child(qb)
	quality_btns.append(qb)

	# Верхние правые кнопки
	var tr := HBoxContainer.new()
	tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr.offset_left = -480
	tr.offset_right = -14
	tr.offset_top = 10
	tr.offset_bottom = 80
	tr.alignment = BoxContainer.ALIGNMENT_END
	tr.add_theme_constant_override("separation", 8)
	build_ui.add_child(tr)
	var undo_b: Button = _mk_button("Отмена", 110, 64)
	undo_b.pressed.connect(func() -> void: undo_pressed.emit())
	tr.add_child(undo_b)
	var clear_b: Button = _mk_button("Очистить", 120, 64)
	var clear_armed: Array = [false]
	clear_b.pressed.connect(func() -> void:
		if clear_armed[0]:
			clear_armed[0] = false
			clear_b.text = "Очистить"
			clear_pressed.emit()
		else:
			clear_armed[0] = true
			clear_b.text = "Точно?"
			get_tree().create_timer(2.0).timeout.connect(func() -> void:
				clear_armed[0] = false
				clear_b.text = "Очистить"))
	tr.add_child(clear_b)
	var play_b: Button = _mk_button("ПЛЫТЬ", 190, 64, 26)
	play_b.add_theme_stylebox_override("normal", UITheme._box(Color(0.2, 0.7, 0.3, 0.95), Color(0.8, 1, 0.8, 0.9), 3))
	play_b.add_theme_stylebox_override("hover", UITheme._box(Color(0.25, 0.8, 0.35, 0.95), Color(1, 1, 1, 0.9), 3))
	play_b.pressed.connect(func() -> void: play_pressed.emit())
	tr.add_child(play_b)

	# Панель размера (инструмент «Размер»)
	size_panel = PanelContainer.new()
	size_panel.position = Vector2(176, 130)
	size_panel.visible = false
	build_ui.add_child(size_panel)
	var spv := VBoxContainer.new()
	spv.add_theme_constant_override("separation", 4)
	size_panel.add_child(spv)
	size_label = Label.new()
	size_label.text = "Тапни блок"
	spv.add_child(size_label)
	var ax_names: Array[String] = ["Ширина", "Высота", "Длина"]
	for ai in 3:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		spv.add_child(row)
		var nm := Label.new()
		nm.text = ax_names[ai]
		nm.custom_minimum_size = Vector2(92, 0)
		row.add_child(nm)
		var axi: int = ai
		var bm: Button = _mk_button("−", 62, 46, 24)
		bm.pressed.connect(func() -> void: resize_requested.emit(axi, -0.25))
		row.add_child(bm)
		var bp: Button = _mk_button("+", 62, 46, 24)
		bp.pressed.connect(func() -> void: resize_requested.emit(axi, 0.25))
		row.add_child(bp)
	var rs: Button = _mk_button("Сбросить", 220, 40, 16)
	rs.pressed.connect(func() -> void: resize_reset.emit())
	spv.add_child(rs)

	# Инструменты слева
	var tools := VBoxContainer.new()
	tools.position = Vector2(14, 130)
	tools.add_theme_constant_override("separation", 4)
	build_ui.add_child(tools)
	var group := ButtonGroup.new()
	for i in TOOL_NAMES.size():
		var tb: Button = _mk_button(TOOL_NAMES[i], 150, 46)
		tb.toggle_mode = true
		tb.button_group = group
		tb.button_pressed = (i == 0)
		var idx: int = i
		tb.pressed.connect(func() -> void: tool_changed.emit(idx))
		tools.add_child(tb)
		tool_buttons.append(tb)

	# Цвета справа
	var cp := PanelContainer.new()
	cp.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	cp.offset_left = -118
	cp.offset_right = -14
	cp.offset_top = 96
	build_ui.add_child(cp)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	cp.add_child(grid)
	var cgroup := ButtonGroup.new()
	for i in COLORS.size():
		var c: Color = COLORS[i]
		var cb := Button.new()
		cb.toggle_mode = true
		cb.button_group = cgroup
		cb.custom_minimum_size = Vector2(44, 44)
		cb.focus_mode = Control.FOCUS_NONE
		var bg: Color = c if c.a > 0.0 else Color(0.3, 0.3, 0.34)
		cb.add_theme_stylebox_override("normal", UITheme._box(bg, Color(1, 1, 1, 0.3), 2, 8))
		cb.add_theme_stylebox_override("hover", UITheme._box(bg, Color(1, 1, 1, 0.6), 2, 8))
		cb.add_theme_stylebox_override("pressed", UITheme._box(bg, Color(1, 1, 1, 1.0), 5, 8))
		cb.add_theme_stylebox_override("hover_pressed", UITheme._box(bg, Color(1, 1, 1, 1.0), 5, 8))
		if c.a == 0.0:
			cb.text = "A"
			cb.tooltip_text = "Свой цвет блока"
		cb.button_pressed = (i == 0)
		var col: Color = c
		cb.pressed.connect(func() -> void: color_selected.emit(col))
		grid.add_child(cb)

	# Нижняя палитра
	var bp := PanelContainer.new()
	bp.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bp.offset_left = 290
	bp.offset_right = -170
	bp.offset_top = -196
	bp.offset_bottom = -10
	build_ui.add_child(bp)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 4)
	bp.add_child(bv)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 6)
	bv.add_child(top_row)
	var cat_group := ButtonGroup.new()
	for i in BlockDefs.CATEGORIES.size():
		var cbtn: Button = _mk_button(BlockDefs.CATEGORIES[i], 100, 38, 16)
		cbtn.toggle_mode = true
		cbtn.button_group = cat_group
		cbtn.button_pressed = (i == 0)
		var ci: int = i
		cbtn.pressed.connect(func() -> void: _select_category(ci))
		top_row.add_child(cbtn)
		cat_buttons.append(cbtn)
	info_label = Label.new()
	info_label.text = ""
	info_label.add_theme_font_size_override("font_size", 14)
	info_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	info_label.clip_text = true
	info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(info_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bv.add_child(scroll)
	palette_box = HBoxContainer.new()
	palette_box.add_theme_constant_override("separation", 6)
	scroll.add_child(palette_box)
	_fill_palette()

	# Прыжок
	jump_btn = TouchButton.new()
	jump_btn.label = "Прыжок"
	jump_btn.font_size = 20
	jump_btn.color = Color(0.25, 0.55, 0.9)
	jump_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	jump_btn.offset_left = -150
	jump_btn.offset_right = -24
	jump_btn.offset_top = -150
	jump_btn.offset_bottom = -24
	jump_btn.pressed.connect(func() -> void: jump_pressed.emit())
	build_ui.add_child(jump_btn)


func _fill_palette() -> void:
	for ch in palette_box.get_children():
		ch.queue_free()
	item_buttons.clear()
	var group := ButtonGroup.new()
	var first: bool = true
	for t in BlockDefs.ORDER:
		var d: Dictionary = BlockDefs.get_def(t)
		if (d["cat"] as int) != current_cat:
			continue
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(104, 112)
		b.text = d["name"]
		b.add_theme_font_size_override("font_size", 14)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.focus_mode = Control.FOCUS_NONE
		if _icons.has(t):
			b.icon = _icons[t]
		var type: String = t
		b.pressed.connect(func() -> void:
			info_label.text = "%s — %s" % [BlockDefs.get_def(type)["name"], BlockDefs.get_def(type)["hint"]]
			block_selected.emit(type))
		palette_box.add_child(b)
		item_buttons[t] = b
		if first and selected_type == "":
			first = false
	_refresh_selection()


var selected_type: String = "wood"


func set_selected(type: String) -> void:
	selected_type = type
	_refresh_selection()


func _refresh_selection() -> void:
	for t in item_buttons.keys():
		(item_buttons[t] as Button).set_pressed_no_signal(t == selected_type)
	if BlockDefs.DEFS.has(selected_type):
		var d: Dictionary = BlockDefs.get_def(selected_type)
		info_label.text = "%s — %s" % [d["name"], d["hint"]]


func _select_category(i: int) -> void:
	current_cat = i
	_fill_palette()


# ------------------------------------------------------------------ иконки блоков

var _icons: Dictionary = {}


func _bake_icons() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(96, 96)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.64, 0.7)
	env.ambient_light_energy = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, 35, 0)
	light.light_energy = 1.1
	vp.add_child(light)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.9
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(1.8, 1.5, -2.4), Vector3(0, -0.05, 0))
	var holder := Node3D.new()
	vp.add_child(holder)
	for t in BlockDefs.ORDER:
		for ch in holder.get_children():
			ch.queue_free()
		var v: Node3D = BlockDefs.make_icon_scene_visual(t)
		holder.add_child(v)
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = vp.get_texture().get_image()
		if img != null and not img.is_empty():
			var tex := ImageTexture.create_from_image(img)
			_icons[t] = tex
			if item_buttons.has(t):
				(item_buttons[t] as Button).icon = tex
	vp.queue_free()


# ------------------------------------------------------------------ плавание

func _build_sail_ui() -> void:
	sail_ui = _margin_ctrl(root)
	sail_ui.name = "SailUI"

	var left := VBoxContainer.new()
	left.position = Vector2(14, 10)
	left.add_theme_constant_override("separation", 8)
	sail_ui.add_child(left)
	var back_b: Button = _mk_button("К стройке", 170, 56)
	back_b.pressed.connect(func() -> void: back_pressed.emit())
	left.add_child(back_b)
	var reset_b: Button = _mk_button("С чекпоинта", 170, 56)
	reset_b.pressed.connect(func() -> void: reset_pressed.emit())
	left.add_child(reset_b)
	var qb2: Button = _mk_button("Графика", 170, 44, 16)
	qb2.pressed.connect(func() -> void: quality_pressed.emit())
	left.add_child(qb2)
	quality_btns.append(qb2)

	var pb_wrap := VBoxContainer.new()
	pb_wrap.set_anchors_preset(Control.PRESET_CENTER_TOP)
	pb_wrap.anchor_left = 0.5
	pb_wrap.anchor_right = 0.5
	pb_wrap.offset_left = -230
	pb_wrap.offset_right = 230
	pb_wrap.offset_top = 14
	sail_ui.add_child(pb_wrap)
	progress = ProgressBar.new()
	progress.custom_minimum_size = Vector2(460, 34)
	progress.max_value = 100.0
	progress.show_percentage = false
	pb_wrap.add_child(progress)

	var right := VBoxContainer.new()
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.offset_left = -230
	right.offset_right = -14
	right.offset_top = 10
	right.alignment = BoxContainer.ALIGNMENT_BEGIN
	sail_ui.add_child(right)
	sail_coins_label = Label.new()
	sail_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sail_coins_label.add_theme_font_size_override("font_size", 24)
	right.add_child(sail_coins_label)
	speed_label = Label.new()
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(speed_label)
	integrity_label = Label.new()
	integrity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(integrity_label)


	rocket_btn = _action_btn("Ракета", Color(0.9, 0.25, 0.2), -170, -170, 146)
	fire_btn = _action_btn("Огонь", Color(0.35, 0.35, 0.42), -326, -120, 118)
	action_btn = _action_btn("Кнопка", Color(0.25, 0.6, 0.85), -170, -330, 118)
	sail_ui.add_child(rocket_btn)
	sail_ui.add_child(fire_btn)
	sail_ui.add_child(action_btn)
	sail_jump_btn = _action_btn("Прыжок", Color(0.25, 0.55, 0.9), -326, -262, 104)
	sail_jump_btn.pressed.connect(func() -> void: jump_pressed.emit())
	sail_jump_btn.visible = false
	sail_ui.add_child(sail_jump_btn)


func _action_btn(text: String, col: Color, x_from_right: float, y_from_bottom: float, sz: float) -> TouchButton:
	var b := TouchButton.new()
	b.label = text
	b.color = col
	b.font_size = 20
	b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	b.offset_left = x_from_right
	b.offset_right = x_from_right + sz
	b.offset_bottom = y_from_bottom + sz - 20
	b.offset_top = y_from_bottom - 20
	return b


func _build_win_panel() -> void:
	win_panel = PanelContainer.new()
	win_panel.set_anchors_preset(Control.PRESET_CENTER)
	win_panel.anchor_left = 0.5
	win_panel.anchor_right = 0.5
	win_panel.anchor_top = 0.5
	win_panel.anchor_bottom = 0.5
	win_panel.offset_left = -280
	win_panel.offset_right = 280
	win_panel.offset_top = -170
	win_panel.offset_bottom = 170
	win_panel.visible = false
	root.add_child(win_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	win_panel.add_child(v)
	win_title = Label.new()
	win_title.text = "Сокровище найдено!"
	win_title.add_theme_font_size_override("font_size", 38)
	win_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(win_title)
	win_text = Label.new()
	win_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	win_text.add_theme_font_size_override("font_size", 24)
	v.add_child(win_text)
	next_btn = _mk_button("Дальше: следующий остров", 440, 66, 22)
	next_btn.pressed.connect(func() -> void: next_pressed.emit())
	v.add_child(next_btn)
	var back_b: Button = _mk_button("Вернуться к стройке", 440, 60, 20)
	back_b.pressed.connect(func() -> void: back_pressed.emit())
	v.add_child(back_b)


# ------------------------------------------------------------------ API

func show_build() -> void:
	build_ui.visible = true
	sail_ui.visible = false
	win_panel.visible = false


func show_sail() -> void:
	build_ui.visible = false
	sail_ui.visible = true
	win_panel.visible = false


func show_win(title: String, text: String) -> void:
	win_title.text = title
	win_text.text = text
	win_panel.visible = true


func hide_win() -> void:
	win_panel.visible = false


func set_coins(n: int) -> void:
	coins_label.text = "Остров: %d" % n


func set_run_coins(n: int, total: int) -> void:
	sail_coins_label.text = "Остров: %d" % n


func set_blocks(n: int, mx: int) -> void:
	blocks_label.text = "Блоков: %d / %d" % [n, mx]


func set_progress(dist: float, total: float) -> void:
	progress.value = clampf(dist / maxf(total, 1.0) * 100.0, 0.0, 100.0)


func set_speed(v: float) -> void:
	speed_label.text = "%d км/ч" % int(v * 3.6)


func set_sail_buttons(has_rocket: bool, has_cannon: bool, has_action: bool) -> void:
	rocket_btn.visible = has_rocket
	fire_btn.visible = has_cannon
	action_btn.visible = has_action


func set_seat_text(_t: String) -> void:
	pass


func set_quality_text(name: String) -> void:
	for b in quality_btns:
		b.text = "Графика: " + name


func set_integrity(p: float) -> void:
	integrity_label.text = "Прочность: %d%%" % int(p * 100.0)


func show_size(cell: Variant, sz: Vector3) -> void:
	if cell == null:
		size_label.text = "Тапни блок"
	else:
		size_label.text = "Размер: %.2f × %.2f × %.2f" % [sz.x, sz.y, sz.z]
