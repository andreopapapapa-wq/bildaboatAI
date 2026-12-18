extends Node3D
## Главная сцена: связывает остров-верфь, трассу, корабль, камеру и интерфейс.

const SAVE_PATH := "user://save.json"
const REACH := 50.0
const BUILD_WATER_LEVEL := -0.9

var state: String = "build"  # build | sail | won
var coins: int = 0
var max_level: int = 1
var level: int = 1
var tool: int = HUD.Tool.PLACE
var current_type: String = "wood"
var current_color: Color = Color(0, 0, 0, 0)
var run_coins: int = 0
var targets_hit: int = 0
var quality: int = 0
var cur_theme: int = 0
const QUALITY_NAMES: Array[String] = ["Низкая", "Средняя", "Высокая"]
var _sunk_timer: float = 0.0
var _save_timer: float = 0.0

var env_node: WorldEnvironment
var sun: DirectionalLight3D
var water_mi: MeshInstance3D
var build_world: BuildWorld
var player: Player
var cam: CamRig
var hud: HUD
var sail_root: Node3D
var course: Course
var ship: Ship
var net: Node
var net_ui: CanvasLayer
var avatar_root: Node3D

var _touches: Dictionary = {}
var _pinch_prev: float = 0.0


func _ready() -> void:
	get_tree().set_quit_on_go_back(false)
	Water.level = BUILD_WATER_LEVEL
	_setup_environment(0)
	water_mi = Water.make_mesh()
	add_child(water_mi)

	build_world = BuildWorld.new()
	build_world.name = "BuildWorld"
	add_child(build_world)

	player = Player.new()
	player.name = "Player"
	player.position = Vector3(0, 1.0, float(BuildWorld.MAX_Z) + 5.0)
	add_child(player)

	avatar_root = Node3D.new()
	avatar_root.name = "Avatars"
	add_child(avatar_root)
	net = load("res://net.gd").new()
	net.name = "Net"
	get_tree().root.add_child.call_deferred(net)
	net.avatar_root = avatar_root
	net.bind_world(build_world)
	net.local_state_fn = _net_state

	cam = CamRig.new()
	cam.name = "CamRig"
	add_child(cam)
	cam.snap_to(player.position + Vector3(0, 1.2, 0))

	hud = HUD.new()
	hud.name = "HUD"
	add_child(hud)
	net_ui = load("res://net_ui.gd").new()
	add_child(net_ui)
	net_ui.setup(net)
	hud.tool_changed.connect(func(t: int) -> void: _on_tool(t))
	hud.block_selected.connect(func(t: String) -> void: current_type = t)
	hud.color_selected.connect(func(c: Color) -> void: current_color = c)
	hud.play_pressed.connect(start_sail)
	hud.back_pressed.connect(stop_sail)
	hud.reset_pressed.connect(reset_to_checkpoint)
	hud.next_pressed.connect(next_level)
	hud.undo_pressed.connect(func() -> void: build_world.undo())
	hud.clear_pressed.connect(func() -> void: build_world.clear_all())
	hud.resize_requested.connect(func(ax: int, st: float) -> void:
		if scale_cell != null and build_world.blocks.has(scale_cell):
			var nv: Vector3 = build_world.resize_block(scale_cell, ax, st)
			hud.show_size(scale_cell, nv))
	hud.resize_reset.connect(func() -> void:
		if scale_cell != null and build_world.blocks.has(scale_cell):
			build_world.reset_size(scale_cell)
			hud.show_size(scale_cell, build_world.blocks[scale_cell].sz))
	hud.jump_pressed.connect(func() -> void:
		if state == "build" and player.sitting:
			_stand_up()
		else:
			player.jump_requested = true
		if state == "sail" and ship != null:
			ship.jump())
	hud.quality_pressed.connect(func() -> void:
		quality = (quality + 1) % 3
		apply_quality()
		save_game()
		hud.toast("Графика: " + QUALITY_NAMES[quality]))
	hud.set_selected(current_type)

	build_world.changed.connect(_on_build_changed)
	_load_game()
	apply_quality()
	hud.set_coins(level)
	_on_build_changed()
	_save_timer = 0.0


func apply_quality() -> void:
	Engine.max_fps = 60
	var vp: Viewport = get_viewport()
	vp.scaling_3d_scale = [0.8, 0.9, 1.0][quality]
	vp.msaa_3d = Viewport.MSAA_2X if quality == 2 else Viewport.MSAA_DISABLED
	cam.camera.far = [170.0, 350.0, 600.0][quality]
	Water.set_quality(water_mi, quality)
	_setup_environment(cur_theme)
	hud.set_quality_text(QUALITY_NAMES[quality])


func _setup_environment(theme: int) -> void:
	cur_theme = theme
	if env_node == null:
		env_node = WorldEnvironment.new()
		env_node.name = "Env"
		add_child(env_node)
		sun = DirectionalLight3D.new()
		sun.name = "Sun"
		add_child(sun)
	var psm := ProceduralSkyMaterial.new()
	var top: Color
	var hor: Color
	var sun_col: Color
	var energy: float
	var sun_rot: Vector3
	match theme:
		1:
			top = Color(0.33, 0.30, 0.62)
			hor = Color(1.0, 0.62, 0.42)
			sun_col = Color(1.0, 0.72, 0.5)
			energy = 1.0
			sun_rot = Vector3(-18, -50, 0)
		2:
			top = Color(0.05, 0.08, 0.22)
			hor = Color(0.25, 0.3, 0.5)
			sun_col = Color(0.6, 0.7, 1.0)
			energy = 0.7
			sun_rot = Vector3(-40, 30, 0)
		_:
			top = Color(0.16, 0.44, 0.92)
			hor = Color(0.66, 0.84, 0.97)
			sun_col = Color(1.0, 0.96, 0.88)
			energy = 1.1
			sun_rot = Vector3(-52, -35, 0)
	psm.sky_top_color = top
	psm.sky_horizon_color = hor
	psm.ground_horizon_color = hor
	psm.ground_bottom_color = hor.darkened(0.3)
	var sky := Sky.new()
	sky.sky_material = psm
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.2
	env.adjustment_contrast = 1.1
	env.fog_enabled = true
	env.fog_light_color = hor
	env.fog_density = [0.004, 0.003, 0.0025][quality]
	env.glow_enabled = quality == 2
	env.glow_intensity = 0.35
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.0
	env_node.environment = env
	sun.light_color = sun_col
	sun.light_energy = energy
	sun.rotation_degrees = sun_rot
	sun.shadow_enabled = quality == 2
	sun.directional_shadow_max_distance = 55.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = 0.05
	sun.shadow_blur = 1.5


# ------------------------------------------------------------------ сохранение

func _starter_ship() -> void:
	for x in range(-1, 2):
		for z in range(-2, 3):
			build_world.place(Vector3i(x, 0, z), "wood", Color(0, 0, 0, 0), 0, false)
	build_world.place(Vector3i(0, 1, 1), "helm", Color(0, 0, 0, 0), 0, false)
	build_world.place(Vector3i(-1, 1, 2), "engine", Color(0, 0, 0, 0), 0, false)
	build_world.place(Vector3i(1, 1, 2), "engine", Color(0, 0, 0, 0), 0, false)
	build_world.place(Vector3i(0, 1, -2), "float", Color(0, 0, 0, 0), 0, false)


func _load_game() -> void:
	var loaded: bool = false
	if FileAccess.file_exists(SAVE_PATH):
		var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				var d: Dictionary = parsed
				quality = clampi(int(d.get("quality", 0)), 0, 2)
				coins = int(d.get("coins", 0))
				max_level = maxi(1, int(d.get("level", 1)))
				level = max_level
				var arr: Variant = d.get("blocks", [])
				if arr is Array and not (arr as Array).is_empty():
					build_world.load_array(arr)
					loaded = true
	if not loaded:
		_starter_ship()


func save_game() -> void:
	var d: Dictionary = {"quality": quality, "coins": coins, "level": max_level, "blocks": build_world.to_array()}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if state == "sail" or state == "won":
			stop_sail()
		else:
			save_game()
			get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


var _sit_cd: float = 0.0
var scale_cell: Variant = null


func _sit_on_cell(best: Vector3i) -> void:
	var sb: BlockData = build_world.blocks[best]
	player.sitting = true
	player.active = false
	player.velocity = Vector3.ZERO
	player.has_cell = true
	player.sit_cell = best
	player.global_position = BuildWorld.cell_center(best)
	player.visual.transform = Transform3D(BlockDefs.basis_for_dir(sb.dir), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, -0.33, 0.1))
	player.visual.set_mode("sit")


func _free_cell(c: Vector3i) -> bool:
	return not build_world.blocks.has(c) and c.y >= 0


func _stand_pos(c: Vector3i) -> Vector3:
	# где можно встать, чтобы не оказаться внутри блока
	var up := Vector3i(0, 1, 0)
	if _free_cell(c + up) and _free_cell(c + up * 2):
		return BuildWorld.cell_center(c) + Vector3(0, 0.6, 0)
	for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		var n: Vector3i = c + d
		if _free_cell(n) and _free_cell(n + up):
			return BuildWorld.cell_center(n) + Vector3(0, -0.4, 0)
	var y: int = c.y + 1
	while y < BuildWorld.MAX_Y + 3 and not (_free_cell(Vector3i(c.x, y, c.z)) and _free_cell(Vector3i(c.x, y + 1, c.z))):
		y += 1
	return BuildWorld.cell_center(Vector3i(c.x, y, c.z)) + Vector3(0, -0.4, 0)


func _stand_up() -> void:
	if player.has_cell:
		player.global_position = _stand_pos(player.sit_cell)
	player.sitting = false
	player.active = true
	player.has_cell = false
	player.visual.position = Vector3.ZERO
	player.visual.rotation = Vector3.ZERO
	player.visual.set_mode("ground")
	player.velocity = Vector3(0, 5.0, 0)
	_sit_cd = 0.9


func _build_seat_touch() -> void:
	if player.sitting or _sit_cd > 0.0 or player.is_on_floor():
		return
	var pp: Vector3 = player.global_position
	for c in build_world.blocks.keys():
		var b: BlockData = build_world.blocks[c]
		if b.type != "seat" and b.type != "helm":
			continue
		var cc: Vector3 = BuildWorld.cell_center(c)
		if Vector2(pp.x - cc.x, pp.z - cc.z).length() < 0.8 and pp.y > cc.y - 0.2 and pp.y < cc.y + 1.5:
			_sit_on_cell(c)
			return


func _on_build_changed() -> void:
	if player != null and player.sitting and player.has_cell and not build_world.blocks.has(player.sit_cell):
		_stand_up()
	hud.set_blocks(build_world.block_count(), BuildWorld.MAX_BLOCKS)
	_save_timer = 1.5


# ------------------------------------------------------------------ инструменты

func _on_tool(t: int) -> void:
	tool = t
	hud.size_panel.visible = (t == HUD.Tool.SCALE)
	match t:
		HUD.Tool.PLACE:
			hud.toast("Тапни по платформе или блоку — поставится выбранный блок")
		HUD.Tool.REMOVE:
			hud.toast("Тапни блок — он исчезнет")
		HUD.Tool.ROTATE:
			hud.toast("Тапни блок со стрелкой — он повернётся")
		HUD.Tool.PAINT:
			hud.toast("Выбери цвет справа и тапни блок")
		HUD.Tool.SCALE:
			hud.toast("Тапни блок и растяни: ширина, высота, длина")
		HUD.Tool.CONFIG:
			hud.toast("Тапни Мотор или Поршень — смени, чем он управляется")


func _handle_tap(pos: Vector2) -> void:
	var res: Dictionary = build_world.pick(cam.camera, pos)
	if res.is_empty():
		return
	var place_cell: Vector3i = res["place"]
	var hit_cell: Variant = res["cell"]
	var cpos: Vector3 = BuildWorld.cell_center(place_cell)
	if hit_cell != null:
		cpos = BuildWorld.cell_center(hit_cell as Vector3i)
	if player.global_position.distance_to(cpos) > REACH:
		hud.toast("Далеко! Подойди ближе")
		return
	match tool:
		HUD.Tool.PLACE:
			if not BuildWorld.in_bounds(place_cell):
				hud.toast("Здесь строить нельзя — край платформы")
			elif build_world.blocks.has(place_cell):
				pass
			elif build_world.block_count() >= BuildWorld.MAX_BLOCKS:
				hud.toast("Слишком много блоков!")
			else:
				# Не ставим блок внутрь персонажа
				var pp: Vector3 = player.global_position
				var bc: Vector3 = BuildWorld.cell_center(place_cell)
				if absf(bc.x - pp.x) < 0.8 and absf(bc.z - pp.z) < 0.8 and bc.y - 0.5 < pp.y + 1.7 and bc.y + 0.5 > pp.y:
					hud.toast("Тут стоит человечек — отойди")
				else:
					build_world.place(place_cell, current_type, current_color, 0)
					player.visual.wave(0.9)
		HUD.Tool.REMOVE:
			if hit_cell != null:
				build_world.remove(hit_cell as Vector3i)
		HUD.Tool.ROTATE:
			if hit_cell != null:
				if not build_world.rotate_block(hit_cell as Vector3i):
					hud.toast("Этот блок не поворачивается")
		HUD.Tool.PAINT:
			if hit_cell != null:
				build_world.paint_block(hit_cell as Vector3i, current_color)
		HUD.Tool.SCALE:
			if hit_cell != null:
				var sc: Vector3 = build_world.blocks[hit_cell as Vector3i].sz
				if BlockDefs.get_def(build_world.blocks[hit_cell as Vector3i].type)["joint"] != "":
					hud.toast("Этот блок нельзя растягивать")
				else:
					scale_cell = hit_cell
					hud.show_size(scale_cell, sc)
		HUD.Tool.CONFIG:
			if hit_cell != null:
				var c: Vector3i = hit_cell as Vector3i
				var m: int = build_world.cycle_mode(c)
				if m < 0:
					hud.toast("У этого блока нет настроек")
				else:
					var b: BlockData = build_world.blocks[c]
					hud.toast("%s: %s%s" % [BlockDefs.get_def(b.type)["name"], BlockDefs.CHANNEL_NAMES[b.channel()], " (наоборот)" if b.inverted() else ""])


# ------------------------------------------------------------------ ввод (касания)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event
		if t.pressed:
			_touches[t.index] = {"start": t.position, "pos": t.position, "time": Time.get_ticks_msec(), "moved": false}
			if _touches.size() == 2:
				_pinch_prev = _pinch_distance()
		else:
			if _touches.has(t.index):
				var info: Dictionary = _touches[t.index]
				var dt: int = Time.get_ticks_msec() - (info["time"] as int)
				if not (info["moved"] as bool) and dt < 450 and _touches.size() == 1 and state == "build":
					_handle_tap(t.position)
				_touches.erase(t.index)
			_pinch_prev = 0.0
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event
		if not _touches.has(d.index):
			return
		var info2: Dictionary = _touches[d.index]
		info2["pos"] = d.position
		if (d.position - (info2["start"] as Vector2)).length() > 14.0:
			info2["moved"] = true
		if _touches.size() == 1:
			if info2["moved"] as bool:
				cam.rotate_by(d.relative.x, d.relative.y)
		elif _touches.size() >= 2:
			var cur: float = _pinch_distance()
			if _pinch_prev > 1.0 and cur > 1.0:
				cam.zoom_by(_pinch_prev / cur)
			_pinch_prev = cur
			for k in _touches.keys():
				(_touches[k] as Dictionary)["moved"] = true
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam.zoom_by(0.9)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam.zoom_by(1.1)


func _pinch_distance() -> float:
	var keys: Array = _touches.keys()
	if keys.size() < 2:
		return 0.0
	var a: Vector2 = (_touches[keys[0]] as Dictionary)["pos"]
	var b: Vector2 = (_touches[keys[1]] as Dictionary)["pos"]
	return a.distance_to(b)


func _kbd_axis() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		v.y += 1.0
	return v


# ------------------------------------------------------------------ режимы

func start_sail() -> void:
	if state != "build":
		return
	if build_world.block_count() == 0:
		hud.toast("Сначала построй корабль!")
		return
	_begin_run(level)


func _begin_run(lvl: int) -> void:
	Water.level = 0.0
	var root := Node3D.new()
	root.name = "SailWorld"
	add_child(root)
	var crs := Course.new()
	crs.name = "Course"
	root.add_child(crs)
	var mx: float = 0.0
	for bc in build_world.blocks.keys():
		mx = maxf(mx, absf(float(bc.x)) + 0.5 * (build_world.blocks[bc] as BlockData).sz.x)
	crs.min_half_w = mx + 3.0
	crs.generate(lvl)
	var shp := Ship.new()
	shp.name = "Ship"
	root.add_child(shp)
	var err: String = shp.build(build_world.blocks, crs.spawn_transform())
	if err != "":
		root.queue_free()
		Water.level = BUILD_WATER_LEVEL
		hud.toast(err, 3.5)
		return
	sail_root = root
	course = crs
	ship = shp
	level = lvl
	run_coins = 0
	targets_hit = 0
	_sunk_timer = 0.0
	ship.drowned.connect(_on_drowned)
	ship.current_fn = course.current_at
	ship.bounds_half_w = course.half_w + 4.0
	course.treasure_reached.connect(_on_treasure)
	course.checkpoint_reached.connect(func(i: int) -> void: hud.toast("Чекпоинт %d! Здесь ты начнёшь, если разобьёшься" % i))
	course.target_hit.connect(func() -> void:
		targets_hit += 1
		hud.set_run_coins(targets_hit, 0)
		hud.toast("В цель!"))
	ship.attach_character(player.visual)
	remove_child(player)
	remove_child(build_world)
	_setup_environment(course.theme)
	state = "sail"
	hud.show_sail()
	hud.set_sail_buttons(ship.has_rocket, ship.has_cannon, ship.has_action)
	hud.set_run_coins(0, 0)
	hud.set_coins(lvl)
	hud.toast("Остров %d: плыви к сокровищу по -Z! Длина: %d м" % [lvl, int(course.length)], 3.2)
	cam.auto_follow_yaw = true
	cam.collide_mask = 2
	cam.distance = 15.0
	cam.pitch = -0.4
	cam.min_dist = 6.0
	cam.max_dist = 60.0
	cam.yaw = ship.heading_yaw()
	cam.snap_to(ship.center())


func stop_sail() -> void:
	if state == "build":
		return
	if ship != null:
		player.attach_visual()
	if sail_root != null:
		sail_root.queue_free()
	sail_root = null
	course = null
	ship = null
	Water.level = BUILD_WATER_LEVEL
	add_child(build_world)
	player.position = Vector3(0, 1.0, float(BuildWorld.MAX_Z) + 5.0)
	player.velocity = Vector3.ZERO
	player.sitting = false
	player.active = true
	add_child(player)
	player.attach_visual()
	_setup_environment(0)
	state = "build"
	hud.show_build()
	cam.auto_follow_yaw = false
	cam.collide_mask = 0
	cam.yaw = 0.0
	cam.distance = 14.0
	cam.pitch = -0.45
	cam.min_dist = 4.0
	cam.max_dist = 80.0
	cam.snap_to(player.position + Vector3(0, 1.2, 0))


func reset_to_checkpoint() -> void:
	if state != "sail" or ship == null:
		return
	var pos: Vector3 = course.checkpoint_pos
	var ch: Character = player.visual
	var old: Ship = ship
	var shp := Ship.new()
	shp.name = "Ship"
	sail_root.add_child(shp)
	var err: String = shp.build(build_world.blocks, Transform3D(Basis.IDENTITY, pos))
	if err != "":
		shp.queue_free()
		return
	shp.current_fn = course.current_at
	shp.bounds_half_w = course.half_w + 4.0
	shp.drowned.connect(_on_drowned)
	shp.attach_character(ch)
	old.queue_free()
	ship = shp
	_sunk_timer = 0.0
	hud.set_sail_buttons(ship.has_rocket, ship.has_cannon, ship.has_action)
	cam.yaw = ship.heading_yaw()
	cam.snap_to(ship.center())


func next_level() -> void:
	if state != "won":
		return
	var next: int = level + 1
	if ship != null:
		player.attach_visual()
	if sail_root != null:
		sail_root.queue_free()
	sail_root = null
	course = null
	ship = null
	state = "build"
	hud.hide_win()
	add_child(build_world)
	add_child(player)
	player.attach_visual()
	_begin_run(next)
	if state == "build":
		# запуск не удался - остаёмся на острове
		hud.show_build()
		cam.snap_to(player.position + Vector3(0, 1.2, 0))


func _on_drowned() -> void:
	hud.toast("Утонул! Возвращаю на чекпоинт")
	reset_to_checkpoint.call_deferred()


func _on_treasure() -> void:
	if state != "sail":
		return
	state = "won"
	if level >= max_level:
		max_level = level + 1
	save_game()
	ship.controls_enabled = false
	ship.cheer()
	hud.show_win("Сокровище найдено!", "Остров %d пройден!\nСбито целей: %d\nПрочность корабля: %d%%" % [level, targets_hit, int(ship.integrity() * 100.0)])


# ------------------------------------------------------------------ кадр

func _process(delta: float) -> void:
	Water.time += delta
	if _save_timer > 0.0:
		_save_timer -= delta
		if _save_timer <= 0.0:
			save_game()
	avatar_root.visible = state == "build"
	net_ui.visible = state == "build"
	if state == "build":
		var joy: Vector2 = hud.joystick.value + _kbd_axis()
		joy = joy.limit_length(1.0)
		if player.sitting and joy.length() > 0.45:
			_stand_up()
		player.move_input = joy
		player.cam_yaw = cam.yaw
		if player.sitting:
			player.visual.tick(delta, 0.0)
		_sit_cd = maxf(0.0, _sit_cd - delta)
		if Input.is_key_pressed(KEY_SPACE):
			if player.sitting:
				_stand_up()
			else:
				player.jump_requested = true
		_build_seat_touch()
		cam.follow(player.global_position + Vector3(0, 1.2, 0), delta)
		Water.update_mesh(water_mi, cam.focus)
	elif ship != null and ship.built:
		var joy2: Vector2 = hud.joystick.value + _kbd_axis()
		joy2 = joy2.limit_length(1.0)
		ship.throttle = -joy2.y
		ship.steer = joy2.x
		ship.boost = hud.rocket_btn.held or Input.is_key_pressed(KEY_SPACE)
		ship.fire = hud.fire_btn.held or Input.is_key_pressed(KEY_F)
		ship.action = hud.action_btn.held or Input.is_key_pressed(KEY_E)
		hud.rocket_btn.set_fill(ship.rocket_fuel_ratio)
		var c: Vector3 = ship.center()
		ship.swim_dir = joy2
		ship.swim_cam_yaw = cam.yaw
		hud.sail_jump_btn.visible = true
		cam.target_yaw = ship.heading_yaw()
		var fpos: Vector3 = ship.swim_pos if ship.char_state == "swim" else c
		cam.follow(fpos + Vector3(0, 0.8, 0), delta)
		Water.update_mesh(water_mi, cam.focus)
		hud.set_progress(-c.z, course.length + 22.0)
		hud.set_speed(ship.speed())
		hud.set_integrity(ship.integrity())
		if ship.character != null:
			ship.character.tick(delta, ship.char_speed)
		# утонул / улетел
		if state == "sail":
			if c.y < -17.0 or c.y > 150.0:
				_sunk_timer += delta
				if _sunk_timer > 1.0:
					hud.toast("Корабль потерян! Возвращаю на чекпоинт")
					reset_to_checkpoint()
			else:
				_sunk_timer = 0.0


func _net_state() -> Array:
	if state != "build" or player == null:
		return [Vector3.ZERO, 0.0, 0.0, 3]
	var mode: int = 0
	if player.sitting:
		mode = 1 if player.has_cell else 2
	var sp: float = Vector2(player.velocity.x, player.velocity.z).length()
	return [player.visual.global_position, player.visual.global_rotation.y, sp, mode]
