extends CanvasLayer
## Окно «Онлайн»: адрес сервера, имя, команда.

const CFG := "user://net.json"

var net: Node
var btn: Button
var panel: PanelContainer
var url_edit: LineEdit
var name_edit: LineEdit
var team_edit: LineEdit
var status_lab: Label
var roster_lab: Label
var go_btn: Button


func setup(n: Node) -> void:
	net = n
	layer = 12
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.make()
	add_child(root)

	btn = Button.new()
	btn.text = "Онлайн"
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(130, 48)
	btn.set_anchors_preset(Control.PRESET_CENTER_TOP)
	btn.offset_left = -65
	btn.offset_right = 65
	btn.offset_top = 10
	btn.offset_bottom = 58
	btn.pressed.connect(func() -> void: panel.visible = not panel.visible)
	root.add_child(btn)

	panel = PanelContainer.new()
	panel.visible = false
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(520, 0)
	panel.offset_left = -260
	panel.offset_right = 260
	panel.offset_top = -190
	panel.offset_bottom = 190
	root.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)
	var title := Label.new()
	title.text = "Онлайн: общий остров и команды"
	title.add_theme_font_size_override("font_size", 22)
	vb.add_child(title)
	url_edit = _field(vb, "Адрес сервера (wss://... или IP)")
	name_edit = _field(vb, "Твоё имя")
	team_edit = _field(vb, "Команда (код; пусто = без команды)")
	var hint := Label.new()
	hint.text = "Все с одним кодом команды строят один корабль вместе.\nВ команду, где уже кто-то есть, ты получишь её корабль."
	hint.add_theme_font_size_override("font_size", 14)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(hint)
	status_lab = Label.new()
	status_lab.text = net.status
	vb.add_child(status_lab)
	roster_lab = Label.new()
	roster_lab.add_theme_font_size_override("font_size", 15)
	vb.add_child(roster_lab)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	go_btn = Button.new()
	go_btn.text = "Подключиться"
	go_btn.custom_minimum_size = Vector2(200, 50)
	go_btn.focus_mode = Control.FOCUS_NONE
	go_btn.pressed.connect(_on_go)
	row.add_child(go_btn)
	var close := Button.new()
	close.text = "Закрыть"
	close.custom_minimum_size = Vector2(130, 50)
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func() -> void: panel.visible = false)
	row.add_child(close)

	net.status_changed.connect(func(t: String) -> void:
		status_lab.text = t
		_refresh())
	net.roster_changed.connect(_refresh)
	_load()
	_refresh()


func _field(parent: Control, ph: String) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = ph
	e.custom_minimum_size = Vector2(0, 44)
	parent.add_child(e)
	return e


func _on_go() -> void:
	if net.online:
		net.disconnect_net()
	else:
		_save()
		net.connect_to(url_edit.text, name_edit.text, team_edit.text)
	_refresh()


func _refresh() -> void:
	go_btn.text = "Отключиться" if net.online else "Подключиться"
	btn.text = "Онлайн ●" if net.online else "Онлайн"
	var lines: Array[String] = []
	for id in net.roster.keys():
		var r: Array = net.roster[id]
		lines.append(str(r[0]) + (("  [" + str(r[1]) + "]") if str(r[1]) != "" else ""))
	roster_lab.text = ("Игроки: " + ", ".join(lines)) if not lines.is_empty() else ""


func _save() -> void:
	var f: FileAccess = FileAccess.open(CFG, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"url": url_edit.text, "name": name_edit.text, "team": team_edit.text}))


func _load() -> void:
	name_edit.text = "Игрок"
	if FileAccess.file_exists(CFG):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(CFG))
		if d is Dictionary:
			url_edit.text = str(d.get("url", ""))
			name_edit.text = str(d.get("name", "Игрок"))
			team_edit.text = str(d.get("team", ""))
