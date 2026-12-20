class_name BlockDefs
extends RefCounted
## Каталог блоков и процедурные модели (всё рисуется кодом, без внешних моделей).
## Передняя сторона блока всегда -Z. Для механизмов "front" = куда смотрит голова/тяга.

const DIRS: Array[Vector3] = [
	Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1),
	Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0),
]
const DIR_NAMES: Array[String] = ["вперёд", "вправо", "назад", "влево", "вверх", "вниз"]
const CATEGORIES: Array[String] = ["Блоки", "Сиденья", "Движение", "Механизмы"]
const CHANNEL_NAMES: Array[String] = ["Газ", "Руль", "Кнопка"]

const ORDER: Array[String] = [
	"wood", "metal", "float", "glass", "blade", "rudder", "flag",
	"seat", "helm",
	"engine", "outboard", "jet", "rocket", "balloon", "cannon", "tnt",
	"motor", "piston", "spring", "hinge", "anchor", "magnet",
	"prop", "turbo", "gyro", "grav", "chute", "servo", "lamp",
]

static var DEFS: Dictionary = _make_defs()
static var _mat_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}


static func _d(name: String, cat: int, mass: float, vol: float, col: Color, directional: bool, hint: String, joint: String = "") -> Dictionary:
	return {
		"name": name, "cat": cat, "mass": mass, "vol": vol, "color": col,
		"dir": directional, "hint": hint, "joint": joint,
	}


static func _make_defs() -> Dictionary:
	var d: Dictionary = {
		"wood": _d("Дерево", 0, 0.5, 1.0, Color(0.80, 0.56, 0.30), false, "Обычный блок. Плавает."),
		"metal": _d("Металл", 0, 2.2, 1.0, Color(0.62, 0.67, 0.72), false, "Тяжёлый. Ставь вниз как балласт."),
		"float": _d("Поплавок", 0, 0.15, 1.8, Color(0.95, 0.45, 0.15), false, "Очень лёгкий, сильно держит на воде."),
		"blade": _d("Лопасть", 0, 0.3, 0.3, Color(0.35, 0.75, 0.9), true, "Пластина. Лопасти на моторе = гребное колесо."),
		"rudder": _d("Руль", 0, 0.3, 0.3, Color(0.9, 0.3, 0.3), true, "Поворачивается вместе со штурвалом."),
		"seat": _d("Сиденье", 1, 0.5, 1.0, Color(0.75, 0.5, 0.3), true, "Обычное кресло. Просто посидеть."),
		"helm": _d("Штурвал", 1, 0.6, 1.0, Color(0.55, 0.35, 0.2), true, "Кресло рулевого. Без него не поплывёшь!"),
		"engine": _d("Двигатель", 2, 1.4, 0.8, Color(0.3, 0.33, 0.38), true, "Толкает вперёд (стрелка). Работает в воде."),
		"outboard": _d("Подвесной", 2, 1.2, 0.6, Color(0.85, 0.75, 0.2), true, "Двигатель, который поворачивается рулём."),
		"rocket": _d("Ракета", 2, 0.8, 0.5, Color(0.9, 0.9, 0.95), true, "Мощный рывок на кнопку. Топливо ограничено."),
		"balloon": _d("Шар", 2, 0.2, 0.2, Color(0.95, 0.25, 0.3), false, "Тянет вверх. Можно летать!"),
		"cannon": _d("Пушка", 2, 1.2, 0.6, Color(0.25, 0.25, 0.28), true, "Стреляет ядрами. Отдача толкает назад."),
		"motor": _d("Мотор", 3, 1.2, 1.0, Color(0.25, 0.45, 0.8), true, "Крутит всё, что приделано к голове. Режим - в Настройке."),
		"piston": _d("Поршень", 3, 1.0, 1.0, Color(0.7, 0.72, 0.78), true, "Выдвигает голову на кнопку (режим - в Настройке)."),
		"spring": _d("Пружина", 3, 0.6, 1.0, Color(0.85, 0.85, 0.3), true, "Пружинит. Прыгай и отскакивай!"),
		"hinge": _d("Шарнир", 3, 0.5, 1.0, Color(0.95, 0.75, 0.25), true, "Свободно вращается. Для дверей и крыльев."),
		"magnet": _d("Магнит", 3, 1.5, 0.8, Color(0.85, 0.2, 0.2), false, "Притягивает железные ящики на трассе."),
		"glass": _d("Стекло", 0, 0.3, 0.9, Color(0.6, 0.85, 1.0, 0.4), false, "Прозрачный блок. Для кабины и красоты."),
		"flag": _d("Флаг", 0, 0.1, 0.1, Color(0.92, 0.16, 0.22), false, "Украшение. Покрась в любой цвет!"),
		"jet": _d("Турбина", 2, 2.0, 0.5, Color(0.5, 0.55, 0.65), true, "Сильная тяга на газ. Работает и в воздухе."),
		"tnt": _d("Динамит", 2, 1.0, 0.8, Color(0.88, 0.14, 0.12), true, "Один взрыв на «Кнопку»: бросает вперёд и вверх."),
		"prop": _d("Пропеллер", 2, 0.5, 0.3, Color(0.9, 0.9, 0.95), true, "Тянет вперёд и в воздухе. Делай самолёты и вентиляторы!"),
		"turbo": _d("Турбо", 2, 1.0, 0.5, Color(0.95, 0.5, 0.1), true, "Мощный рывок вперёд на «Кнопку», потом перезарядка."),
		"gyro": _d("Гироскоп", 3, 1.2, 0.8, Color(0.4, 0.75, 0.55), false, "Выпрямляет корабль и гасит кувырки."),
		"grav": _d("Антиграв", 3, 2.0, 0.8, Color(0.55, 0.4, 0.9), false, "Держи «Кнопку» — корабль парит вверх."),
		"chute": _d("Парашют", 3, 0.3, 0.3, Color(0.95, 0.55, 0.15), false, "«Кнопка» — тормозит падение и скорость."),
		"servo": _d("Сервопривод", 3, 1.2, 1.0, Color(0.95, 0.5, 0.2), true, "Поворачивает голову на угол: руль, газ или кнопка (в Настройке).", "servo"),
		"lamp": _d("Лампа", 0, 0.2, 0.5, Color(1.0, 0.92, 0.55), false, "Светится. Покрась в любой цвет!"),
		"anchor": _d("Якорь", 3, 3.0, 0.6, Color(0.3, 0.33, 0.4), false, "Держи «Кнопку» — корабль тормозит."),
	}
	for k in ["motor", "piston", "spring", "hinge", "servo"]:
		(d[k] as Dictionary)["joint"] = k
	return d


## Размер коллайдера блока (в осях блока) с учётом растяжения по осям мира.
static func shape_size(type: String, dir: int, sz: Vector3) -> Vector3:
	var base := Vector3(0.96, 0.96, 0.96)
	match type:
		"blade":
			base = Vector3(0.96, 0.96, 0.2)
		"rudder":
			base = Vector3(0.2, 0.96, 0.96)
		"flag", "balloon":
			base = Vector3(0.4, 0.5, 0.4)
	var loc: Vector3 = (basis_for_dir(dir).inverse() * sz).abs()
	return Vector3(base.x * loc.x, base.y * loc.y, base.z * loc.z)


static func get_def(type: String) -> Dictionary:
	return DEFS[type]


static func is_joint(type: String) -> bool:
	return (DEFS[type]["joint"] as String) != ""


static func basis_for_dir(d: int) -> Basis:
	var up: Vector3 = Vector3.UP
	if d >= 4:
		up = Vector3(0, 0, -1)
	return Basis.looking_at(DIRS[d], up)


# ---------------------------------------------------------------- материалы

static var _bevel: ImageTexture
static var _tex_cache: Dictionary = {}
static var _cur_type: String = ""


static func bevel_texture() -> ImageTexture:
	if _bevel != null:
		return _bevel
	var n: int = 64
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var e: int = mini(mini(x, y), mini(n - 1 - x, n - 1 - y))
			var v: float = 1.0
			if e < 5:
				var lit: bool = (x < 5 and x <= y) or (y < 5 and y <= x)
				v = 1.12 if lit else 0.74
				if e == 0:
					v *= 0.82
			else:
				var dx: float = x - 31.5
				var dy: float = y - 31.5
				var d: float = sqrt(dx * dx + dy * dy)
				if d > 13.0 and d < 15.0:
					v = 0.9
				elif d <= 13.0:
					v = 1.05
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	img.generate_mipmaps()
	_bevel = ImageTexture.create_from_image(img)
	return _bevel



static func _h(x: int, y: int, s: int) -> float:
	var n: int = (x * 374761393 + y * 668265263 + s * 2147483647) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float(n & 0xffff) / 65535.0


static func _finish(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func wood_texture() -> ImageTexture:
	if _tex_cache.has("wood"):
		return _tex_cache["wood"]
	var n: int = 128
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	for y in n:
		var plank: int = y / 32
		var py: int = y % 32
		var shift: float = _h(plank, 1, 5) * 30.0
		for x in n:
			var grain: float = sin((x + shift) * 0.095 + py * 0.24)
			var v: float = 0.89 + 0.08 * _h(plank, 0, 7) + 0.035 * sin(py * 1.7 + grain * 2.4)
			var knot: float = Vector2((x - 36.0 - shift * 1.7) * 0.43, py - 15.0).length()
			if knot < 7.0:
				v -= 0.16 * (1.0 - knot / 7.0) * (1.0 + cos(knot * 2.6))
			if py < 2:
				v = 0.55
			elif py < 4:
				v = 1.08
			elif py > 29:
				v *= 0.82
			# гвозди
			var dx: float = minf(absf(x - 9.0), absf(x - 118.0))
			var nail: float = Vector2(dx, py - 16.0).length()
			if nail < 3.2:
				v = 0.39 if nail > 2.2 else (0.95 if py < 16 else 0.63)
			var e: int = mini(mini(x, y), mini(n - 1 - x, n - 1 - y))
			if e < 4:
				var lit: bool = (x < 4 and x <= y) or (y < 4 and y <= x)
				v *= 1.12 if lit else 0.7
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	_tex_cache["wood"] = _finish(img)
	return _tex_cache["wood"]


static func metal_texture() -> ImageTexture:
	if _tex_cache.has("metal"):
		return _tex_cache["metal"]
	var n: int = 128
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	for y in n:
		var row: float = (_h(0, y, 9) - 0.5) * 0.12
		for x in n:
			var v: float = 0.92 + row + (_h(x, y, 3) - 0.5) * 0.05
			var e: int = mini(mini(x, y), mini(n - 1 - x, n - 1 - y))
			if e < 5:
				var lit: bool = (x < 5 and x <= y) or (y < 5 and y <= x)
				v *= 1.18 if lit else 0.68
			elif e == 8 or e == 9:
				v *= 0.68 if e == 8 else 1.15
			var rx: int = mini(x, 127 - x) - 14
			var ry: int = mini(y, 127 - y) - 14
			var radius_sq: int = rx * rx + ry * ry
			if radius_sq < 40:
				v = 0.42 if radius_sq > 24 else (1.0 if y % 99 < 14 else 0.68)
			elif e > 19:
				# Рельефная диагональная насечка.
				var u: int = (x + y) % 24
				var w: int = (x - y + 144) % 24
				if u < 5 and w < 15:
					v *= 1.16 if u < 3 else 0.72
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	_tex_cache["metal"] = _finish(img)
	return _tex_cache["metal"]


static func noise_texture(seed_i: int, amp: float) -> ImageTexture:
	var key: String = "n%d" % seed_i
	if _tex_cache.has(key):
		return _tex_cache[key]
	var n: int = 128
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var a: float = _h(x / 4, y / 4, seed_i)
			var b: float = _h(x / 2, y / 2, seed_i + 1)
			var c: float = _h(x, y, seed_i + 2)
			var v: float = 1.0 + ((a * 0.5 + b * 0.3 + c * 0.2) - 0.5) * amp
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	_tex_cache[key] = _finish(img)
	return _tex_cache[key]


static func tex_for(type: String) -> ImageTexture:
	match type:
		"wood", "tnt", "seat", "helm", "cannon":
			return wood_texture()
		"metal", "engine", "jet", "anchor", "motor", "piston", "hinge", "magnet", "outboard", "prop", "turbo", "gyro", "grav", "servo":
			return metal_texture()
	return bevel_texture()


static func mat(c: Color, metallic: float = 0.0, rough: float = 0.75, emissive: float = 0.0, textured: bool = false) -> StandardMaterial3D:
	var key: String = "%s_%.1f_%.1f_%.1f_%s_%s" % [c.to_html(true), metallic, rough, emissive, textured, _cur_type if textured else ""]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	var sat: Color = Color.from_hsv(c.h, minf(1.0, c.s * 1.3), c.v, c.a)
	m.albedo_color = Color(sat.r * 0.97, sat.g * 0.97, sat.b * 0.97, c.a)
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if textured:
		m.albedo_texture = tex_for(_cur_type)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.metallic = metallic
	m.roughness = rough
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emissive * 0.5
	_mat_cache[key] = m
	return m


static func _box_mesh(size: Vector3) -> BoxMesh:
	var key: String = "b%s" % size
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := BoxMesh.new()
	m.size = size
	_mesh_cache[key] = m
	return m


static func _put(parent: Node3D, mesh: Mesh, pos: Vector3, col: Color, rot_deg: Vector3 = Vector3.ZERO, metallic: float = 0.0, rough: float = 0.75, emissive: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(col, metallic, rough, emissive)
	mi.position = pos
	if rot_deg != Vector3.ZERO:
		mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _box(parent: Node3D, size: Vector3, pos: Vector3, col: Color, rot_deg: Vector3 = Vector3.ZERO, metallic: float = 0.0, rough: float = 0.75, emissive: float = 0.0) -> MeshInstance3D:
	var mi: MeshInstance3D = _put(parent, _box_mesh(size), pos, col, rot_deg, metallic, rough, emissive)
	if minf(size.x, minf(size.y, size.z)) >= 0.3:
		mi.material_override = mat(col, metallic, rough, emissive, true)
	return mi


static func _cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, col: Color, rot_deg: Vector3 = Vector3.ZERO, metallic: float = 0.0, rough: float = 0.75, emissive: float = 0.0, seg: int = 12) -> MeshInstance3D:
	var key: String = "c%.3f_%.3f_%.3f_%d" % [r_top, r_bot, h, seg]
	var m: CylinderMesh
	if _mesh_cache.has(key):
		m = _mesh_cache[key]
	else:
		m = CylinderMesh.new()
		m.top_radius = r_top
		m.bottom_radius = r_bot
		m.height = h
		m.radial_segments = seg
		m.rings = 1
		_mesh_cache[key] = m
	return _put(parent, m, pos, col, rot_deg, metallic, rough, emissive)


static func _sph(parent: Node3D, r: float, pos: Vector3, col: Color, metallic: float = 0.0, rough: float = 0.6, emissive: float = 0.0, seg: int = 14) -> MeshInstance3D:
	var key: String = "s%.3f_%d" % [r, seg]
	var m: SphereMesh
	if _mesh_cache.has(key):
		m = _mesh_cache[key]
	else:
		m = SphereMesh.new()
		m.radius = r
		m.height = r * 2.0
		m.radial_segments = seg
		m.rings = maxi(4, seg / 2)
		_mesh_cache[key] = m
	return _put(parent, m, pos, col, Vector3.ZERO, metallic, rough, emissive)


static func _torus(parent: Node3D, inner: float, outer: float, pos: Vector3, col: Color, rot_deg: Vector3 = Vector3.ZERO, metallic: float = 0.0, rough: float = 0.5) -> MeshInstance3D:
	var key: String = "t%.3f_%.3f" % [inner, outer]
	var m: TorusMesh
	if _mesh_cache.has(key):
		m = _mesh_cache[key]
	else:
		m = TorusMesh.new()
		m.inner_radius = inner
		m.outer_radius = outer
		m.rings = 14
		m.ring_segments = 6
		_mesh_cache[key] = m
	return _put(parent, m, pos, col, rot_deg, metallic, rough)


static func _node(parent: Node3D, name: String, pos: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position = pos
	parent.add_child(n)
	return n


static func shade(c: Color, f: float) -> Color:
	return Color(clampf(c.r * f, 0, 1), clampf(c.g * f, 0, 1), clampf(c.b * f, 0, 1), 1.0)


# ---------------------------------------------------------------- модели

## Основная модель блока (центр - в нуле, перед - в -Z).
static func make_visual(type: String, col: Color) -> Node3D:
	_cur_type = type
	var root := Node3D.new()
	root.name = "V_" + type
	var dark: Color = shade(col, 0.6)
	var light: Color = shade(col, 1.25)
	match type:
		"wood":
			_box(root, Vector3(0.98, 0.98, 0.98), Vector3.ZERO, col)
		"metal":
			_box(root, Vector3(0.98, 0.98, 0.98), Vector3.ZERO, col, Vector3.ZERO, 0.8, 0.35)
		"float":
			_box(root, Vector3(0.98, 0.98, 0.98), Vector3.ZERO, col, Vector3.ZERO, 0.0, 0.4)
			_box(root, Vector3(1.0, 0.26, 1.0), Vector3.ZERO, Color(0.97, 0.97, 0.97))
		"blade":
			_box(root, Vector3(0.98, 0.98, 0.12), Vector3.ZERO, col, Vector3.ZERO, 0.0, 0.4)
			_box(root, Vector3(0.98, 0.14, 0.2), Vector3(0, -0.42, 0), dark)
		"rudder":
			var pivot: Node3D = _node(root, "Pivot")
			_box(pivot, Vector3(0.12, 0.98, 0.98), Vector3.ZERO, col, Vector3.ZERO, 0.0, 0.4)
			_box(pivot, Vector3(0.2, 0.14, 0.98), Vector3(0, 0.42, 0), dark)
		"seat":
			_seat_parts(root, col, false)
		"helm":
			_seat_parts(root, col, true)
		"engine":
			_cyl(root, 0.3, 0.34, 0.8, Vector3(0, 0, 0.0), col, Vector3(90, 0, 0), 0.6, 0.4)
			_box(root, Vector3(0.5, 0.2, 0.5), Vector3(0, 0.34, 0.0), Color(0.85, 0.2, 0.2))
			_cyl(root, 0.0, 0.14, 0.3, Vector3(0, 0.55, -0.1), Color(1, 0.85, 0.2), Vector3(-90, 0, 0), 0.0, 0.5, 0.3)
			var spin: Node3D = _node(root, "Spin", Vector3(0, 0, 0.5))
			_cyl(spin, 0.06, 0.06, 0.2, Vector3.ZERO, Color(0.2, 0.2, 0.2), Vector3(90, 0, 0))
			_box(spin, Vector3(0.9, 0.12, 0.04), Vector3.ZERO, Color(0.8, 0.8, 0.85), Vector3.ZERO, 0.7, 0.3)
			_box(spin, Vector3(0.12, 0.9, 0.04), Vector3.ZERO, Color(0.8, 0.8, 0.85), Vector3.ZERO, 0.7, 0.3)
		"outboard":
			var piv: Node3D = _node(root, "Pivot")
			_box(piv, Vector3(0.5, 0.4, 0.6), Vector3(0, 0.3, 0.1), col)
			_cyl(piv, 0.07, 0.07, 0.95, Vector3(0, -0.1, 0.1), Color(0.3, 0.3, 0.33), Vector3.ZERO, 0.6, 0.4)
			var spin2: Node3D = _node(piv, "Spin", Vector3(0, -0.5, 0.3))
			_cyl(spin2, 0.07, 0.07, 0.15, Vector3.ZERO, Color(0.2, 0.2, 0.2), Vector3(90, 0, 0))
			_box(spin2, Vector3(0.7, 0.1, 0.04), Vector3.ZERO, Color(0.8, 0.8, 0.85), Vector3.ZERO, 0.7, 0.3)
			_box(spin2, Vector3(0.1, 0.7, 0.04), Vector3.ZERO, Color(0.8, 0.8, 0.85), Vector3.ZERO, 0.7, 0.3)
			_cyl(root, 0.0, 0.12, 0.28, Vector3(0, 0.58, -0.1), Color(1, 0.85, 0.2), Vector3(-90, 0, 0), 0.0, 0.5, 0.3)
		"rocket":
			_cyl(root, 0.26, 0.28, 0.7, Vector3(0, 0, 0.05), col, Vector3(90, 0, 0), 0.3, 0.4)
			_cyl(root, 0.0, 0.26, 0.3, Vector3(0, 0, -0.45), Color(0.9, 0.2, 0.2), Vector3(-90, 0, 0), 0.0, 0.4)
			_box(root, Vector3(0.7, 0.08, 0.3), Vector3(0, 0, 0.32), Color(0.9, 0.2, 0.2))
			_box(root, Vector3(0.08, 0.7, 0.3), Vector3(0, 0, 0.32), Color(0.9, 0.2, 0.2))
			_cyl(root, 0.18, 0.12, 0.12, Vector3(0, 0, 0.45), Color(0.2, 0.2, 0.2), Vector3(90, 0, 0))
			var flame: Node3D = _node(root, "Flame", Vector3(0, 0, 0.95))
			_cyl(flame, 0.0, 0.2, 0.9, Vector3.ZERO, Color(1.0, 0.65, 0.1), Vector3(90, 0, 0), 0.0, 0.5, 2.0)
			flame.visible = false
		"balloon":
			_sph(root, 0.52, Vector3(0, 0.0, 0), col, 0.0, 0.35)
			_box(root, Vector3(0.5, 0.06, 0.5), Vector3(0, -0.5, 0), Color(0.4, 0.28, 0.15))
			_box(root, Vector3(0.05, 0.3, 0.05), Vector3(0.0, -0.36, 0), Color(0.3, 0.2, 0.1))
			_torus(root, 0.42, 0.5, Vector3(0, 0.0, 0), Color(1, 0.9, 0.3), Vector3.ZERO, 0.0, 0.4)
		"cannon":
			_box(root, Vector3(0.8, 0.3, 0.7), Vector3(0, -0.32, 0.05), Color(0.6, 0.4, 0.22))
			_cyl(root, 0.17, 0.22, 1.0, Vector3(0, -0.05, -0.1), col, Vector3(90, 0, 0), 0.7, 0.35)
			_cyl(root, 0.2, 0.2, 0.1, Vector3(0, -0.05, -0.62), Color(0.15, 0.15, 0.17), Vector3(90, 0, 0), 0.5, 0.4)
			_cyl(root, 0.17, 0.17, 0.12, Vector3(-0.42, -0.35, 0.05), Color(0.3, 0.2, 0.1), Vector3(0, 0, 90))
			_cyl(root, 0.17, 0.17, 0.12, Vector3(0.42, -0.35, 0.05), Color(0.3, 0.2, 0.1), Vector3(0, 0, 90))
		"motor":
			_box(root, Vector3(0.98, 0.98, 0.5), Vector3(0, 0, 0.24), col, Vector3.ZERO, 0.4, 0.45)
			_box(root, Vector3(0.5, 0.18, 0.3), Vector3(0, 0.5, 0.3), Color(0.9, 0.25, 0.2))
			_cyl(root, 0.3, 0.3, 0.1, Vector3(0, 0, -0.06), Color(0.15, 0.15, 0.2), Vector3(90, 0, 0), 0.6, 0.4)
		"piston":
			_cyl(root, 0.4, 0.4, 0.9, Vector3(0, 0, 0.05), col, Vector3(90, 0, 0), 0.7, 0.3)
			_cyl(root, 0.44, 0.44, 0.1, Vector3(0, 0, 0.46), Color(0.25, 0.25, 0.3), Vector3(90, 0, 0), 0.6, 0.4)
			_box(root, Vector3(0.98, 0.1, 0.1), Vector3(0, 0.0, 0.46), Color(0.9, 0.35, 0.2))
		"spring":
			_box(root, Vector3(0.9, 0.9, 0.12), Vector3(0, 0, 0.44), dark)
			var coil: Node3D = _node(root, "Coil", Vector3(0, 0, 0.44))
			for i in 6:
				_torus(coil, 0.34, 0.42, Vector3(0, 0, -0.08 - i * 0.16), col, Vector3(90, 0, 0), 0.6, 0.35)
		"hinge":
			_box(root, Vector3(0.98, 0.98, 0.45), Vector3(0, 0, 0.27), col, Vector3.ZERO, 0.3, 0.5)
			_box(root, Vector3(0.3, 0.9, 0.2), Vector3(0, 0, 0.0), dark)
		"magnet":
			_box(root, Vector3(0.9, 0.34, 0.5), Vector3(0, 0.36, 0), col)
			_box(root, Vector3(0.3, 0.7, 0.5), Vector3(-0.3, -0.0, 0), col)
			_box(root, Vector3(0.3, 0.7, 0.5), Vector3(0.3, -0.0, 0), col)
			_box(root, Vector3(0.3, 0.22, 0.5), Vector3(-0.3, -0.4, 0), Color(0.85, 0.88, 0.92), Vector3.ZERO, 0.8, 0.3)
			_box(root, Vector3(0.3, 0.22, 0.5), Vector3(0.3, -0.4, 0), Color(0.85, 0.88, 0.92), Vector3.ZERO, 0.8, 0.3)
			var glow: Node3D = _node(root, "Glow", Vector3(0, -0.5, 0))
			_torus(glow, 0.28, 0.34, Vector3.ZERO, Color(0.3, 0.7, 1.0), Vector3.ZERO, 0.0, 0.3)
			glow.visible = false
		"glass":
			_box(root, Vector3(0.98, 0.98, 0.98), Vector3.ZERO, col, Vector3.ZERO, 0.0, 0.1)
			_box(root, Vector3(1.0, 0.08, 1.0), Vector3(0, 0.46, 0), Color(0.35, 0.45, 0.55))
			_box(root, Vector3(1.0, 0.08, 1.0), Vector3(0, -0.46, 0), Color(0.35, 0.45, 0.55))
		"flag":
			_cyl(root, 0.03, 0.03, 1.1, Vector3(0, 0.05, 0), Color(0.75, 0.75, 0.78), Vector3.ZERO, 0.6, 0.4, 0.0, 6)
			_box(root, Vector3(0.6, 0.36, 0.04), Vector3(0.32, 0.38, 0), col)
			_box(root, Vector3(0.3, 0.08, 0.3), Vector3(0, -0.46, 0), Color(0.4, 0.3, 0.2))
		"tnt":
			_box(root, Vector3(0.98, 0.98, 0.98), Vector3.ZERO, col)
			_box(root, Vector3(1.0, 0.3, 1.0), Vector3.ZERO, Color(0.95, 0.95, 0.95))
			_cyl(root, 0.03, 0.03, 0.25, Vector3(0, 0.6, 0), Color(0.15, 0.1, 0.05), Vector3.ZERO, 0.0, 0.8, 0.0, 6)
			_sph(root, 0.07, Vector3(0, 0.75, 0), Color(1, 0.8, 0.2), 0.0, 0.5, 1.5, 6)
			_cyl(root, 0.0, 0.12, 0.28, Vector3(0, 0.0, -0.58), Color(1, 0.85, 0.2), Vector3(-90, 0, 0), 0.0, 0.5, 0.3)
		"prop":
			_cyl(root, 0.2, 0.26, 0.5, Vector3(0, 0, 0.2), col, Vector3(90, 0, 0), 0.5, 0.4)
			_box(root, Vector3(0.5, 0.2, 0.5), Vector3(0, 0.3, 0.2), Color(0.85, 0.2, 0.2))
			var psp: Node3D = _node(root, "Spin", Vector3(0, 0, -0.1))
			_cyl(psp, 0.09, 0.09, 0.22, Vector3.ZERO, Color(0.25, 0.25, 0.28), Vector3(90, 0, 0))
			for kk in 3:
				_box(psp, Vector3(0.16, 0.95, 0.04), Vector3.ZERO, Color(0.85, 0.85, 0.9), Vector3(0, 0, kk * 60.0), 0.7, 0.3)
		"turbo":
			_cyl(root, 0.34, 0.4, 0.9, Vector3(0, 0, 0.0), col, Vector3(90, 0, 0), 0.5, 0.35)
			_cyl(root, 0.3, 0.22, 0.2, Vector3(0, 0, 0.52), Color(0.2, 0.2, 0.22), Vector3(90, 0, 0), 0.6, 0.4)
			_box(root, Vector3(0.9, 0.1, 0.5), Vector3(0, 0.0, 0.1), Color(1.0, 0.85, 0.1))
			var tfl: Node3D = _node(root, "Flame", Vector3(0, 0, 1.0))
			_cyl(tfl, 0.0, 0.3, 1.3, Vector3.ZERO, Color(1.0, 0.55, 0.1), Vector3(90, 0, 0), 0.0, 0.5, 2.0)
			tfl.visible = false
		"gyro":
			_box(root, Vector3(0.98, 0.98, 0.98), Vector3.ZERO, col, Vector3.ZERO, 0.5, 0.4)
			var gsp: Node3D = _node(root, "Spin", Vector3.ZERO)
			_cyl(gsp, 0.42, 0.42, 1.02, Vector3.ZERO, Color(0.9, 0.9, 0.95), Vector3(90, 0, 0), 0.8, 0.25)
			_cyl(gsp, 0.12, 0.12, 1.06, Vector3.ZERO, Color(0.9, 0.25, 0.2), Vector3(90, 0, 0), 0.4, 0.4)
		"grav":
			_box(root, Vector3(0.98, 0.5, 0.98), Vector3(0, -0.24, 0), col, Vector3.ZERO, 0.5, 0.35)
			_cyl(root, 0.36, 0.4, 0.2, Vector3(0, 0.1, 0), Color(0.85, 0.85, 0.95), Vector3.ZERO, 0.7, 0.3)
			var gl: Node3D = _node(root, "Glow", Vector3(0, 0.3, 0))
			_sph(gl, 0.3, Vector3.ZERO, Color(0.5, 0.9, 1.0), 0.0, 0.3, 2.0)
			gl.visible = false
		"chute":
			_box(root, Vector3(0.5, 0.5, 0.4), Vector3(0, 0, 0), Color(0.45, 0.3, 0.2))
			_sph(root, 0.34, Vector3(0, 0.38, 0), col, 0.0, 0.7, 0.0, 10)
			_box(root, Vector3(0.6, 0.06, 0.06), Vector3(0, 0.1, 0), Color(0.95, 0.95, 0.95))
		"servo":
			_box(root, Vector3(0.98, 0.98, 0.5), Vector3(0, 0, 0.24), col, Vector3.ZERO, 0.4, 0.45)
			_box(root, Vector3(0.5, 0.18, 0.3), Vector3(0, 0.5, 0.3), Color(0.2, 0.7, 0.3))
			_cyl(root, 0.3, 0.3, 0.1, Vector3(0, 0, -0.06), Color(0.15, 0.15, 0.2), Vector3(90, 0, 0), 0.6, 0.4)
			_box(root, Vector3(0.7, 0.07, 0.06), Vector3(0, 0, 0.5), Color(1, 1, 1))
		"lamp":
			_box(root, Vector3(0.98, 0.98, 0.98), Vector3.ZERO, shade(col, 0.55), Vector3.ZERO, 0.3, 0.5)
			_box(root, Vector3(0.8, 0.8, 0.8), Vector3.ZERO, col, Vector3.ZERO, 0.0, 0.3, 1.6)
			_box(root, Vector3(1.0, 0.1, 1.0), Vector3(0, 0.46, 0), Color(0.3, 0.3, 0.33))
			_box(root, Vector3(1.0, 0.1, 1.0), Vector3(0, -0.46, 0), Color(0.3, 0.3, 0.33))
		"anchor":
			_box(root, Vector3(0.14, 0.95, 0.14), Vector3(0, 0, 0), col, Vector3.ZERO, 0.7, 0.4)
			_box(root, Vector3(0.7, 0.14, 0.14), Vector3(0, 0.25, 0), col, Vector3.ZERO, 0.7, 0.4)
			_torus(root, 0.05, 0.14, Vector3(0, 0.5, 0), col, Vector3(90, 0, 0), 0.7, 0.4)
			_box(root, Vector3(0.48, 0.12, 0.12), Vector3(-0.2, -0.4, 0), col, Vector3(0, 0, 30), 0.7, 0.4)
			_box(root, Vector3(0.48, 0.12, 0.12), Vector3(0.2, -0.4, 0), col, Vector3(0, 0, -30), 0.7, 0.4)
		"jet":
			_cyl(root, 0.38, 0.32, 0.95, Vector3.ZERO, col, Vector3(90, 0, 0), 0.7, 0.35)
			_torus(root, 0.3, 0.42, Vector3(0, 0, -0.5), Color(0.85, 0.85, 0.9), Vector3(90, 0, 0), 0.8, 0.3)
			_cyl(root, 0.0, 0.12, 0.28, Vector3(0, 0.5, -0.1), Color(1, 0.85, 0.2), Vector3(-90, 0, 0), 0.0, 0.5, 0.3)
			var jspin: Node3D = _node(root, "Spin", Vector3(0, 0, -0.4))
			_box(jspin, Vector3(0.6, 0.07, 0.03), Vector3.ZERO, Color(0.2, 0.2, 0.25))
			_box(jspin, Vector3(0.07, 0.6, 0.03), Vector3.ZERO, Color(0.2, 0.2, 0.25))
			var jflame: Node3D = _node(root, "Flame", Vector3(0, 0, 1.15))
			_cyl(jflame, 0.0, 0.3, 1.3, Vector3.ZERO, Color(1.0, 0.55, 0.1), Vector3(90, 0, 0), 0.0, 0.5, 2.0)
			jflame.visible = false
		_:
			_box(root, Vector3(0.98, 0.98, 0.98), Vector3.ZERO, col)
	return root


static func _seat_parts(root: Node3D, col: Color, helm: bool) -> void:
	var dark: Color = shade(col, 0.7)
	_box(root, Vector3(0.98, 0.45, 0.98), Vector3(0, -0.275, 0), col)
	var cushion: Color = Color(0.8, 0.2, 0.2) if helm else Color(0.25, 0.55, 0.85)
	_box(root, Vector3(0.82, 0.12, 0.78), Vector3(0, -0.01, 0.03), cushion)
	_box(root, Vector3(0.9, 0.75, 0.14), Vector3(0, 0.2, 0.42), dark)
	_box(root, Vector3(0.76, 0.39, 0.08), Vector3(0, 0.32, 0.32), cushion)
	for side in [-1.0, 1.0]:
		_box(root, Vector3(0.09, 0.13, 0.64), Vector3(side * 0.44, 0.09, 0.04), dark)
	if helm:
		_cyl(root, 0.04, 0.04, 0.5, Vector3(0, 0.1, -0.32), Color(0.3, 0.3, 0.3), Vector3(-30, 0, 0))
		var brass := Color(1.0, 0.76, 0.27)
		var wheel := _node(root, "Wheel", Vector3(0, 0.34, -0.35))
		wheel.rotation_degrees.x = 60.0
		_torus(wheel, 0.17, 0.23, Vector3.ZERO, dark, Vector3.ZERO, 0.15, 0.5)
		for angle in [0, 60, 120]:
			_box(wheel, Vector3(0.54, 0.035, 0.035), Vector3.ZERO, brass, Vector3(0, angle, 0), 0.5)
		_cyl(wheel, 0.065, 0.065, 0.09, Vector3.ZERO, brass, Vector3.ZERO, 0.65)


## Подвижная "голова" механизма (вращается/выдвигается). Позиция - в системе блока.
static func make_head_visual(type: String, col: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "H_" + type
	var dark: Color = shade(col, 0.6)
	match type:
		"motor":
			_cyl(root, 0.45, 0.45, 0.14, Vector3(0, 0, -0.43), Color(0.85, 0.85, 0.9), Vector3(90, 0, 0), 0.7, 0.3)
			_box(root, Vector3(0.22, 0.22, 0.2), Vector3(0.0, 0.3, -0.5), Color(0.95, 0.3, 0.2))
			_box(root, Vector3(0.22, 0.22, 0.2), Vector3(0.0, -0.3, -0.5), Color(0.2, 0.3, 0.9))
		"hinge":
			_cyl(root, 0.15, 0.15, 1.0, Vector3(0, 0, -0.1), dark, Vector3(90, 0, 0), 0.6, 0.4)
			_cyl(root, 0.4, 0.4, 0.1, Vector3(0, 0, -0.45), Color(0.9, 0.9, 0.95), Vector3(90, 0, 0), 0.6, 0.35)
			_box(root, Vector3(0.14, 0.7, 0.14), Vector3(0, 0, -0.52), Color(0.95, 0.3, 0.2))
		"piston":
			_cyl(root, 0.13, 0.13, 1.3, Vector3(0, 0, 0.0), Color(0.88, 0.9, 0.95), Vector3(90, 0, 0), 0.8, 0.25)
			_box(root, Vector3(0.9, 0.9, 0.12), Vector3(0, 0, -0.45), dark, Vector3.ZERO, 0.5, 0.4)
		"spring":
			_box(root, Vector3(0.9, 0.9, 0.12), Vector3(0, 0, -0.45), dark, Vector3.ZERO, 0.5, 0.4)
		"servo":
			_cyl(root, 0.45, 0.45, 0.14, Vector3(0, 0, -0.43), Color(0.95, 0.95, 0.95), Vector3(90, 0, 0), 0.7, 0.3)
			_box(root, Vector3(0.9, 0.12, 0.2), Vector3(0, 0, -0.5), Color(0.2, 0.7, 0.3))
		_:
			_box(root, Vector3(0.5, 0.5, 0.1), Vector3(0, 0, -0.45), col)
	return root


## Модель для иконки палитры (с лёгким поворотом камеры задаётся снаружи).
static func make_icon_scene_visual(type: String) -> Node3D:
	var d: Dictionary = DEFS[type]
	var col: Color = d["color"]
	var root := Node3D.new()
	var v: Node3D = make_visual(type, col)
	root.add_child(v)
	if is_joint(type):
		root.add_child(make_head_visual(type, col))
	return root
