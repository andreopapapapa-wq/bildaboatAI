class_name BuildWorld
extends Node3D
## Остров-верфь: платформа с сеткой, на ней строится корабль из блоков.
## Клетка (x, y, z) -> центр блока в мире (x, y + 0.5, z). Перед корабля = -Z.

signal changed

const MIN_X := -20
const MAX_X := 20
const MIN_Z := -20
const MAX_Z := 20
const MAX_Y := 30
const MAX_BLOCKS := 2500
const SZ_STEP := 0.25
const SZ_MIN := 0.25
const SZ_MAX := 4.0
const LAYER_BUILD := 8

var blocks: Dictionary = {}  # Vector3i -> BlockData
var nodes: Dictionary = {}   # Vector3i -> StaticBody3D
var undo_stack: Array = []

var _shape: BoxShape3D


func _ready() -> void:
	_shape = BoxShape3D.new()
	_shape.size = Vector3(1, 1, 1)
	_build_island()


static func cell_center(c: Vector3i) -> Vector3:
	return Vector3(c.x, c.y + 0.5, c.z)


static func in_bounds(c: Vector3i) -> bool:
	return c.x >= MIN_X and c.x <= MAX_X and c.z >= MIN_Z and c.z <= MAX_Z and c.y >= 0 and c.y <= MAX_Y


# ------------------------------------------------------------ окружение

func _build_island() -> void:
	# Остров
	var island := StaticBody3D.new()
	island.name = "Island"
	island.collision_layer = 1
	island.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 44.0
	cyl.height = 1.4
	cs.shape = cyl
	cs.position = Vector3(0, -0.75, 0)
	island.add_child(cs)
	add_child(island)
	var m1: MeshInstance3D = BlockDefs._cyl(island, 44.0, 45.0, 1.4, Vector3(0, -0.75, 0), Color(0.95, 0.82, 0.5), Vector3.ZERO, 0.0, 0.95, 0.0, 40)
	var m2: MeshInstance3D = BlockDefs._cyl(island, 43.0, 43.0, 0.05, Vector3(0, -0.03, 0), Color(0.27, 0.6, 0.2), Vector3.ZERO, 0.0, 0.95, 0.0, 40)
	var m3: MeshInstance3D = BlockDefs._cyl(island, 30.0, 30.0, 0.06, Vector3(0, -0.02, 0), Color(0.95, 0.82, 0.5), Vector3.ZERO, 0.0, 0.95, 0.0, 40)
	for pr in [[m1, 11, 0.35], [m2, 12, 0.5], [m3, 13, 0.3]]:
		var gm := StandardMaterial3D.new()
		var base: StandardMaterial3D = (pr[0] as MeshInstance3D).material_override
		gm.albedo_color = base.albedo_color
		gm.albedo_texture = BlockDefs.noise_texture(pr[1], pr[2])
		gm.uv1_triplanar = true
		gm.uv1_scale = Vector3(0.35, 0.35, 0.35)
		gm.roughness = 0.95
		gm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		(pr[0] as MeshInstance3D).material_override = gm

	# Платформа-сетка
	var plate := StaticBody3D.new()
	plate.name = "Plate"
	plate.collision_layer = 1 | LAYER_BUILD
	plate.collision_mask = 0
	var pcs := CollisionShape3D.new()
	var pbox := BoxShape3D.new()
	var pw: float = float(MAX_X - MIN_X + 1) + 0.4
	var pl: float = float(MAX_Z - MIN_Z + 1) + 0.4
	pbox.size = Vector3(pw, 0.3, pl)
	pcs.shape = pbox
	pcs.position = Vector3(0, -0.15, 0)
	plate.add_child(pcs)
	var pm := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = pbox.size
	pm.mesh = bm
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = _grid_texture()
	sm.uv1_triplanar = true
	sm.uv1_scale = Vector3(1, 1, 1)
	sm.uv1_offset = Vector3(0.5, 0.5, 0.5)
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sm.roughness = 0.9
	pm.material_override = sm
	pm.position = Vector3(0, -0.15, 0)
	plate.add_child(pm)
	add_child(plate)

	# Пальмы и камни
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 22:
		var ang: float = rng.randf() * TAU
		var rad: float = rng.randf_range(32.0, 41.0)
		var p := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		_palm(p, rng)
	for i in 16:
		var ang2: float = rng.randf() * TAU
		var rad2: float = rng.randf_range(31.0, 42.0)
		var r: float = rng.randf_range(0.5, 1.1)
		BlockDefs._sph(self, r, Vector3(cos(ang2) * rad2, r * 0.3, sin(ang2) * rad2), Color(0.55, 0.55, 0.6), 0.0, 0.9, 0.0, 7)

	# Указатель "вперёд" на платформе
	var arrow := Node3D.new()
	arrow.position = Vector3(0, 0.02, MIN_Z - 1.3)
	add_child(arrow)
	BlockDefs._box(arrow, Vector3(1.0, 0.05, 1.6), Vector3(0, 0, 0.8), Color(1.0, 0.8, 0.2))
	BlockDefs._cyl(arrow, 0.0, 1.2, 1.0, Vector3(0, 0, -0.6), Color(1.0, 0.8, 0.2), Vector3(-90, 0, 0), 0.0, 0.8, 0.0, 3)
	arrow.get_child(1).scale = Vector3(1.0, 1.0, 0.05)


func _palm(p: Vector3, rng: RandomNumberGenerator) -> void:
	var h: float = rng.randf_range(3.5, 5.5)
	var tilt: float = rng.randf_range(-12, 12)
	var root := Node3D.new()
	root.position = p
	root.rotation_degrees = Vector3(tilt, rng.randf() * 360.0, 0)
	add_child(root)
	BlockDefs._cyl(root, 0.15, 0.28, h, Vector3(0, h * 0.5, 0), Color(0.55, 0.38, 0.22), Vector3.ZERO, 0.0, 0.9, 0.0, 7)
	for i in 6:
		var a: float = float(i) / 6.0 * TAU
		var leaf := BlockDefs._box(root, Vector3(0.35, 0.06, 2.0), Vector3(sin(a) * 0.9, h + 0.1, cos(a) * 0.9), Color(0.2, 0.62, 0.25))
		leaf.rotation = Vector3(deg_to_rad(-25), a, 0)
		leaf.position = Vector3(sin(a) * 0.9, h, cos(a) * 0.9)


func _grid_texture() -> ImageTexture:
	var img := Image.create(64, 64, true, Image.FORMAT_RGBA8)
	var base := Color(0.78, 0.62, 0.42)
	var alt := Color(0.74, 0.58, 0.38)
	for y in 64:
		for x in 64:
			var c: Color = base if ((x / 32) + (y / 32)) % 2 == 0 else alt
			if x < 2 or y < 2:
				c = Color(0.35, 0.22, 0.12)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ------------------------------------------------------------ блоки

func block_count() -> int:
	return blocks.size()


func can_place(c: Vector3i) -> bool:
	return in_bounds(c) and not blocks.has(c) and blocks.size() < MAX_BLOCKS


func place(c: Vector3i, type: String, col: Color, dir: int, record: bool = true) -> bool:
	if not can_place(c):
		return false
	var d: int = dir if (BlockDefs.get_def(type)["dir"] as bool) else 0
	var data := BlockData.new(type, col, d, 0)
	if record:
		_push_undo(c, null)
	blocks[c] = data
	_make_node(c, data, true)
	changed.emit()
	return true


func remove(c: Vector3i, record: bool = true) -> bool:
	if not blocks.has(c):
		return false
	if record:
		_push_undo(c, (blocks[c] as BlockData).clone())
	blocks.erase(c)
	if nodes.has(c):
		(nodes[c] as Node).queue_free()
		nodes.erase(c)
	changed.emit()
	return true


func rotate_block(c: Vector3i) -> bool:
	if not blocks.has(c):
		return false
	var b: BlockData = blocks[c]
	if not (BlockDefs.get_def(b.type)["dir"] as bool):
		return false
	_push_undo(c, b.clone())
	b.dir = (b.dir + 1) % 6
	_rebuild_node(c)
	changed.emit()
	return true


func paint_block(c: Vector3i, col: Color) -> bool:
	if not blocks.has(c):
		return false
	var b: BlockData = blocks[c]
	if b.color == col:
		return false
	_push_undo(c, b.clone())
	b.color = col
	_rebuild_node(c)
	changed.emit()
	return true


func cycle_mode(c: Vector3i) -> int:
	if not blocks.has(c):
		return -1
	var b: BlockData = blocks[c]
	var j: String = BlockDefs.get_def(b.type)["joint"]
	if j != "motor" and j != "piston" and j != "servo":
		return -1
	_push_undo(c, b.clone())
	b.mode = (b.mode + 1) % 6
	changed.emit()
	return b.mode


func resize_block(c: Vector3i, axis: int, step: float) -> Vector3:
	if not blocks.has(c):
		return Vector3(-1, -1, -1)
	var b: BlockData = blocks[c]
	if BlockDefs.get_def(b.type)["joint"] != "":
		return Vector3(-1, -1, -1)
	_push_undo(c, b.clone())
	var v: Vector3 = b.sz
	v[axis] = clampf(snappedf(v[axis] + step, SZ_STEP), SZ_MIN, SZ_MAX)
	b.sz = v
	_rebuild_node(c)
	changed.emit()
	return v


func reset_size(c: Vector3i) -> void:
	if blocks.has(c):
		var b: BlockData = blocks[c]
		_push_undo(c, b.clone())
		b.sz = Vector3.ONE
		_rebuild_node(c)
		changed.emit()


func clear_all() -> void:
	for c in nodes.keys():
		(nodes[c] as Node).queue_free()
	nodes.clear()
	blocks.clear()
	undo_stack.clear()
	changed.emit()


func undo() -> bool:
	if undo_stack.is_empty():
		return false
	var e: Dictionary = undo_stack.pop_back()
	var c: Vector3i = e["cell"]
	var old: Variant = e["old"]
	if blocks.has(c):
		blocks.erase(c)
		if nodes.has(c):
			(nodes[c] as Node).queue_free()
			nodes.erase(c)
	if old != null:
		var b: BlockData = old
		blocks[c] = b
		_make_node(c, b, false)
	changed.emit()
	return true


func _push_undo(c: Vector3i, old: Variant) -> void:
	undo_stack.append({"cell": c, "old": old})
	if undo_stack.size() > 120:
		undo_stack.pop_front()


func _make_node(c: Vector3i, data: BlockData, pop: bool) -> void:
	var body := StaticBody3D.new()
	body.name = "B_%d_%d_%d" % [c.x, c.y, c.z]
	body.position = cell_center(c)
	body.collision_layer = 1 | LAYER_BUILD
	body.collision_mask = 0
	body.set_meta("cell", c)
	var cs := CollisionShape3D.new()
	var bsh := BoxShape3D.new()
	bsh.size = BlockDefs.shape_size(data.type, data.dir, data.sz)
	if data.type == "flag" or data.type == "balloon":
		bsh.size = Vector3(0.98, 0.98, 0.98) * data.sz
	cs.shape = bsh
	cs.basis = BlockDefs.basis_for_dir(data.dir)
	body.add_child(cs)
	var vis := Node3D.new()
	vis.name = "Vis"
	vis.basis = BlockDefs.basis_for_dir(data.dir)
	var base_scale: Vector3 = Vector3.ONE
	var szv: Vector3 = data.sz
	vis.basis = Basis.from_scale(szv) * BlockDefs.basis_for_dir(data.dir)
	body.add_child(vis)
	var col: Color = data.display_color()
	vis.add_child(BlockDefs.make_visual(data.type, col))
	if BlockDefs.is_joint(data.type):
		var h: Node3D = BlockDefs.make_head_visual(data.type, col)
		h.name = "Head"
		vis.add_child(h)
	add_child(body)
	nodes[c] = body
	if pop:
		var full_b: Basis = vis.basis
		vis.basis = full_b.scaled(Vector3(0.4, 0.4, 0.4))
		var tw: Tween = create_tween()
		tw.tween_property(vis, "basis", full_b, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _rebuild_node(c: Vector3i) -> void:
	if nodes.has(c):
		(nodes[c] as Node).queue_free()
		nodes.erase(c)
	_make_node(c, blocks[c], true)


# ------------------------------------------------------------ выбор лучом

## Возвращает {} или {"hit": true, "cell": Vector3i|null, "place": Vector3i}
func pick(camera: Camera3D, screen_pos: Vector2, max_dist: float = 60.0) -> Dictionary:
	var from: Vector3 = camera.project_ray_origin(screen_pos)
	var to: Vector3 = from + camera.project_ray_normal(screen_pos) * max_dist
	var q := PhysicsRayQueryParameters3D.create(from, to, LAYER_BUILD)
	var res: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if res.is_empty():
		return {}
	var collider: Object = res["collider"]
	var n: Vector3 = res["normal"]
	var p: Vector3 = res["position"]
	if collider is Node and (collider as Node).has_meta("cell"):
		var cell: Vector3i = (collider as Node).get_meta("cell")
		var off := Vector3i(roundi(n.x), roundi(n.y), roundi(n.z))
		return {"hit": true, "cell": cell, "place": cell + off, "point": p}
	# платформа
	if n.y > 0.5:
		var pc := Vector3i(roundi(p.x), 0, roundi(p.z))
		return {"hit": true, "cell": null, "place": pc, "point": p}
	return {}


# ------------------------------------------------------------ сохранение

func to_array() -> Array:
	var out: Array = []
	for c in blocks.keys():
		out.append((blocks[c] as BlockData).to_array(c))
	return out


func load_array(arr: Array) -> void:
	clear_all()
	for e in arr:
		if not (e is Array) or (e as Array).size() < 7:
			continue
		var a: Array = e
		var t: String = str(a[3])
		if not BlockDefs.DEFS.has(t):
			continue
		var c := Vector3i(int(a[0]), int(a[1]), int(a[2]))
		if not can_place(c):
			continue
		var data := BlockData.new(t, Color.html(str(a[4])), int(a[5]), int(a[6]), BlockData.sz_from(a))
		blocks[c] = data
		_make_node(c, data, false)
	changed.emit()
