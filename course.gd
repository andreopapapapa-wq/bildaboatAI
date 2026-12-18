class_name Course
extends Node3D
## Процедурная трасса: от старта (z=0) по -Z до острова с сокровищем.
## Чем выше уровень, тем длиннее путь и злее препятствия.

signal coin_collected(value: int)
signal treasure_reached
signal checkpoint_reached(index: int)
signal target_hit

const LAYER_WORLD := 2

var level: int = 1
var length: float = 300.0
var half_w: float = 16.0
var theme: int = 0
var coin_total: int = 0
var checkpoint_pos: Vector3 = Vector3(0, 0, -2)
var checkpoint_index: int = 0
var treasure_pos: Vector3 = Vector3.ZERO
var reached_treasure: bool = false

var _rng := RandomNumberGenerator.new()
var _currents: Array = []
var _whirls: Array = []
var _movers: Array = []
var _crates: Array[RigidBody3D] = []
var _flags: Array = []
var _time: float = 0.0
var _geysers: Array = []
var _ufos: Array = []
var _gusts: Array = []
var min_half_w: float = 0.0
var _font: FontFile


func _ready() -> void:
	_font = load("res://font_bold.ttf")


func spawn_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0, Water.level - 0.2, -2.0))


func generate(lvl: int) -> void:
	level = lvl
	theme = (lvl - 1) % 3
	_rng.seed = 4242 + lvl * 77
	length = clampf(230.0 + 80.0 * lvl, 300.0, 900.0)
	half_w = maxf(clampf(17.0 - lvl * 0.8, 11.0, 17.0), min_half_w)
	_build_boundaries()
	_build_start()
	var z: float = -45.0
	var kinds: Array[String] = ["rocks", "gate", "logs"]
	if lvl >= 2:
		kinds += ["sweeper", "current", "arch", "geyser", "mines", "bumpers"]
	if lvl >= 3:
		kinds += ["whirl", "ice", "ufo", "hammer", "crusher", "gust"]
	var last: String = ""
	var next_checkpoint: float = -140.0
	var idx: int = 0
	while z > -(length - 70.0):
		var kind: String = kinds[_rng.randi() % kinds.size()]
		if kind == last:
			kind = kinds[_rng.randi() % kinds.size()]
		last = kind
		var seg: float = _rng.randf_range(46.0, 68.0)
		_build_section(kind, z, seg)
		if _rng.randf() < 0.5:
			_build_target(z - seg * 0.5)
		if _rng.randf() < 0.4 and level >= 2:
			_build_crate_group(z - seg * 0.3)
		z -= seg
		if z < next_checkpoint:
			idx += 1
			_build_checkpoint(z + 8.0, idx)
			next_checkpoint -= 140.0
	_build_treasure()
	_build_markers()


# ------------------------------------------------------------ вспомогательное

func _static_box(size: Vector3, pos: Vector3, col: Color, visible_mesh: bool = true, rough: float = 0.9) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = LAYER_WORLD
	sb.collision_mask = 0
	sb.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	if visible_mesh:
		BlockDefs._box(sb, size, Vector3.ZERO, col, Vector3.ZERO, 0.0, rough)
	add_child(sb)
	return sb


func _rock(pos: Vector3, r: float, h: float) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = LAYER_WORLD
	sb.collision_mask = 0
	sb.position = Vector3(pos.x, Water.level, pos.z)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = r * 0.85
	cyl.height = h + 6.0
	cs.shape = cyl
	cs.position = Vector3(0, (h - 6.0) * 0.5, 0)
	sb.add_child(cs)
	sb.set_meta("hp", 70.0)
	var col := Color(0.45, 0.47, 0.52).lerp(Color(0.35, 0.4, 0.3), _rng.randf() * 0.5)
	BlockDefs._cyl(sb, r * 0.55, r, h + 6.0, Vector3(0, (h - 6.0) * 0.5, 0), col, Vector3.ZERO, 0.0, 0.95, 0.0, 7)
	add_child(sb)


func _wall_mesh_span(x0: float, x1: float, z: float, thick: float, height: float, col: Color, hp: float = 150.0) -> void:
	var w: float = absf(x1 - x0)
	if w < 0.1:
		return
	var wb: StaticBody3D = _static_box(Vector3(w, height + 4.0, thick), Vector3((x0 + x1) * 0.5, Water.level + height * 0.5 - 2.0, z), col)
	wb.set_meta("hp", hp)


# ------------------------------------------------------------ границы и старт

func _build_boundaries() -> void:
	var bank_col := Color(0.36, 0.52, 0.3)
	var earth := Color(0.5, 0.38, 0.26)
	var z: float = 30.0
	while z > -(length + 90.0):
		var seg: float = 40.0
		for side in [-1.0, 1.0]:
			var off: float = _rng.randf_range(0.0, 2.5)
			var hgt: float = _rng.randf_range(3.0, 6.0)
			var w: float = 8.0
			var cx: float = (half_w + w * 0.5 + off) * side
			var sb: StaticBody3D = _static_box(Vector3(w, hgt + 6.0, seg), Vector3(cx, Water.level + hgt * 0.5 - 3.0, z - seg * 0.5), earth)
			BlockDefs._box(sb, Vector3(w + 0.2, 0.4, seg + 0.2), Vector3(0, (hgt + 6.0) * 0.5 - 0.1, 0), bank_col)
		z -= seg
	# невидимые стены (чтобы не улететь за карту)
	var total: float = length + 140.0
	for side2 in [-1.0, 1.0]:
		_static_box(Vector3(2, 260, total), Vector3((half_w + 12.0) * side2, 100, -total * 0.5 + 40.0), Color.WHITE, false)
	_static_box(Vector3(half_w * 2 + 30, 260, 2), Vector3(0, 100, 31), Color.WHITE, false)
	_static_box(Vector3(half_w * 2 + 30, 260, 2), Vector3(0, 100, -(length + 100.0)), Color.WHITE, false)
	# дно
	var floor_b := StaticBody3D.new()
	floor_b.collision_layer = LAYER_WORLD
	floor_b.collision_mask = 0
	var fcs := CollisionShape3D.new()
	var fb := BoxShape3D.new()
	fb.size = Vector3(300, 2, total + 60)
	fcs.shape = fb
	fcs.position = Vector3(0, -1.0, -total * 0.5 + 40.0)
	floor_b.add_child(fcs)
	floor_b.position = Vector3(0, Water.level - 22.0, 0)
	BlockDefs._box(floor_b, Vector3(300, 0.5, total + 60), Vector3(0, -0.2, -total * 0.5 + 40.0), Color(0.85, 0.78, 0.55))
	add_child(floor_b)


func _build_start() -> void:
	# арка СТАРТ
	var y0: float = Water.level
	for sx in [-1.0, 1.0]:
		var post := StaticBody3D.new()
		post.collision_layer = LAYER_WORLD
		post.collision_mask = 0
		post.position = Vector3((half_w - 1.5) * sx, y0, -14.0)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.2, 14.0, 1.2)
		cs.shape = bs
		cs.position = Vector3(0, 3.0, 0)
		post.add_child(cs)
		BlockDefs._box(post, Vector3(1.2, 14.0, 1.2), Vector3(0, 3.0, 0), Color(0.85, 0.2, 0.2))
		add_child(post)
	BlockDefs._box(self, Vector3(half_w * 2 - 2.0, 1.6, 0.4), Vector3(0, y0 + 9.0, -14.0), Color(0.95, 0.95, 0.95))
	_label("СТАРТ", Vector3(0, y0 + 9.0, -14.2), 12.0)


func _label(text: String, pos: Vector3, size: float = 8.0, col: Color = Color(1, 0.9, 0.3)) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = _font
	l.font_size = 64
	l.pixel_size = size / 64.0 / 3.0
	l.modulate = col
	l.outline_size = 12
	l.outline_modulate = Color(0.1, 0.1, 0.15)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = false
	l.visibility_range_end = 140.0
	l.position = pos
	add_child(l)


func _build_markers() -> void:
	var d: float = 100.0
	while d < length:
		_label("%d м" % int(d), Vector3(0, Water.level + 6.5, -d), 6.0, Color(1, 1, 1))
		d += 100.0


# ------------------------------------------------------------ секции

func _lane(z: float) -> float:
	return sin(z * 0.045) * half_w * 0.35


func _build_section(kind: String, z0: float, seg: float) -> void:
	var zc: float = z0 - seg * 0.5
	match kind:
		"rocks":
			var n: int = mini(5 + level * 2, 16)
			for i in n:
				var zr: float = z0 - 6.0 - _rng.randf() * (seg - 12.0)
				var xr: float = _rng.randf_range(-half_w + 2.5, half_w - 2.5)
				_rock(Vector3(xr, 0, zr), _rng.randf_range(1.2, 2.5), _rng.randf_range(1.4, 3.2))
		"gate":
			var gap: float = maxf(4.8, 9.5 - level * 0.7)
			var gx: float = _rng.randf_range(-half_w + gap * 0.5 + 2.0, half_w - gap * 0.5 - 2.0)
			var wc := Color(0.62, 0.45, 0.3)
			_wall_mesh_span(-half_w - 2.0, gx - gap * 0.5, zc, 2.0, 3.2, wc)
			_wall_mesh_span(gx + gap * 0.5, half_w + 2.0, zc, 2.0, 3.2, wc)
			for sx in [-1.0, 1.0]:
				BlockDefs._cyl(self, 0.35, 0.35, 4.0, Vector3(gx + sx * gap * 0.5, Water.level + 1.4, zc), Color(1, 0.4, 0.15), Vector3.ZERO, 0.0, 0.5, 0.0, 8)
		"arch":
			var gap2: float = maxf(7.5, 11.0 - level * 0.5)
			var wc2 := Color(0.5, 0.5, 0.58)
			var gx2: float = _rng.randf_range(-half_w + gap2 * 0.5 + 2.0, half_w - gap2 * 0.5 - 2.0)
			_wall_mesh_span(-half_w - 2.0, gx2 - gap2 * 0.5, zc, 2.5, 8.0, wc2)
			_wall_mesh_span(gx2 + gap2 * 0.5, half_w + 2.0, zc, 2.5, 8.0, wc2)
			# балка над проходом
			_static_box(Vector3(gap2 + 0.5, 5.0, 2.5), Vector3(gx2, Water.level + 3.4 + 2.5, zc), Color(0.45, 0.45, 0.52))
			_label("Низко!", Vector3(gx2, Water.level + 9.5, zc + 2.0), 5.0, Color(1, 0.5, 0.4))
		"sweeper":
			var r: float = half_w - 1.2
			var piv := StaticBody3D.new()
			piv.collision_layer = LAYER_WORLD
			piv.collision_mask = 0
			piv.position = Vector3(0, Water.level, zc)
			var pcs := CollisionShape3D.new()
			var pcy := CylinderShape3D.new()
			pcy.radius = 1.2
			pcy.height = 8.0
			pcs.shape = pcy
			pcs.position = Vector3(0, -1.0, 0)
			piv.add_child(pcs)
			BlockDefs._cyl(piv, 1.2, 1.4, 8.0, Vector3(0, -1.0, 0), Color(0.6, 0.6, 0.65), Vector3.ZERO, 0.0, 0.8, 0.0, 12)
			add_child(piv)
			var bar := AnimatableBody3D.new()
			bar.collision_layer = LAYER_WORLD
			bar.collision_mask = 0
			bar.sync_to_physics = true
			bar.position = Vector3(0, Water.level + 0.6, zc)
			var bcs := CollisionShape3D.new()
			var bbs := BoxShape3D.new()
			bbs.size = Vector3(r * 2.0, 1.6, 1.0)
			bcs.shape = bbs
			bar.add_child(bcs)
			BlockDefs._box(bar, bbs.size, Vector3.ZERO, Color(0.9, 0.25, 0.2), Vector3.ZERO, 0.0, 0.7)
			BlockDefs._box(bar, Vector3(r * 2.0, 0.3, 1.05), Vector3(0, 0.5, 0), Color(1, 1, 1))
			add_child(bar)
			var dir: float = 1.0 if _rng.randf() < 0.5 else -1.0
			_movers.append({"node": bar, "type": "spin", "speed": (0.55 + 0.1 * level) * dir, "phase": _rng.randf() * TAU})
		"current":
			var vec := Vector3(_rng.randf_range(-1.0, 1.0), 0, _rng.randf_range(-0.3, 0.3)).normalized() * minf(2.0 + level * 0.5, 4.5)
			_currents.append({"z0": z0, "z1": z0 - seg, "vec": vec})
			_current_visual(z0, seg, vec)
			for i in 3:
				var zr2: float = z0 - 8.0 - _rng.randf() * (seg - 16.0)
				_rock(Vector3(_rng.randf_range(-half_w + 3.0, half_w - 3.0), 0, zr2), _rng.randf_range(1.3, 2.2), 2.0)
		"whirl":
			var cx: float = _rng.randf_range(-half_w * 0.3, half_w * 0.3)
			_whirls.append({"c": Vector3(cx, 0, zc), "r": 11.0})
			_whirl_visual(Vector3(cx, Water.level + 0.08, zc), 11.0)
			_rock(Vector3(cx, 0, zc), 1.8, 2.4)
		"geyser":
			for i in 3:
				var gx3: float = _rng.randf_range(-half_w + 4.0, half_w - 4.0)
				var gz3: float = z0 - 10.0 - i * (seg - 16.0) * 0.5
				var col_m := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 1.6
				cm.bottom_radius = 2.2
				cm.height = 12.0
				cm.radial_segments = 10
				col_m.mesh = cm
				col_m.material_override = BlockDefs.mat(Color(0.85, 0.95, 1.0, 0.45), 0.0, 0.3, 0.6)
				col_m.position = Vector3(gx3, Water.level + 6.0, gz3)
				col_m.visible = false
				add_child(col_m)
				var ring := BlockDefs._torus(self, 2.4, 2.9, Vector3(gx3, Water.level + 0.1, gz3), Color(1, 1, 1))
				ring.scale = Vector3(1, 0.1, 1)
				_geysers.append({"pos": Vector3(gx3, Water.level, gz3), "col": col_m, "ring": ring, "phase": _rng.randf() * 4.5})
		"logs":
			_build_logs(z0, seg)
		"mines":
			_build_mines(z0, seg)
		"bumpers":
			_build_bumpers(z0, seg)
		"hammer":
			_build_hammers(zc)
		"crusher":
			_build_crusher(zc)
		"gust":
			_build_gust(z0, seg)
		"ufo":
			var ux: float = _rng.randf_range(-half_w * 0.4, half_w * 0.4)
			_build_ufo(Vector3(ux, Water.level + 20.0, zc))
		"ice":
			for i in 3:
				var ice := AnimatableBody3D.new()
				ice.collision_layer = LAYER_WORLD
				ice.collision_mask = 0
				ice.sync_to_physics = true
				var sz := Vector3(3.4, 3.0, 3.4)
				var zi: float = z0 - 10.0 - i * (seg - 16.0) * 0.5
				ice.position = Vector3(0, Water.level + 0.3, zi)
				var ics := CollisionShape3D.new()
				var ibs := BoxShape3D.new()
				ibs.size = sz
				ics.shape = ibs
				ice.add_child(ics)
				ice.set_meta("hp", 90.0)
				BlockDefs._box(ice, sz, Vector3.ZERO, Color(0.8, 0.93, 1.0), Vector3(0, 20, 0), 0.0, 0.2)
				add_child(ice)
				_movers.append({"node": ice, "type": "slide", "amp": half_w - 3.0, "speed": 0.5 + 0.12 * i + level * 0.03, "phase": _rng.randf() * TAU, "base": Vector3(0, Water.level + 0.3, zi)})


# ------------------------------------------------------------ новые препятствия

func _mover_body(size: Vector3, pos: Vector3, col: Color, hp: float) -> AnimatableBody3D:
	var b := AnimatableBody3D.new()
	b.collision_layer = LAYER_WORLD
	b.collision_mask = 0
	b.sync_to_physics = true
	b.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	b.set_meta("hp", hp)
	BlockDefs._box(b, size, Vector3.ZERO, col, Vector3.ZERO, 0.0, 0.7)
	add_child(b)
	return b


func _build_logs(z0: float, seg: float) -> void:
	# плавающие брёвна ездят поперёк реки
	var n: int = mini(3 + level, 6)
	for i in n:
		var zl: float = z0 - 8.0 - float(i) * (seg - 16.0) / float(maxi(n - 1, 1))
		var lg := AnimatableBody3D.new()
		lg.collision_layer = LAYER_WORLD
		lg.collision_mask = 0
		lg.sync_to_physics = true
		lg.position = Vector3(0, Water.level + 0.1, zl)
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 0.7
		cy.height = 7.0
		cs.shape = cy
		cs.rotation_degrees = Vector3(0, 0, 90)
		lg.add_child(cs)
		lg.set_meta("hp", 60.0)
		BlockDefs._cyl(lg, 0.7, 0.7, 7.0, Vector3.ZERO, Color(0.55, 0.36, 0.18), Vector3(0, 0, 90), 0.0, 0.9, 0.0, 10)
		BlockDefs._cyl(lg, 0.72, 0.72, 0.3, Vector3(3.4, 0, 0), Color(0.85, 0.7, 0.45), Vector3(0, 0, 90), 0.0, 0.9, 0.0, 10)
		add_child(lg)
		_movers.append({"node": lg, "type": "slide", "amp": half_w - 4.0, "speed": 0.6 + 0.1 * float(i % 3), "phase": _rng.randf() * TAU, "base": lg.position})


func _build_mines(z0: float, seg: float) -> void:
	var n: int = mini(6 + level * 2, 16)
	for i in n:
		var zm: float = z0 - 6.0 - _rng.randf() * (seg - 12.0)
		var xm: float = _rng.randf_range(-half_w + 2.0, half_w - 2.0)
		var mine := Node3D.new()
		mine.position = Vector3(xm, Water.level + 0.2, zm)
		add_child(mine)
		BlockDefs._sph(mine, 0.8, Vector3.ZERO, Color(0.22, 0.22, 0.26), 0.6, 0.4, 0.0, 12)
		for k in 8:
			var dir := Vector3(1, 0, 0).rotated(Vector3.UP, float(k) * TAU / 8.0)
			var sp_m: MeshInstance3D = BlockDefs._cyl(mine, 0.0, 0.14, 0.5, dir * 0.95, Color(0.85, 0.2, 0.15), Vector3.ZERO, 0.0, 0.5, 0.0, 5)
			sp_m.basis = Basis(Quaternion(Vector3.UP, dir))
		BlockDefs._sph(mine, 0.16, Vector3(0, 0.85, 0), Color(1, 0.9, 0.2), 0.0, 0.4, 1.5, 6)
		var a := Area3D.new()
		a.collision_layer = 0
		a.collision_mask = 1
		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 1.6
		cs.shape = sp
		a.add_child(cs)
		mine.add_child(a)
		a.body_entered.connect(func(body: Node) -> void: _explode_mine(mine, body))
		_movers.append({"node": mine, "type": "bob", "phase": _rng.randf() * TAU, "base": mine.position})


func _explode_mine(mine: Node3D, body: Node) -> void:
	if not is_instance_valid(mine) or not (body is RigidBody3D) or not body.is_in_group("shipbody"):
		return
	var p: Vector3 = mine.global_position
	var rb: RigidBody3D = body as RigidBody3D
	var ship: Node = rb.get_parent()
	if ship != null and ship.has_method("explode_at"):
		ship.explode_at(p, 55.0)
	var dir: Vector3 = rb.global_position - p
	dir.y = absf(dir.y) + 0.6
	rb.apply_central_impulse(dir.normalized() * rb.mass * 9.0)
	var fl: MeshInstance3D = BlockDefs._sph(self, 0.8, Vector3.ZERO, Color(1.0, 0.6, 0.15), 0.0, 0.5, 3.0, 10)
	fl.global_position = p
	var tw: Tween = create_tween()
	tw.tween_property(fl, "scale", Vector3(5, 5, 5), 0.3)
	tw.tween_callback(fl.queue_free)
	mine.queue_free()


func _build_bumpers(z0: float, seg: float) -> void:
	var n: int = mini(5 + level, 10)
	for i in n:
		var zb: float = z0 - 7.0 - _rng.randf() * (seg - 14.0)
		var xb: float = _rng.randf_range(-half_w + 3.0, half_w - 3.0)
		var bp := Node3D.new()
		bp.position = Vector3(xb, Water.level, zb)
		add_child(bp)
		BlockDefs._cyl(bp, 1.4, 1.5, 2.4, Vector3(0, 0.4, 0), Color(0.95, 0.25, 0.3), Vector3.ZERO, 0.0, 0.35, 0.0, 14)
		BlockDefs._cyl(bp, 1.45, 1.45, 0.45, Vector3(0, 0.7, 0), Color(1, 1, 1), Vector3.ZERO, 0.0, 0.35, 0.0, 14)
		BlockDefs._cyl(bp, 1.1, 1.1, 0.2, Vector3(0, 1.7, 0), Color(1.0, 0.85, 0.2), Vector3.ZERO, 0.0, 0.3, 0.6, 14)
		var sb := StaticBody3D.new()
		sb.collision_layer = LAYER_WORLD
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 1.45
		cy.height = 2.4
		cs.shape = cy
		cs.position = Vector3(0, 0.4, 0)
		sb.add_child(cs)
		bp.add_child(sb)
		var a := Area3D.new()
		a.collision_layer = 0
		a.collision_mask = 1
		var acs := CollisionShape3D.new()
		var asp := CylinderShape3D.new()
		asp.radius = 2.0
		asp.height = 2.6
		acs.shape = asp
		acs.position = Vector3(0, 0.4, 0)
		a.add_child(acs)
		bp.add_child(a)
		a.body_entered.connect(func(body: Node) -> void:
			if body is RigidBody3D and body.is_in_group("shipbody"):
				var rb: RigidBody3D = body as RigidBody3D
				var dir: Vector3 = rb.global_position - bp.global_position
				dir.y = 0.35
				rb.apply_central_impulse(dir.normalized() * rb.mass * 11.0))


func _build_hammers(zc: float) -> void:
	var n: int = 3
	for i in n:
		var px: float = -half_w * 0.55 + float(i) * half_w * 0.55
		var pivot := AnimatableBody3D.new()
		pivot.collision_layer = LAYER_WORLD
		pivot.collision_mask = 0
		pivot.sync_to_physics = true
		var r: float = 9.0
		pivot.position = Vector3(px, Water.level + r + 0.2, zc + float(i - 1) * 6.0)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(3.2, 3.0, 3.2)
		cs.shape = bs
		cs.position = Vector3(0, -r, 0)
		pivot.add_child(cs)
		pivot.set_meta("hp", 200.0)
		BlockDefs._box(pivot, bs.size, Vector3(0, -r, 0), Color(0.45, 0.45, 0.5), Vector3.ZERO, 0.5, 0.4)
		BlockDefs._box(pivot, Vector3(3.3, 0.5, 3.3), Vector3(0, -r + 1.3, 0), Color(0.95, 0.75, 0.15))
		BlockDefs._cyl(pivot, 0.18, 0.18, r - 1.5, Vector3(0, -(r - 1.5) * 0.5 - 0.0, 0), Color(0.3, 0.3, 0.34), Vector3.ZERO, 0.6, 0.4, 0.0, 6)
		add_child(pivot)
		var post := BlockDefs._cyl(self, 0.5, 0.5, r + 6.0, Vector3(px, Water.level + (r + 6.0) * 0.5 - 3.0, pivot.position.z), Color(0.5, 0.5, 0.56), Vector3.ZERO, 0.4, 0.5, 0.0, 8)
		post.visible = true
		_movers.append({"node": pivot, "type": "pendulum", "amp": 1.0, "speed": 1.3 + 0.2 * float(i), "phase": float(i) * 1.7})


func _build_crusher(zc: float) -> void:
	var total: float = half_w * 2.0 + 4.0
	var w: float = maxf((total - 16.0) * 0.5, 4.0)
	var travel: float = 5.0
	for sgn in [-1.0, 1.0]:
		var bx: float = sgn * (half_w + 2.0 - w * 0.5)
		var wall: AnimatableBody3D = _mover_body(Vector3(w, 4.0, 2.4), Vector3(bx, Water.level + 1.2, zc), Color(0.5, 0.35, 0.3), 260.0)
		BlockDefs._box(wall, Vector3(w + 0.1, 0.5, 2.5), Vector3(0, 1.9, 0), Color(1.0, 0.8, 0.15))
		_movers.append({"node": wall, "type": "push", "dir": -sgn, "travel": travel, "speed": 0.9, "phase": 0.0, "base": wall.position})


func _build_gust(z0: float, seg: float) -> void:
	_gusts.append({"z0": z0, "z1": z0 - seg, "sign": 1.0 if _rng.randf() < 0.5 else -1.0, "ph": _rng.randf() * 6.0})
	_label("Ветер!", Vector3(0, Water.level + 6.0, z0 - 2.0), 7.0, Color(0.8, 0.95, 1.0))
	for i in 14:
		var st: MeshInstance3D = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(6.0, 0.08, 0.08)
		st.mesh = bm
		st.material_override = BlockDefs.mat(Color(1, 1, 1, 0.55), 0.0, 0.5, 0.4)
		st.position = Vector3(_rng.randf_range(-half_w, half_w), Water.level + _rng.randf_range(1.0, 5.0), z0 - _rng.randf() * seg)
		add_child(st)
		_movers.append({"node": st, "type": "streak", "speed": _rng.randf_range(10.0, 16.0), "z0": z0, "z1": z0 - seg})


func _build_ufo(pos: Vector3) -> void:
	var ufo := Node3D.new()
	ufo.position = pos
	add_child(ufo)
	BlockDefs._cyl(ufo, 3.6, 3.6, 0.5, Vector3.ZERO, Color(0.6, 0.65, 0.75), Vector3.ZERO, 0.8, 0.3, 0.0, 16)
	BlockDefs._cyl(ufo, 1.4, 3.6, 0.7, Vector3(0, 0.55, 0), Color(0.45, 0.5, 0.62), Vector3.ZERO, 0.8, 0.3, 0.0, 16)
	BlockDefs._sph(ufo, 1.4, Vector3(0, 1.2, 0), Color(0.4, 0.9, 0.8, 0.6), 0.0, 0.1, 0.4, 12)
	for i in 8:
		var a: float = float(i) / 8.0 * TAU
		BlockDefs._sph(ufo, 0.2, Vector3(cos(a) * 3.2, -0.15, sin(a) * 3.2), Color(1, 0.9, 0.3), 0.0, 0.4, 1.5, 6)
	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 1.5
	bm.bottom_radius = 8.0
	bm.height = 20.0
	bm.radial_segments = 16
	beam.mesh = bm
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float strength = 0.25;
void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.2);
	ALBEDO = vec3(0.4, 1.0, 0.55);
	ALPHA = clamp((0.1 + f * 0.5) * strength, 0.0, 0.8);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	beam.material_override = m
	beam.position = Vector3(0, -10.2, 0)
	ufo.add_child(beam)
	_label("НЛО!", pos + Vector3(0, 6.0, 0), 6.0, Color(0.5, 1, 0.6))
	_ufos.append({"node": ufo, "pos": pos, "state": "idle", "t": 0.0, "cool": 0.0, "mat": m, "phase": _rng.randf() * TAU})


func _current_visual(z0: float, seg: float, vec: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(half_w * 2.0, seg)
	mi.mesh = pm
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec2 dir = vec2(1.0, 0.0);
void fragment() {
	vec2 uv = UV * vec2(6.0, 6.0);
	float t = TIME * 0.8;
	vec2 p = uv - dir * t;
	float arrow = smoothstep(0.08, 0.0, abs(fract(dot(p, dir)) - 0.5 - abs(fract(dot(p, vec2(-dir.y, dir.x))) - 0.5) * 0.7));
	ALBEDO = vec3(0.3, 0.8, 1.0) * arrow;
	ALPHA = arrow * 0.6;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("dir", Vector2(vec.x, vec.z).normalized())
	mi.material_override = m
	mi.position = Vector3(0, Water.level + 0.35, z0 - seg * 0.5)
	add_child(mi)


func _whirl_visual(pos: Vector3, r: float) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	for i in 4:
		var rr: float = r * (1.0 - i * 0.22)
		var ring := BlockDefs._torus(root, rr - 0.25, rr, Vector3(0, i * 0.02, 0), Color(0.75, 0.9, 1.0).darkened(i * 0.12), Vector3.ZERO, 0.0, 0.3)
		ring.scale = Vector3(1, 0.05, 1)
	_movers.append({"node": root, "type": "visual_spin", "speed": 1.2})


# ------------------------------------------------------------ сокровища

func _make_coin(pos: Vector3, value: int = 1) -> void:
	var a := Area3D.new()
	a.collision_layer = 0
	a.collision_mask = 1
	a.position = pos
	a.add_to_group("coin")
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.9
	cs.shape = sp
	a.add_child(cs)
	var big: bool = value > 1
	var disc := BlockDefs._cyl(a, 0.45, 0.45, 0.1, Vector3.ZERO, Color(1.0, 0.45, 0.1) if big else Color(1.0, 0.8, 0.15), Vector3(90, 0, 0), 0.9, 0.3, 0.3, 14)
	disc.name = "Disc"
	if big:
		disc.scale = Vector3(2.4, 2.4, 2.4)
	a.set_meta("value", value)
	a.body_entered.connect(_on_coin.bind(a))
	add_child(a)
	coin_total += value


func _on_coin(body: Node, coin: Area3D) -> void:
	if not (body is RigidBody3D):
		return
	if not is_instance_valid(coin) or coin.is_queued_for_deletion():
		return
	var v: int = coin.get_meta("value", 1)
	coin.remove_from_group("coin")
	coin.queue_free()
	coin_collected.emit(v)


func _coin_arc(cx: float, z: float, n: int) -> void:
	for i in n:
		var t: float = float(i) / float(n - 1) - 0.5
		_make_coin(Vector3(cx, Water.level + 1.0 + (1.0 - absf(t) * 2.0) * 1.2, z + t * 8.0))


func _build_coin_line(z0: float, seg: float, kind: String) -> void:
	if kind == "gate" or kind == "arch":
		return
	var n: int = int(seg / 5.0)
	for i in n:
		var z: float = z0 - 4.0 - float(i) * 5.0
		_make_coin(Vector3(_lane(z) * (1.0 + 0.3 * sin(z * 0.1)), Water.level + 1.1, z))


func _build_target(z: float) -> void:
	var a := Area3D.new()
	a.collision_layer = 0
	a.collision_mask = 4
	var x: float = _rng.randf_range(-half_w + 3.0, half_w - 3.0)
	a.position = Vector3(x, Water.level + 1.2, z)
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 1.0
	cs.shape = sp
	a.add_child(cs)
	BlockDefs._sph(a, 0.9, Vector3.ZERO, Color(0.95, 0.2, 0.2), 0.0, 0.5)
	BlockDefs._torus(a, 0.5, 0.92, Vector3.ZERO, Color(1, 1, 1), Vector3(90, 0, 0))
	BlockDefs._sph(a, 0.3, Vector3(0, 0, 0.0), Color(1, 1, 1), 0.0, 0.5)
	a.body_entered.connect(_on_target.bind(a))
	add_child(a)
	_label("ЦЕЛЬ +5", a.position + Vector3(0, 2.0, 0), 3.5, Color(1, 0.6, 0.5))


func _on_target(body: Node, a: Area3D) -> void:
	if not body.is_in_group("ball"):
		return
	if not is_instance_valid(a) or a.is_queued_for_deletion():
		return
	var p: Vector3 = a.global_position
	a.queue_free()
	body.queue_free()
	target_hit.emit()


func _build_crate_group(z: float) -> void:
	for i in 3:
		var rb := RigidBody3D.new()
		rb.collision_layer = LAYER_WORLD
		rb.collision_mask = LAYER_WORLD | 1
		rb.mass = 3.0
		rb.linear_damp = 1.0
		rb.angular_damp = 2.0
		rb.add_to_group("iron")
		rb.position = Vector3(_rng.randf_range(-half_w + 3.0, half_w - 3.0), Water.level + 0.3, z - i * 3.0)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.6, 1.6, 1.6)
		cs.shape = bs
		rb.add_child(cs)
		BlockDefs._box(rb, Vector3(1.6, 1.6, 1.6), Vector3.ZERO, Color(0.45, 0.5, 0.58), Vector3.ZERO, 0.8, 0.4)
		BlockDefs._box(rb, Vector3(1.7, 0.25, 1.7), Vector3.ZERO, Color(0.85, 0.2, 0.2), Vector3.ZERO, 0.5, 0.5)
		add_child(rb)
		_crates.append(rb)


func _build_checkpoint(z: float, idx: int) -> void:
	var y0: float = Water.level
	var pole := StaticBody3D.new()
	pole.collision_layer = 0
	pole.collision_mask = 0
	pole.position = Vector3(half_w - 2.0, y0, z)
	add_child(pole)
	BlockDefs._cyl(pole, 0.15, 0.15, 7.0, Vector3(0, 2.5, 0), Color(0.9, 0.9, 0.9), Vector3.ZERO, 0.0, 0.6, 0.0, 8)
	var flag: MeshInstance3D = BlockDefs._box(pole, Vector3(2.2, 1.3, 0.1), Vector3(-1.2, 5.6, 0), Color(0.9, 0.2, 0.2))
	var a := Area3D.new()
	a.collision_layer = 0
	a.collision_mask = 1
	a.position = Vector3(0, y0 + 2.0, z)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(half_w * 2.0 + 4.0, 12.0, 3.0)
	cs.shape = bs
	a.add_child(cs)
	a.body_entered.connect(_on_checkpoint.bind(idx, z, flag, a))
	add_child(a)
	_label("Чекпоинт", Vector3(half_w - 3.2, y0 + 8.0, z), 4.0, Color(0.6, 1, 0.6))


func _on_checkpoint(body: Node, idx: int, z: float, flag: MeshInstance3D, a: Area3D) -> void:
	if not (body is RigidBody3D):
		return
	if idx <= checkpoint_index:
		return
	checkpoint_index = idx
	checkpoint_pos = Vector3(0, Water.level - 0.2, z - 4.0)
	flag.material_override = BlockDefs.mat(Color(0.2, 0.85, 0.3))
	checkpoint_reached.emit(idx)


func _build_treasure() -> void:
	var zt: float = -length - 22.0
	treasure_pos = Vector3(0, Water.level, zt)
	var y0: float = Water.level
	var isl := StaticBody3D.new()
	isl.collision_layer = LAYER_WORLD
	isl.collision_mask = 0
	isl.position = Vector3(0, y0, zt)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 15.0
	cyl.height = 6.0
	cs.shape = cyl
	cs.position = Vector3(0, -2.0, 0)
	isl.add_child(cs)
	BlockDefs._cyl(isl, 14.0, 16.0, 6.0, Vector3(0, -2.0, 0), Color(0.95, 0.85, 0.55), Vector3.ZERO, 0.0, 0.95, 0.0, 24)
	BlockDefs._cyl(isl, 9.0, 11.0, 0.6, Vector3(0, 1.15, 0), Color(0.4, 0.7, 0.3), Vector3.ZERO, 0.0, 0.95, 0.0, 24)
	add_child(isl)
	# сундук
	var chest := Node3D.new()
	chest.position = Vector3(0, y0 + 1.5, zt + 3.0)
	add_child(chest)
	var cb := StaticBody3D.new()
	cb.collision_layer = LAYER_WORLD
	cb.collision_mask = 0
	var cbs := CollisionShape3D.new()
	var cbx := BoxShape3D.new()
	cbx.size = Vector3(2.6, 2.4, 1.8)
	cbs.shape = cbx
	cbs.position = Vector3(0, 1.2, 0)
	cb.add_child(cbs)
	chest.add_child(cb)
	BlockDefs._box(chest, Vector3(2.4, 1.4, 1.6), Vector3(0, 0.7, 0), Color(0.6, 0.36, 0.15))
	BlockDefs._box(chest, Vector3(2.5, 0.25, 1.7), Vector3(0, 1.45, 0), Color(0.45, 0.27, 0.1))
	BlockDefs._box(chest, Vector3(0.4, 0.5, 0.15), Vector3(0, 1.0, -0.85), Color(1, 0.8, 0.2), Vector3.ZERO, 0.9, 0.3)
	BlockDefs._sph(chest, 0.7, Vector3(0, 1.7, 0), Color(1, 0.85, 0.2), 0.9, 0.25, 0.8)
	BlockDefs._sph(chest, 0.5, Vector3(0.8, 1.6, 0.2), Color(1, 0.85, 0.2), 0.9, 0.25, 0.8)
	# луч света
	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 1.2
	bm.bottom_radius = 2.2
	bm.height = 90.0
	bm.radial_segments = 12
	beam.mesh = bm
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.5);
	ALBEDO = vec3(1.0, 0.85, 0.3);
	ALPHA = clamp(0.15 + f * 0.5, 0.0, 0.7);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	beam.material_override = m
	beam.position = Vector3(0, y0 + 45.0, zt + 3.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	# пальмы
	for i in 6:
		var ang: float = float(i) / 6.0 * TAU + 0.4
		var root := Node3D.new()
		root.position = Vector3(cos(ang) * 8.0, y0 + 1.4, zt + sin(ang) * 8.0)
		add_child(root)
		BlockDefs._cyl(root, 0.18, 0.3, 5.0, Vector3(0, 2.5, 0), Color(0.55, 0.38, 0.22), Vector3.ZERO, 0.0, 0.9, 0.0, 7)
		for k in 6:
			var a2: float = float(k) / 6.0 * TAU
			var leaf := BlockDefs._box(root, Vector3(0.4, 0.06, 2.2), Vector3(sin(a2), 5.0, cos(a2)), Color(0.2, 0.62, 0.25))
			leaf.rotation = Vector3(deg_to_rad(-25), a2, 0)
	_label("СОКРОВИЩЕ", Vector3(0, y0 + 7.0, zt + 3.0), 7.0, Color(1, 0.85, 0.2))
	# триггер
	var a := Area3D.new()
	a.collision_layer = 0
	a.collision_mask = 1
	a.position = Vector3(0, y0 + 2.0, zt)
	var tcs := CollisionShape3D.new()
	var tsp := SphereShape3D.new()
	tsp.radius = 19.0
	tcs.shape = tsp
	a.add_child(tcs)
	a.body_entered.connect(_on_treasure)
	add_child(a)


func _on_treasure(body: Node) -> void:
	if reached_treasure or not (body is RigidBody3D):
		return
	reached_treasure = true
	treasure_reached.emit()


# ------------------------------------------------------------ вода и динамика

func current_at(p: Vector3) -> Vector3:
	var v := Vector3(0, 0, -0.35)
	for c in _currents:
		if p.z < (c["z0"] as float) and p.z > (c["z1"] as float):
			v += c["vec"] as Vector3
	for w in _whirls:
		var cc: Vector3 = w["c"]
		var dx: float = p.x - cc.x
		var dz: float = p.z - cc.z
		var rr: float = sqrt(dx * dx + dz * dz)
		var R: float = w["r"]
		if rr < R and rr > 0.01:
			var t: float = 1.0 - rr / R
			var tang := Vector3(-dz, 0, dx) / rr
			var inward := Vector3(-dx, 0, -dz) / rr
			v += tang * (9.0 * t) + inward * (3.5 * t)
	return v


func _physics_process(delta: float) -> void:
	_time += delta
	for m in _movers:
		var nv: Variant = m["node"]
		if not is_instance_valid(nv):
			continue
		var node: Node3D = nv
		match m["type"]:
			"spin":
				node.rotation.y = (m["phase"] as float) + _time * (m["speed"] as float)
			"slide":
				var b: Vector3 = m["base"]
				node.position = Vector3(b.x + sin(_time * (m["speed"] as float) + (m["phase"] as float)) * (m["amp"] as float), b.y, b.z)
			"visual_spin":
				node.rotation.y -= delta * (m["speed"] as float)
			"bob":
				var bb: Vector3 = m["base"]
				node.position = bb + Vector3(0, sin(_time * 1.8 + (m["phase"] as float)) * 0.18, 0)
			"pendulum":
				node.rotation.z = sin(_time * (m["speed"] as float) + (m["phase"] as float)) * (m["amp"] as float)
			"push":
				var pb: Vector3 = m["base"]
				var f: float = 0.5 + 0.5 * sin(_time * (m["speed"] as float) + (m["phase"] as float))
				node.position = Vector3(pb.x + (m["dir"] as float) * f * (m["travel"] as float), pb.y, pb.z)
			"streak":
				node.position.z += delta * (m["speed"] as float) * 0.0
				node.position.x += delta * (m["speed"] as float)
				if node.position.x > half_w + 4.0:
					node.position.x = -half_w - 4.0
	_physics_extras(delta)
	# Ящики плавают
	for rb in _crates:
		if not is_instance_valid(rb):
			continue
		var depth: float = Water.height(rb.global_position.x, rb.global_position.z) - rb.global_position.y
		var sub: float = clampf(depth + 0.8, 0.0, 1.6)
		rb.apply_central_force(Vector3.UP * (9.8 * rb.mass * sub * 1.25))
		rb.apply_central_force(current_at(rb.global_position) * 2.0)


func _physics_extras(delta: float) -> void:
	if _geysers.is_empty() and _ufos.is_empty() and _gusts.is_empty():
		return
	var bodies: Array = get_tree().get_nodes_in_group("shipbody")
	for gu in _gusts:
		var dirg: float = (gu["sign"] as float) * (1.0 if fmod(_time + (gu["ph"] as float), 6.0) < 3.0 else -1.0)
		for bg in bodies:
			var rbg: RigidBody3D = bg as RigidBody3D
			var gz: float = rbg.global_position.z
			if gz < (gu["z0"] as float) and gz > (gu["z1"] as float):
				rbg.apply_central_force(Vector3(dirg * rbg.mass * 6.5, 0, 0))
	for g in _geysers:
		var t: float = fmod(_time + (g["phase"] as float), 4.5)
		var on: bool = t < 1.3
		(g["col"] as MeshInstance3D).visible = on
		var gp: Vector3 = g["pos"]
		if on:
			for b in bodies:
				var rb: RigidBody3D = b as RigidBody3D
				var d: float = Vector2(rb.global_position.x - gp.x, rb.global_position.z - gp.z).length()
				if d < 3.2 and rb.global_position.y < gp.y + 7.0:
					rb.apply_central_force(Vector3.UP * rb.mass * 32.0)
	for u in _ufos:
		var node: Node3D = u["node"]
		var up: Vector3 = u["pos"]
		node.position.y = up.y + sin(_time * 1.5 + (u["phase"] as float)) * 0.4
		node.rotation.y += delta * 0.8
		var mat: ShaderMaterial = u["mat"]
		u["cool"] = maxf(0.0, (u["cool"] as float) - delta)
		var near: Array = []
		for b2 in bodies:
			var rb2: RigidBody3D = b2 as RigidBody3D
			var d2: float = Vector2(rb2.global_position.x - up.x, rb2.global_position.z - up.z).length()
			if d2 < 9.0 and rb2.global_position.y < up.y:
				near.append(rb2)
		match u["state"] as String:
			"idle":
				mat.set_shader_parameter("strength", 0.25)
				if not near.is_empty() and (u["cool"] as float) <= 0.0:
					u["state"] = "lift"
					u["t"] = 0.0
			"lift":
				mat.set_shader_parameter("strength", 1.0)
				u["t"] = (u["t"] as float) + delta
				for b3 in near:
					var rb3: RigidBody3D = b3 as RigidBody3D
					var m: float = rb3.mass
					var target_y: float = up.y - 5.0
					var fy: float = m * 9.8 + m * (2.2 * (target_y - rb3.global_position.y) - 1.8 * rb3.linear_velocity.y)
					var pull := Vector3(up.x - rb3.global_position.x, 0, up.z - rb3.global_position.z) * m * 1.6
					rb3.apply_central_force(Vector3(pull.x, fy, pull.z))
					rb3.apply_torque(Vector3(0, m * 3.0, 0))
				if (u["t"] as float) > 3.2 or near.is_empty():
					u["state"] = "throw"
			"throw":
				for b4 in bodies:
					var rb4: RigidBody3D = b4 as RigidBody3D
					var d4: float = Vector2(rb4.global_position.x - up.x, rb4.global_position.z - up.z).length()
					if d4 < 12.0:
						rb4.apply_central_impulse(Vector3(randf_range(-0.3, 0.3), 0.55, 1.0).normalized() * rb4.mass * 20.0)
				u["state"] = "idle"
				u["cool"] = 6.0
