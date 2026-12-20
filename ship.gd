class_name Ship
extends Node3D
## Физический корабль. Блоки склеиваются в жёсткие тела; Мотор/Шарнир/Поршень/Пружина
## разделяют тела и соединяются суставами. Вода: плавучесть и сопротивление считаются
## отдельно для каждого блока, поэтому форма и вес корабля реально влияют на езду.

const DIRS_I: Array[Vector3i] = [
	Vector3i(0, 0, -1), Vector3i(1, 0, 0), Vector3i(0, 0, 1),
	Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0),
]

const G := 9.8
const DRAG_LIN := 0.55
const DRAG_QUAD := 0.035
const ENGINE_THRUST := 48.0
const PROP_THRUST := 34.0
const TURBO_THRUST := 190.0
const OUTBOARD_THRUST := 40.0
const ROCKET_THRUST := 95.0
const JET_THRUST := 62.0
const ROCKET_FUEL := 3.2
const BALLOON_LIFT := 14.0
const BLADE_K := 20.0
const RUDDER_K := 22.0
const MOTOR_SPEED := 7.0
const MOTOR_IMPULSE := 5.0
const PISTON_KP := 420.0
const PISTON_KD := 45.0
const PISTON_MAX := 700.0
const SPRING_REST := 0.6
const MAGNET_RANGE := 11.0
const CANNON_SPEED := 26.0

const HP := {"wood": 40.0, "metal": 140.0, "float": 28.0, "glass": 14.0, "tnt": 18.0, "helm": 99999.0}
const HP_DEFAULT := 55.0
const WALK_TOP := {"seat": 0.06, "helm": 0.06, "engine": 0.42, "outboard": 0.5, "cannon": 0.4, "rocket": 0.3, "anchor": 0.35, "glass": 0.46, "jet": 0.35}
const INERT: Array[String] = ["wood", "metal", "glass", "float", "flag"]
const NONWALK: Array[String] = ["flag", "balloon", "blade", "rudder", "magnet"]
const MASK_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_always, cull_back;
void fragment() {
	ALBEDO = vec3(1.0);
}
"""

class SB:
	var hp: float = 55.0
	var inert: bool = false
	var shape_node: CollisionShape3D
	var cell: Vector3i
	var data: BlockData
	var type: String = ""
	var body: RigidBody3D
	var bi: int = 0
	var lpos: Vector3 = Vector3.ZERO
	var lbasis: Basis = Basis.IDENTITY
	var fwd_local: Vector3 = Vector3(0, 0, -1)
	var mass: float = 0.5
	var vol: float = 1.0
	var dragf: float = 1.0
	var extent_size: Vector3 = Vector3.ONE
	var vis: Node3D
	var spin_node: Node3D
	var flame: Node3D
	var pivot: Node3D
	var glow: Node3D
	var fuel: float = ROCKET_FUEL
	var cooldown: float = 0.0
	var spin: float = 0.0
	var sub: float = 0.0


class JT:
	var cell: Vector3i
	var kind: String = ""
	var node: Joint3D
	var base: RigidBody3D
	var head: RigidBody3D
	var bi_base: int = 0
	var bi_head: int = 0
	var axis_local: Vector3 = Vector3(0, 0, -1)
	var data: BlockData
	var lpos: Vector3 = Vector3.ZERO
	var coil: Node3D
	var pos: float = 0.0


var bodies: Array[RigidBody3D] = []
var sbs: Array[SB] = []
var joints: Array[JT] = []
var main_body: RigidBody3D
var helm: SB
var cur_seat: SB
var sit_cd: float = 0.0
var _tick_n: int = 0
var _pending_dt: float = 0.0
var _cache_f: Array[Vector3] = []
var _cache_t: Array[Vector3] = []
var climb_t: float = 0.0
var climb_cd: float = 0.0
var spawn_xf: Transform3D = Transform3D.IDENTITY
var total_mass: float = 1.0
var com_local: Vector3 = Vector3.ZERO
var built: bool = false

# управление
var throttle: float = 0.0
var steer: float = 0.0
var boost: bool = false
var fire: bool = false
var action: bool = false
var controls_enabled: bool = true

var current_fn: Callable = Callable()
var character: Character
var seated: bool = true
var char_state: String = "seated"  # seated | standing | swim
var swim_pos: Vector3 = Vector3.ZERO
var swim_vel: Vector3 = Vector3.ZERO
var swim_dir: Vector2 = Vector2.ZERO
var swim_cam_yaw: float = 0.0
var flip_timer: float = 0.0
var bounds_half_w: float = 30.0
var _frame: int = 0
var _box_shape: BoxShape3D
var _blade_shape: BoxShape3D
var _fin_shape: BoxShape3D
var _small_shape: BoxShape3D

var has_rocket: bool = false
var has_cannon: bool = false
var has_action: bool = false
var rocket_fuel_ratio: float = 1.0

signal ball_fired
signal drowned

var main_bi: int = 0
var initial_blocks: int = 1
var mask_node: Node = null
var grace: float = 0.6
var swim_time: float = 0.0
var walk_pos: Vector3 = Vector3.ZERO
var walk_vy: float = 0.0
var walk_yaw: float = 0.0
var char_speed: float = 0.0
var deck: Dictionary = {}
var deck_min: float = 0.0
var _pending_hits: Array = []


# ------------------------------------------------------------------ сборка

static func _find(parent: Dictionary, x: Vector3i) -> Vector3i:
	var r: Vector3i = x
	while parent[r] != r:
		r = parent[r]
	var cur: Vector3i = x
	while parent[cur] != r:
		var nxt: Vector3i = parent[cur]
		parent[cur] = r
		cur = nxt
	return r


static func _union(parent: Dictionary, a: Vector3i, b: Vector3i) -> void:
	var ra: Vector3i = _find(parent, a)
	var rb: Vector3i = _find(parent, b)
	if ra != rb:
		parent[rb] = ra


static func _head_cell(data: Dictionary, c: Vector3i) -> Vector3i:
	var b: BlockData = data[c]
	return c + DIRS_I[b.dir]


static func _is_cut(data: Dictionary, a: Vector3i, b: Vector3i) -> bool:
	var da: BlockData = data[a]
	var db: BlockData = data[b]
	if BlockDefs.is_joint(da.type) and _head_cell(data, a) == b:
		return true
	if BlockDefs.is_joint(db.type) and _head_cell(data, b) == a:
		return true
	return false


static func _frame_basis(axis: Vector3, col: int) -> Basis:
	var a: Vector3 = axis.normalized()
	var u: Vector3 = Vector3.UP if absf(a.y) < 0.9 else Vector3.FORWARD
	var p: Vector3 = a.cross(u).normalized()
	var q: Vector3 = a.cross(p).normalized()
	var bs: Basis
	if col == 0:
		bs = Basis(a, p, q)
	else:
		bs = Basis(p, q, a)
	if bs.determinant() < 0.0:
		if col == 0:
			bs = Basis(a, -p, q)
		else:
			bs = Basis(p, -q, a)
	return bs


## Возвращает "" если успешно, иначе текст ошибки для игрока.
func build(data: Dictionary, xf: Transform3D) -> String:
	spawn_xf = xf
	var cells: Array = data.keys()
	var helm_cell: Vector3i = Vector3i.ZERO
	var has_helm: bool = false
	for c in cells:
		if (data[c] as BlockData).type == "helm":
			helm_cell = c
			has_helm = true
			break
	if not has_helm:
		return "Поставь «Штурвал» (кресло рулевого) — без него не поплывёшь!"

	_box_shape = BoxShape3D.new()
	_box_shape.size = Vector3(0.96, 0.96, 0.96)
	_blade_shape = BoxShape3D.new()
	_blade_shape.size = Vector3(0.96, 0.96, 0.2)
	_small_shape = BoxShape3D.new()
	_small_shape.size = Vector3(0.4, 0.5, 0.4)
	_fin_shape = BoxShape3D.new()
	_fin_shape.size = Vector3(0.2, 0.96, 0.96)

	# 1. Склеиваем соседние блоки в жёсткие группы
	var parent: Dictionary = {}
	for c in cells:
		parent[c] = c
	for c in cells:
		var cc: Vector3i = c
		for d in [Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)]:
			var n: Vector3i = cc + (d as Vector3i)
			if data.has(n) and not _is_cut(data, cc, n):
				_union(parent, cc, n)

	# 2. Суставы между группами
	var jinfo: Array = []
	var vidx: int = 0
	for c in cells:
		var cc2: Vector3i = c
		var bd: BlockData = data[cc2]
		if not BlockDefs.is_joint(bd.type):
			continue
		var hc: Vector3i = _head_cell(data, cc2)
		var head_key: Vector3i
		if data.has(hc):
			head_key = hc
		else:
			head_key = Vector3i(1000000 + vidx, 0, 0)
			vidx += 1
			parent[head_key] = head_key
		jinfo.append({"cell": cc2, "head_key": head_key, "virtual": not data.has(hc)})

	# 3. Что не связано с главным телом суставами - приклеиваем к нему
	var main_root: Vector3i = _find(parent, helm_cell)
	var graph: Dictionary = {}
	for ji in jinfo:
		var a: Vector3i = _find(parent, ji["cell"])
		var b2: Vector3i = _find(parent, ji["head_key"])
		if not graph.has(a):
			graph[a] = []
		if not graph.has(b2):
			graph[b2] = []
		(graph[a] as Array).append(b2)
		(graph[b2] as Array).append(a)
	var visited: Dictionary = {main_root: true}
	var queue: Array = [main_root]
	while not queue.is_empty():
		var cur: Vector3i = queue.pop_back()
		if graph.has(cur):
			for nb in (graph[cur] as Array):
				if not visited.has(nb):
					visited[nb] = true
					queue.append(nb)
	for c in cells:
		var r: Vector3i = _find(parent, c)
		if not visited.has(r):
			_union(parent, main_root, r)
			visited[r] = true
	main_root = _find(parent, main_root)

	# 4. Тела
	var root_to_body: Dictionary = {}
	var root_blocks: Dictionary = {}
	for c in cells:
		var r2: Vector3i = _find(parent, c)
		if not root_to_body.has(r2):
			root_to_body[r2] = _new_body()
			root_blocks[r2] = []
		(root_blocks[r2] as Array).append(c)
	var active_joints: Array = []
	for ji in jinfo:
		var br: Vector3i = _find(parent, ji["cell"])
		var hr: Vector3i = _find(parent, ji["head_key"])
		if br == hr:
			continue  # петля: жёстко
		if not root_to_body.has(hr):
			root_to_body[hr] = _new_body()
			root_blocks[hr] = []
		active_joints.append({"cell": ji["cell"], "br": br, "hr": hr})

	main_body = root_to_body[main_root]

	# 5. Блоки -> формы и модели
	for r3 in root_blocks.keys():
		var body: RigidBody3D = root_to_body[r3]
		for c in (root_blocks[r3] as Array):
			var sb: SB = _make_block(c, data[c], body)
			if sb.type == "helm" and c == helm_cell:
				helm = sb
				cur_seat = sb
	# индексы тел
	for r4 in root_to_body.keys():
		var b3: RigidBody3D = root_to_body[r4]
		bodies.append(b3)
	for s in sbs:
		s.bi = bodies.find(s.body)

	# 6. Головы суставов: модель в теле-голове
	for aj in active_joints:
		var jc: Vector3i = aj["cell"]
		var jd: BlockData = data[jc]
		var hb: RigidBody3D = root_to_body[aj["hr"]]
		var bb: RigidBody3D = root_to_body[aj["br"]]
		var lp: Vector3 = BuildWorld.cell_center(jc)
		var hv: Node3D = BlockDefs.make_head_visual(jd.type, jd.display_color())
		hv.transform = Transform3D(BlockDefs.basis_for_dir(jd.dir), lp)
		hb.add_child(hv)
		# для пустой головы - крошечная форма, чтобы тело было валидным
		if (root_blocks[aj["hr"]] as Array).is_empty():
			var cs := CollisionShape3D.new()
			var sp := SphereShape3D.new()
			sp.radius = 0.12
			cs.shape = sp
			cs.position = lp
			hb.add_child(cs)
			hb.collision_layer = 0
			hb.collision_mask = 0
		var jt := JT.new()
		jt.kind = BlockDefs.get_def(jd.type)["joint"]
		jt.base = bb
		jt.head = hb
		jt.data = jd
		jt.cell = jc
		jt.lpos = lp
		jt.axis_local = BlockDefs.DIRS[jd.dir]
		var vis_base: Node3D
		for s2 in sbs:
			if s2.cell == jc:
				vis_base = s2.vis
		if vis_base != null:
			jt.coil = vis_base.get_node_or_null("Coil") as Node3D
		joints.append(jt)

	# 7. Масса / центр масс / инерция
	var tm: float = 0.0
	var cm: Vector3 = Vector3.ZERO
	for b4 in bodies:
		var list: Array = []
		for s3 in sbs:
			if s3.body == b4:
				list.append(s3)
		_finalize_body(b4, list)
	for s4 in sbs:
		tm += s4.mass
		cm += s4.lpos * s4.mass
	total_mass = maxf(tm, 0.1)
	com_local = cm / total_mass

	# 8. Исключаем столкновения между частями корабля
	for i in bodies.size():
		for j in range(i + 1, bodies.size()):
			bodies[i].add_collision_exception_with(bodies[j])

	# 9. Суставы
	for jt2 in joints:
		_create_joint(jt2)
		jt2.bi_base = bodies.find(jt2.base)
		jt2.bi_head = bodies.find(jt2.head)

	for s5 in sbs:
		match s5.type:
			"rocket":
				has_rocket = true
			"cannon":
				has_cannon = true
			"tnt", "anchor", "turbo", "grav", "chute":
				has_action = true
	for jt3 in joints:
		if (jt3.kind == "motor" or jt3.kind == "piston" or jt3.kind == "servo") and jt3.data.channel() == 2:
			has_action = true

	main_bi = bodies.find(main_body)
	initial_blocks = maxi(1, sbs.size())
	_make_water_mask()
	_rebuild_deck()
	built = true
	return ""


func _make_water_mask() -> void:
	if is_instance_valid(mask_node):
		mask_node.queue_free()
	var cells: Array[Transform3D] = []
	for s in sbs:
		if s.body == main_body and s.type != "glass":
			cells.append(Transform3D(Basis.IDENTITY, s.lpos))
	if cells.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 0.9, 0.9)
	mm.mesh = bm
	mm.instance_count = cells.size()
	for k in cells.size():
		mm.set_instance_transform(k, cells[k])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var sh := Shader.new()
	sh.code = MASK_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.render_priority = -10
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main_body.add_child(mi)
	mask_node = mi


func _rebuild_deck() -> void:
	deck.clear()
	deck_min = 1e9
	for s in sbs:
		if s.body != main_body or NONWALK.has(s.type):
			continue
		var top: float = s.lpos.y + WALK_TOP.get(s.type, 0.5) * s.data.sz.y
		var key := Vector2i(roundi(s.lpos.x), roundi(s.lpos.z))
		if not deck.has(key):
			deck[key] = []
		(deck[key] as Array).append(top)
		deck_min = minf(deck_min, top)


func integrity() -> float:
	return float(sbs.size()) / float(initial_blocks)


func _ground(x: float, z: float, y: float) -> float:
	var key := Vector2i(roundi(x), roundi(z))
	if not deck.has(key):
		return -1e9
	var best: float = -1e9
	for t in (deck[key] as Array):
		var tf: float = t
		if tf <= y + 1.05 and tf > best:
			best = tf
	return best


func _blocked(x: float, z: float, y: float) -> bool:
	var key := Vector2i(roundi(x), roundi(z))
	if not deck.has(key):
		return false
	for t in (deck[key] as Array):
		var tf: float = t
		if tf > y + 1.05 and tf - 1.0 < y + 1.6:
			return true
	return false


func _walk_step(delta: float) -> void:
	var want := Vector3.ZERO
	if swim_dir.length() > 0.12:
		var fwd := Vector3(-sin(swim_cam_yaw), 0, -cos(swim_cam_yaw))
		var right := Vector3(cos(swim_cam_yaw), 0, -sin(swim_cam_yaw))
		var wd: Vector3 = right * swim_dir.x + fwd * (-swim_dir.y)
		var loc: Vector3 = main_body.global_transform.basis.inverse() * wd
		want = Vector3(loc.x, 0, loc.z)
		if want.length() > 1.0:
			want = want.normalized()
	var spd: float = 3.0
	var nx: float = walk_pos.x + want.x * spd * delta
	if not _blocked(nx, walk_pos.z, walk_pos.y):
		walk_pos.x = nx
	var nz: float = walk_pos.z + want.z * spd * delta
	if not _blocked(walk_pos.x, nz, walk_pos.y):
		walk_pos.z = nz
	var g: float = _ground(walk_pos.x, walk_pos.z, walk_pos.y)
	if g > -1e8 and walk_pos.y <= g + 0.05 and walk_vy <= 0.0:
		walk_pos.y = lerpf(walk_pos.y, g, minf(1.0, delta * 20.0))
		walk_vy = 0.0
	else:
		walk_vy -= 18.0 * delta
		walk_pos.y += walk_vy * delta
		if g > -1e8 and walk_pos.y < g:
			walk_pos.y = g
			walk_vy = 0.0
	char_speed = want.length() * spd
	if want.length() > 0.1:
		walk_yaw = lerp_angle(walk_yaw, atan2(-want.x, -want.z), minf(1.0, delta * 10.0))
	character.transform = Transform3D(Basis(Vector3.UP, walk_yaw), walk_pos)
	if walk_pos.y < deck_min - 2.5:
		throw_off()


func _process_hits() -> void:
	if grace > 0.0:
		_pending_hits.clear()
		return
	for h in _pending_hits:
		var imp: float = h["imp"]
		if imp < 3.5:
			continue
		var body: RigidBody3D = h["body"]
		if not is_instance_valid(body):
			continue
		var pos: Vector3 = h["pos"]
		var dmg: float = (imp - 2.5) * 2.2
		var xf: Transform3D = body.global_transform
		var broken: Array[SB] = []
		for s in sbs:
			if s.body != body:
				continue
			var d: float = (xf * s.lpos).distance_to(pos)
			if d < 2.2:
				s.hp -= dmg * (1.0 - d / 2.6)
				if s.hp <= 0.0:
					broken.append(s)
		var col: Object = h["col"]
		if is_instance_valid(col) and col is Node and (col as Node).has_meta("hp"):
			var ohp: float = float((col as Node).get_meta("hp")) - dmg * 0.9 - float(broken.size()) * 15.0
			if ohp <= 0.0:
				_flash(pos)
				(col as Node).queue_free()
			else:
				(col as Node).set_meta("hp", ohp)
		for b in broken:
			_break_block(b)
	_pending_hits.clear()


func _break_block(s: SB) -> void:
	_cache_f = []
	if not sbs.has(s):
		return
	sbs.erase(s)
	var body: RigidBody3D = s.body
	var wp: Vector3 = body.global_transform * s.lpos
	var col: Color = s.data.display_color()
	if is_instance_valid(s.shape_node):
		s.shape_node.queue_free()
	if is_instance_valid(s.vis):
		s.vis.queue_free()
	for j in joints.duplicate():
		if j.cell == s.cell:
			if is_instance_valid(j.node):
				j.node.queue_free()
			joints.erase(j)
	var list: Array = []
	for o in sbs:
		if o.body == body:
			list.append(o)
	if not list.is_empty():
		_finalize_body(body, list)
	var tm: float = 0.0
	var cm: Vector3 = Vector3.ZERO
	for o2 in sbs:
		tm += o2.mass
		cm += o2.lpos * o2.mass
	total_mass = maxf(tm, 0.1)
	com_local = cm / total_mass
	_make_water_mask()
	_rebuild_deck()
	_debris(wp, col, body)


func _debris(pos: Vector3, col: Color, body: RigidBody3D) -> void:
	for i in 3:
		var rb := RigidBody3D.new()
		rb.collision_layer = 0
		rb.collision_mask = 2
		rb.mass = 0.2
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.3, 0.3, 0.3)
		cs.shape = bs
		rb.add_child(cs)
		BlockDefs._box(rb, Vector3(0.3, 0.3, 0.3), Vector3.ZERO, col)
		add_child(rb)
		rb.global_position = pos + Vector3(randf_range(-0.3, 0.3), randf_range(0.0, 0.3), randf_range(-0.3, 0.3))
		rb.linear_velocity = body.linear_velocity + Vector3(randf_range(-3, 3), randf_range(2, 5), randf_range(-3, 3))
		var t := Timer.new()
		t.wait_time = 2.5
		t.one_shot = true
		t.autostart = true
		t.timeout.connect(rb.queue_free)
		rb.add_child(t)


func _new_body() -> RigidBody3D:
	var b := ShipBody.new()
	b.hit.connect(func(pos: Vector3, imp: float, col: Object) -> void: _pending_hits.append({"pos": pos, "imp": imp, "col": col, "body": b}))
	b.collision_layer = 1
	b.collision_mask = 2
	b.can_sleep = false
	b.continuous_cd = true
	b.linear_damp = 0.03
	b.angular_damp = 0.25
	b.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	add_child(b)
	b.global_transform = spawn_xf
	return b


func _make_block(c: Vector3i, bd: BlockData, body: RigidBody3D) -> SB:
	var def: Dictionary = BlockDefs.get_def(bd.type)
	var s := SB.new()
	s.cell = c
	s.data = bd
	s.type = bd.type
	s.inert = INERT.has(bd.type)
	s.body = body
	s.lpos = BuildWorld.cell_center(c)
	s.lbasis = BlockDefs.basis_for_dir(bd.dir)
	s.fwd_local = BlockDefs.DIRS[bd.dir]
	var k3: float = bd.volume()
	s.mass = float(def["mass"]) * k3
	s.hp = HP.get(bd.type, HP_DEFAULT) * clampf(pow(k3, 1.0 / 3.0), 0.5, 2.0)
	s.vol = float(def["vol"]) * k3
	s.dragf = minf(s.vol, 1.0)
	var cs := CollisionShape3D.new()
	var shp := BoxShape3D.new()
	shp.size = BlockDefs.shape_size(bd.type, bd.dir, bd.sz)
	# Размеры в осях корпуса до поворота всего корабля.
	s.extent_size = (s.lbasis * shp.size).abs()
	cs.shape = shp
	cs.transform = Transform3D(s.lbasis, s.lpos)
	body.add_child(cs)
	s.shape_node = cs
	var v: Node3D = BlockDefs.make_visual(bd.type, bd.display_color())
	v.transform = Transform3D(Basis.from_scale(bd.sz) * s.lbasis, s.lpos)
	body.add_child(v)
	s.vis = v
	s.spin_node = v.find_child("Spin", true, false) as Node3D
	s.flame = v.find_child("Flame", true, false) as Node3D
	s.pivot = v.find_child("Pivot", true, false) as Node3D
	s.glow = v.find_child("Glow", true, false) as Node3D
	sbs.append(s)
	return s


func _finalize_body(b: RigidBody3D, list: Array) -> void:
	var m: float = 0.0
	var com: Vector3 = Vector3.ZERO
	for s in list:
		var sb: SB = s
		m += sb.mass
		com += sb.lpos * sb.mass
	if m <= 0.0:
		m = 0.15
		com = b.to_local(b.global_position)
		# голова без блоков: центр - в точке сустава (берём из первой формы)
		for ch in b.get_children():
			if ch is CollisionShape3D:
				com = (ch as CollisionShape3D).position
				break
	else:
		com /= m
	var inertia: Vector3 = Vector3.ZERO
	for s in list:
		var sb2: SB = s
		var r: Vector3 = sb2.lpos - com
		var sq: Vector3 = sb2.extent_size * sb2.extent_size
		inertia.x += sb2.mass * (r.y * r.y + r.z * r.z + (sq.y + sq.z) / 12.0)
		inertia.y += sb2.mass * (r.x * r.x + r.z * r.z + (sq.x + sq.z) / 12.0)
		inertia.z += sb2.mass * (r.x * r.x + r.y * r.y + (sq.x + sq.y) / 12.0)
	inertia = inertia.max(Vector3(0.05, 0.05, 0.05))
	b.mass = m
	b.center_of_mass = com
	b.inertia = inertia


func _create_joint(jt: JT) -> void:
	var node: Joint3D
	var fb: Basis
	if jt.kind == "motor" or jt.kind == "hinge" or jt.kind == "servo":
		node = HingeJoint3D.new()
		fb = _frame_basis(jt.axis_local, 1)
	else:
		node = SliderJoint3D.new()
		fb = _frame_basis(jt.axis_local, 0)
	add_child(node)
	node.global_transform = spawn_xf * Transform3D(fb, jt.lpos)
	node.node_a = node.get_path_to(jt.base)
	node.node_b = node.get_path_to(jt.head)
	if jt.kind == "motor" or jt.kind == "servo":
		var hj: HingeJoint3D = node as HingeJoint3D
		hj.set_param(HingeJoint3D.PARAM_MOTOR_MAX_IMPULSE, MOTOR_IMPULSE)
		hj.set_flag(HingeJoint3D.FLAG_ENABLE_MOTOR, true)
		hj.set_param(HingeJoint3D.PARAM_MOTOR_TARGET_VELOCITY, 0.0)
	elif jt.kind == "piston" or jt.kind == "spring":
		var sj: SliderJoint3D = node as SliderJoint3D
		sj.set_param(SliderJoint3D.PARAM_LINEAR_LIMIT_UPPER, 1.4 if jt.kind == "spring" else 1.25)
		sj.set_param(SliderJoint3D.PARAM_LINEAR_LIMIT_LOWER, 0.0)
		for pp in [SliderJoint3D.PARAM_LINEAR_LIMIT_RESTITUTION, SliderJoint3D.PARAM_LINEAR_ORTHOGONAL_RESTITUTION, SliderJoint3D.PARAM_ANGULAR_LIMIT_RESTITUTION, SliderJoint3D.PARAM_ANGULAR_ORTHOGONAL_RESTITUTION]:
			sj.set_param(pp, 0.0)
		sj.set_param(SliderJoint3D.PARAM_LINEAR_LIMIT_SOFTNESS, 0.15)
		sj.set_param(SliderJoint3D.PARAM_LINEAR_ORTHOGONAL_SOFTNESS, 0.15)
		sj.set_param(SliderJoint3D.PARAM_ANGULAR_LIMIT_SOFTNESS, 0.15)
		sj.set_param(SliderJoint3D.PARAM_ANGULAR_ORTHOGONAL_SOFTNESS, 0.15)
	jt.node = node


# ------------------------------------------------------------------ персонаж

func attach_character(ch: Character) -> void:
	character = ch
	if ch.get_parent() != null:
		ch.get_parent().remove_child(ch)
	cur_seat.body.add_child(ch)
	seated = true
	char_state = "seated"
	flip_timer = 0.0
	_place_character()


func _place_character() -> void:
	if character == null or cur_seat == null:
		return
	var seat_xf := Transform3D(cur_seat.lbasis, cur_seat.lpos)
	if not seated:
		walk_pos = Vector3(cur_seat.lpos.x, cur_seat.lpos.y + 0.06, cur_seat.lpos.z)
		walk_vy = 0.0
		char_speed = 0.0
		character.set_mode("ground")
		character.transform = Transform3D(Basis(Vector3.UP, walk_yaw), walk_pos)
		return
	if seated:
		character.transform = seat_xf * Transform3D(Basis.IDENTITY, Vector3(0, -0.33, 0.1))
		character.set_mode("sit")
	else:
		character.transform = seat_xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.06, 0.05))
		character.set_mode("stand_here")


## Взрыв мины и т.п.: урон блокам рядом с точкой.
func explode_at(pos: Vector3, strength: float) -> void:
	if main_body == null:
		return
	var best: RigidBody3D = main_body
	var bd: float = 1e9
	for b in bodies:
		var d: float = b.global_position.distance_to(pos)
		if d < bd:
			bd = d
			best = b
	_pending_hits.append({"pos": pos, "imp": strength, "col": null, "body": best})
	_flash(pos)


func _ctl() -> bool:
	return seated and cur_seat == helm


func jump() -> void:
	if character == null:
		return
	if char_state == "seated":
		stand_up()
	elif char_state == "standing":
		var g: float = _ground(walk_pos.x, walk_pos.z, walk_pos.y)
		if g > -1e8 and walk_pos.y <= g + 0.12 and absf(walk_vy) < 0.5:
			walk_vy = 6.2
	elif char_state == "swim":
		var wh2: float = Water.height(swim_pos.x, swim_pos.z) - 0.5
		if swim_pos.y <= wh2 + 0.25 and swim_vel.y < 1.0:
			swim_vel.y = 6.5
			swim_pos.y += 0.1


## Встать с сиденья (прыжок): подпрыгиваем над ним.
func stand_up() -> void:
	if char_state != "seated" or character == null:
		return
	var sw: Vector3 = cur_seat.body.global_transform * cur_seat.lpos
	var lp: Vector3 = main_body.global_transform.affine_inverse() * sw
	if character.get_parent() != null:
		character.get_parent().remove_child(character)
	main_body.add_child(character)
	walk_pos = Vector3(lp.x, lp.y + 0.25, lp.z)
	walk_vy = 5.0
	char_speed = 0.0
	seated = false
	char_state = "standing"
	sit_cd = 0.9
	character.set_mode("ground")
	character.transform = Transform3D(Basis(Vector3.UP, walk_yaw), walk_pos)


func _sit_on(s: SB) -> void:
	cur_seat = s
	if character.get_parent() != null:
		character.get_parent().remove_child(character)
	s.body.add_child(character)
	char_state = "seated"
	seated = true
	flip_timer = 0.0
	swim_time = 0.0
	_place_character()


## Залез на палубу из воды.
func _climb() -> void:
	var lp: Vector3 = main_body.global_transform.affine_inverse() * swim_pos
	var best_k := Vector2i.ZERO
	var best_d: float = 1e9
	for k in deck.keys():
		var d: float = Vector2(float(k.x) - lp.x, float(k.y) - lp.z).length()
		if d < best_d:
			best_d = d
			best_k = k
	if best_d > 3.0:
		return
	var top: float = -1e9
	for t in (deck[best_k] as Array):
		top = maxf(top, float(t))
	if character.get_parent() != null:
		character.get_parent().remove_child(character)
	main_body.add_child(character)
	walk_pos = Vector3(float(best_k.x), top + 0.1, float(best_k.y))
	walk_vy = 3.0
	char_speed = 0.0
	char_state = "standing"
	seated = false
	swim_time = 0.0
	sit_cd = 0.5
	character.set_mode("ground")
	character.transform = Transform3D(Basis(Vector3.UP, walk_yaw), walk_pos)


func _seat_touch(cpos: Vector3, airborne: bool) -> void:
	if sit_cd > 0.0 or not airborne:
		return
	for s in sbs:
		if s.type != "seat" and s.type != "helm":
			continue
		var sw: Vector3 = s.body.global_transform * s.lpos
		if Vector2(cpos.x - sw.x, cpos.z - sw.z).length() < 0.8 and cpos.y + 0.7 > sw.y - 0.2 and cpos.y < sw.y + 1.1:
			_sit_on(s)
			return


func _auto_climb(delta: float) -> void:
	if climb_cd > 0.0:
		climb_cd -= delta
		climb_t = 0.0
		return
	if swim_pos.y > Water.height(swim_pos.x, swim_pos.z) + 0.2:
		return
	var near: bool = false
	for s in sbs:
		if s.body != main_body or NONWALK.has(s.type):
			continue
		var w: Vector3 = main_body.global_transform * s.lpos
		if Vector2(swim_pos.x - w.x, swim_pos.z - w.z).length() < 1.35 and absf(w.y - swim_pos.y) < 1.8:
			near = true
			break
	if near:
		climb_t += delta
		if climb_t > 0.3:
			climb_t = 0.0
			_climb()
	else:
		climb_t = 0.0


func set_seated(v: bool) -> void:
	if v:
		if char_state == "standing":
			_sit_on(cur_seat)
	else:
		stand_up()


func board() -> void:
	if char_state != "swim" or character == null:
		return
	_sit_on(cur_seat)


func throw_off() -> void:
	if character == null or char_state == "swim":
		return
	var gp: Vector3 = character.global_position
	var hb: RigidBody3D = cur_seat.body
	var v: Vector3 = hb.linear_velocity + hb.angular_velocity.cross(gp - hb.global_position)
	character.get_parent().remove_child(character)
	add_child(character)
	character.global_position = gp
	character.rotation = Vector3.ZERO
	swim_pos = gp
	swim_time = 0.0
	char_speed = 0.0
	swim_vel = v * 0.8 + Vector3(0, 3.5, 0)
	char_state = "swim"
	seated = false
	climb_cd = 1.6
	sit_cd = 1.5
	character.set_mode("swim")


func _swim_step(delta: float) -> void:
	var wh: float = Water.height(swim_pos.x, swim_pos.z) - 0.5
	var cur: Vector3 = Vector3.ZERO
	if current_fn.is_valid():
		cur = current_fn.call(swim_pos)
	var fwd := Vector3(-sin(swim_cam_yaw), 0, -cos(swim_cam_yaw))
	var right := Vector3(cos(swim_cam_yaw), 0, -sin(swim_cam_yaw))
	var want: Vector3 = right * swim_dir.x + fwd * (-swim_dir.y)
	if swim_pos.y > wh + 0.05:
		swim_vel.y -= 9.8 * delta
	else:
		swim_vel.y = 0.0
		swim_pos.y = lerpf(swim_pos.y, wh, minf(1.0, delta * 8.0))
		var hv: Vector3 = Vector3(swim_vel.x, 0, swim_vel.z).lerp(cur + want * 3.2, minf(1.0, delta * 1.6))
		swim_vel.x = hv.x
		swim_vel.z = hv.z
	swim_pos += swim_vel * delta
	swim_pos.x = clampf(swim_pos.x, -bounds_half_w, bounds_half_w)
	character.global_position = swim_pos
	if Vector2(swim_vel.x, swim_vel.z).length() > 0.3:
		character.rotation.y = lerp_angle(character.rotation.y, atan2(-swim_vel.x, -swim_vel.z), minf(1.0, delta * 5.0))


func _char_step(delta: float) -> void:
	if character == null or cur_seat == null:
		return
	var up_y: float = main_body.global_transform.basis.y.y
	character.visible = true
	sit_cd = maxf(0.0, sit_cd - delta)
	if char_state != "swim":
		var cp: Vector3 = character.global_position
		if not (is_finite(cp.x) and is_finite(cp.y) and is_finite(cp.z)):
			_place_character()
		elif cp.y < Water.height(cp.x, cp.z) - 1.1:
			# персонаж оказался глубоко под водой (корабль утонул) - выбрасываем наружу
			throw_off()
			swim_pos.y = Water.height(cp.x, cp.z) - 0.5
	match char_state:
		"swim":
			_swim_step(delta)
			if up_y > 0.5:
				var wh3: float = Water.height(swim_pos.x, swim_pos.z) - 0.5
				_seat_touch(swim_pos, swim_pos.y > wh3 + 0.25)
				if char_state == "swim":
					_auto_climb(delta)
			swim_time += delta
			if swim_time > 25.0:
				swim_time = 0.0
				drowned.emit()
		"standing":
			_walk_step(delta)
			if char_state == "standing" and up_y > 0.5:
				var gg: float = _ground(walk_pos.x, walk_pos.z, walk_pos.y)
				_seat_touch(character.global_position, gg < -1e8 or walk_pos.y > gg + 0.2 or absf(walk_vy) > 0.5)
			if up_y < 0.72:
				throw_off()
		"seated":
			if up_y < 0.12:
				flip_timer += delta
				if flip_timer > 0.5:
					throw_off()
			else:
				flip_timer = 0.0


func _flash(pos: Vector3) -> void:
	var m: MeshInstance3D = BlockDefs._sph(self, 0.6, Vector3.ZERO, Color(1.0, 0.6, 0.15), 0.0, 0.5, 3.0, 10)
	m.global_position = pos
	var tw: Tween = create_tween()
	tw.tween_property(m, "scale", Vector3(5, 5, 5), 0.3)
	tw.tween_callback(m.queue_free)


func cheer() -> void:
	if char_state == "swim":
		board()
	if character != null:
		character.set_mode("cheer")
		if not seated:
			seated = true
			var seat_xf := Transform3D(cur_seat.lbasis, cur_seat.lpos)
			character.transform = seat_xf * Transform3D(Basis.IDENTITY, Vector3(0, -0.33, 0.1))
			character.set_mode("cheer")


# ------------------------------------------------------------------ информация

func speed() -> float:
	if main_body == null:
		return 0.0
	return main_body.linear_velocity.length()


func center() -> Vector3:
	if main_body == null:
		return Vector3.ZERO
	return main_body.global_transform * main_body.center_of_mass


func heading_yaw() -> float:
	var f: Vector3 = main_body.global_transform.basis * helm.fwd_local
	return atan2(-f.x, -f.z)


func _channel_value(bd: BlockData) -> float:
	var v: float = 0.0
	match bd.channel():
		0:
			v = throttle
		1:
			v = steer
		2:
			v = 1.0 if action else 0.0
	if bd.inverted():
		v = -v
	return v


# ------------------------------------------------------------------ физика

func _physics_process(delta: float) -> void:
	if not built:
		return
	_frame += 1
	if grace > 0.0:
		grace -= delta
	_process_hits()
	_char_step(delta)
	# Большие корабли: силы считаем через тик (30 Гц), иначе телефон не тянет
	_tick_n += 1
	_pending_dt += delta
	if sbs.size() > 450 and _tick_n % 2 == 0 and _cache_f.size() == bodies.size():
		for ci in bodies.size():
			bodies[ci].apply_central_force(_cache_f[ci])
			bodies[ci].apply_torque(_cache_t[ci])
		return
	delta = _pending_dt
	_pending_dt = 0.0
	var to_break: Array[SB] = []
	var thr: float = throttle if (controls_enabled and _ctl()) else 0.0
	var str_: float = steer if (controls_enabled and _ctl()) else 0.0
	var boost_on: bool = boost and controls_enabled and _ctl()
	var fire_on: bool = fire and controls_enabled and _ctl()
	var act_on: bool = action and controls_enabled and _ctl()

	var n: int = bodies.size()
	var xfs: Array[Transform3D] = []
	var coms: Array[Vector3] = []
	var forces: Array[Vector3] = []
	var torques: Array[Vector3] = []
	for b in bodies:
		var x: Transform3D = b.global_transform
		xfs.append(x)
		coms.append(x * b.center_of_mass)
		forces.append(Vector3.ZERO)
		torques.append(Vector3.ZERO)

	var has_current: bool = current_fn.is_valid()
	var magnets: Array[Vector3] = []
	var vertical_axes: Array[Vector3] = []
	var body_curs: Array[Vector3] = []
	for bi0 in n:
		vertical_axes.append((xfs[bi0].basis.transposed() * Vector3.UP).abs())
		body_curs.append(current_fn.call(coms[bi0]) if has_current else Vector3.ZERO)

	for s in sbs:
		var bi: int = s.bi
		var xf: Transform3D = xfs[bi]
		var body: RigidBody3D = s.body
		var wp: Vector3 = xf * s.lpos
		var height: float = maxf(0.01, vertical_axes[bi].dot(s.extent_size))
		if s.inert and wp.y - height * 0.5 > 2.7:
			s.sub = 0.0
			continue
		var rel: Vector3 = wp - coms[bi]
		var wv: Vector3 = body.linear_velocity + body.angular_velocity.cross(rel)
		var cur: Vector3 = Vector3.ZERO
		if has_current:
			cur = body_curs[bi] if s.inert else current_fn.call(wp)
		var vr: Vector3 = wv - cur
		var depth: float = Water.height(wp.x, wp.z) - wp.y
		var sub: float = clampf(depth / height + 0.5, 0.0, 1.0)
		s.sub = sub
		if sub >= 1.0 and depth > 2.2 and s.hp < 9000.0:
			s.hp -= 7.0 * delta
			if s.hp <= 0.0:
				to_break.append(s)
		var f: Vector3 = Vector3.ZERO
		if sub > 0.0:
			f += Vector3.UP * (G * s.vol * sub)
			var sp: float = vr.length()
			f -= vr * ((DRAG_LIN + DRAG_QUAD * sp) * sub * s.dragf)
		else:
			f -= wv * (0.04 * s.dragf)

		var bas: Basis = xf.basis * s.lbasis
		match s.type:
			"engine", "outboard":
				var side: float = clampf(-(s.lpos.x - com_local.x) / 1.5, -1.0, 1.0)
				var u: float = thr + str_ * 0.7 * side
				if s.type == "outboard":
					u = thr + str_ * 0.25 * side
				u = clampf(u, -0.6, 1.0)
				var dirw: Vector3 = bas * Vector3(0, 0, -1)
				if s.type == "outboard":
					var phi: float = str_ * 0.55
					dirw = Basis(bas * Vector3.UP, phi) * dirw
					if s.pivot != null:
						s.pivot.rotation.y = lerpf(s.pivot.rotation.y, phi, minf(1.0, delta * 10.0))
				var th: float = ENGINE_THRUST if s.type == "engine" else OUTBOARD_THRUST
				f += dirw * (th * u * (0.35 + 0.65 * clampf(sub * 1.4, 0.0, 1.0)))
				var target_spin: float = u * 30.0 * clampf(sub * 2.0, 0.25, 1.0)
				s.spin = lerpf(s.spin, target_spin, minf(1.0, delta * 6.0))
				if s.spin_node != null:
					s.spin_node.rotate_object_local(Vector3(0, 0, 1), s.spin * delta)
			"rocket":
				var on: bool = boost_on and s.fuel > 0.0
				if on:
					s.fuel -= delta
					f += (bas * Vector3(0, 0, -1)) * ROCKET_THRUST
				if s.flame != null:
					s.flame.visible = on
					if on:
						s.flame.scale = Vector3(1, 1, randf_range(0.7, 1.2))
			"balloon":
				f += Vector3.UP * BALLOON_LIFT
				f -= wv * 0.25
			"blade":
				if sub > 0.0:
					var nrm: Vector3 = bas * Vector3(0, 0, 1)
					f -= nrm * (vr.dot(nrm) * BLADE_K * sub)
			"rudder":
				var phi2: float = str_ * 0.55
				var nrm2: Vector3 = Basis(bas * Vector3.UP, phi2) * (bas * Vector3(1, 0, 0))
				if s.pivot != null:
					s.pivot.rotation.y = lerpf(s.pivot.rotation.y, phi2, minf(1.0, delta * 10.0))
				if sub > 0.0:
					f -= nrm2 * (vr.dot(nrm2) * RUDDER_K * sub)
			"cannon":
				s.cooldown -= delta
				if fire_on and s.cooldown <= 0.0:
					s.cooldown = 0.8
					var dirc: Vector3 = bas * Vector3(0, 0, -1)
					_fire_ball(wp + dirc * 0.9, wv + dirc * CANNON_SPEED)
					body.apply_impulse(-dirc * 7.5, wp - xf.origin)
			"magnet":
				magnets.append(wp)
			"jet":
				var jon: bool = thr > 0.05
				if jon:
					f += (bas * Vector3(0, 0, -1)) * (JET_THRUST * thr)
				if s.flame != null:
					s.flame.visible = jon
					if jon:
						s.flame.scale = Vector3(1, 1, randf_range(0.7, 1.2))
				if s.spin_node != null:
					s.spin_node.rotate_object_local(Vector3(0, 0, 1), (30.0 if jon else 4.0) * delta)
			"anchor":
				if act_on:
					f -= wv * 7.0
			"prop":
				var sideP: float = clampf(-(s.lpos.x - com_local.x) / 1.5, -1.0, 1.0)
				var uP: float = clampf(thr + str_ * 0.5 * sideP, -0.6, 1.0)
				f += (bas * Vector3(0, 0, -1)) * (PROP_THRUST * uP * (0.7 + 0.3 * clampf(sub * 1.4, 0.0, 1.0)))
				s.spin = lerpf(s.spin, uP * 40.0, minf(1.0, delta * 6.0))
				if s.spin_node != null:
					s.spin_node.rotate_object_local(Vector3(0, 0, 1), s.spin * delta)
			"turbo":
				s.cooldown -= delta
				if act_on and s.cooldown <= 0.0:
					s.cooldown = 1.8
					s.fuel = 0.45
				var tb: bool = s.fuel > 0.0 and s.fuel <= 0.45
				if tb:
					s.fuel -= delta
					f += (bas * Vector3(0, 0, -1)) * TURBO_THRUST
				if s.flame != null:
					s.flame.visible = tb
					if tb:
						s.flame.scale = Vector3(1, 1, randf_range(0.7, 1.2))
			"gyro":
				var errg: Vector3 = xf.basis.y.cross(Vector3.UP)
				torques[bi] += (errg * 9.0 - body.angular_velocity * 1.6) * minf(body.mass, 30.0) * 0.7
				if s.spin_node != null:
					s.spin_node.rotate_object_local(Vector3(0, 0, 1), 12.0 * delta)
			"grav":
				if act_on:
					f += Vector3.UP * 30.0 - Vector3(0, wv.y * 2.0, 0)
				if s.glow != null:
					s.glow.visible = act_on
			"chute":
				if act_on:
					f -= Vector3(wv.x * 0.8, wv.y * (10.0 if wv.y < 0.0 else 1.0), wv.z * 0.8)
			"tnt":
				if act_on and s.fuel > 0.0:
					s.fuel = 0.0
					var boom: Vector3 = (bas * Vector3(0, 0, -1)) * 38.0 + Vector3.UP * 14.0
					body.apply_impulse(boom, wp - xf.origin)
					s.vis.visible = false
					_flash(wp)

		forces[bi] += f
		torques[bi] += rel.cross(f)

	for tb in to_break:
		_break_block(tb)
	# Помощь в рулении: держит курс и охотно поворачивает
	if controls_enabled and _ctl() and main_body.global_transform.basis.y.y > 0.5:
		var spd_f: float = 0.4 + 0.6 * clampf(speed() / 3.0, 0.0, 1.0)
		var tq: float = (-str_ * 2.4 - main_body.angular_velocity.y * 2.0) * main_body.inertia.y * spd_f
		torques[main_bi] += Vector3(0, tq, 0)
	# Магниты: притягивают железные ящики
	if not magnets.is_empty():
		_magnet_step(magnets, delta, forces, torques, coms)
	for s2 in sbs:
		if s2.glow != null:
			s2.glow.visible = not magnets.is_empty()

	# Суставы
	for j in joints:
		var jwp: Vector3 = xfs[j.bi_base] * j.lpos
		match j.kind:
			"motor":
				var hj: HingeJoint3D = j.node as HingeJoint3D
				var v: float = _channel_value(j.data) if (controls_enabled and _ctl()) else 0.0
				if j.data.channel() == 0 or absf(v) > 0.05:
					hj.set_flag(HingeJoint3D.FLAG_ENABLE_MOTOR, true)
					hj.set_param(HingeJoint3D.PARAM_MOTOR_TARGET_VELOCITY, v * MOTOR_SPEED)
				else:
					hj.set_flag(HingeJoint3D.FLAG_ENABLE_MOTOR, false)
			"servo":
				var hs: HingeJoint3D = j.node as HingeJoint3D
				var qrel := Quaternion((xfs[j.bi_base].basis.inverse() * xfs[j.bi_head].basis).orthonormalized())
				var angs: float = 2.0 * atan2(Vector3(qrel.x, qrel.y, qrel.z).dot(j.axis_local), qrel.w)
				if angs > PI:
					angs -= TAU
				elif angs < -PI:
					angs += TAU
				var vs: float = _channel_value(j.data) if (controls_enabled and _ctl()) else 0.0
				var tgt: float = vs * 0.9
				hs.set_flag(HingeJoint3D.FLAG_ENABLE_MOTOR, true)
				hs.set_param(HingeJoint3D.PARAM_MOTOR_MAX_IMPULSE, 12.0)
				hs.set_param(HingeJoint3D.PARAM_MOTOR_TARGET_VELOCITY, -clampf(10.0 * (tgt - angs), -8.0, 8.0))
				j.pos = angs
			"piston", "spring":
				var axis_w: Vector3 = xfs[j.bi_base].basis * j.axis_local
				var pos: float = (xfs[j.bi_head].origin - xfs[j.bi_base].origin).dot(axis_w)
				var vrel: float = (j.head.linear_velocity - j.base.linear_velocity).dot(axis_w)
				j.pos = pos
				var fa: float = 0.0
				if j.kind == "piston":
					var v2: float = _channel_value(j.data) if (controls_enabled and _ctl()) else 0.0
					var target: float = 1.0 if v2 > 0.3 else 0.0
					fa = clampf(PISTON_KP * (target - pos) - PISTON_KD * vrel, -PISTON_MAX, PISTON_MAX)
				else:
					var mh: float = maxf(j.head.mass, 0.2)
					var mb2: float = maxf(j.base.mass, 0.2)
					var meff: float = mh * mb2 / (mh + mb2)
					fa = clampf(meff * (46.0 * (SPRING_REST - pos) - 6.5 * vrel), -90.0 * meff, 90.0 * meff)
				var fv: Vector3 = axis_w * fa
				forces[j.bi_head] += fv
				torques[j.bi_head] += (jwp - coms[j.bi_head]).cross(fv)
				forces[j.bi_base] -= fv
				torques[j.bi_base] -= (jwp - coms[j.bi_base]).cross(fv)
				if j.coil != null:
					j.coil.scale.z = clampf((0.89 + pos) / 0.89, 0.3, 3.5)

	# Массивы создаются заново на каждом расчёте. После разрушения силы устарели.
	if sbs.size() > 450 and to_break.is_empty():
		_cache_f = forces
		_cache_t = torques
	for i in n:
		bodies[i].apply_central_force(forces[i])
		bodies[i].apply_torque(torques[i])

	rocket_fuel_ratio = 0.0
	var rc: int = 0
	for s3 in sbs:
		if s3.type == "rocket":
			rocket_fuel_ratio += clampf(s3.fuel / ROCKET_FUEL, 0.0, 1.0)
			rc += 1
	if rc > 0:
		rocket_fuel_ratio /= float(rc)


func _magnet_step(magnets: Array[Vector3], delta: float, forces: Array[Vector3], torques: Array[Vector3], coms: Array[Vector3]) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	if _frame % 3 == 0:
		for coin in tree.get_nodes_in_group("coin"):
			var cn: Node3D = coin as Node3D
			if cn == null:
				continue
			var best: Vector3 = Vector3.ZERO
			var bd: float = MAGNET_RANGE
			for m in magnets:
				var d: float = cn.global_position.distance_to(m)
				if d < bd:
					bd = d
					best = m
			if bd < MAGNET_RANGE:
				cn.global_position = cn.global_position.move_toward(best, 22.0 * delta * 3.0)
	for crate in tree.get_nodes_in_group("iron"):
		var rb: RigidBody3D = crate as RigidBody3D
		if rb == null:
			continue
		for m2 in magnets:
			var dv: Vector3 = m2 - rb.global_position
			var dist: float = dv.length()
			if dist < MAGNET_RANGE and dist > 0.5:
				var pull: Vector3 = dv.normalized() * (90.0 / maxf(dist, 1.5))
				rb.apply_central_force(pull)
				forces[bodies.find(main_body)] -= pull * 0.5


func _fire_ball(pos: Vector3, vel: Vector3) -> void:
	var ball := RigidBody3D.new()
	ball.collision_layer = 4
	ball.collision_mask = 2
	ball.mass = 0.8
	ball.add_to_group("ball")
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.22
	cs.shape = sp
	ball.add_child(cs)
	BlockDefs._sph(ball, 0.22, Vector3.ZERO, Color(0.1, 0.1, 0.12), 0.7, 0.35)
	add_child(ball)
	ball.global_position = pos
	ball.linear_velocity = vel
	var t := Timer.new()
	t.wait_time = 6.0
	t.one_shot = true
	t.autostart = true
	t.timeout.connect(ball.queue_free)
	ball.add_child(t)
	ball_fired.emit()
