class_name Character
extends Node3D
## Человечек в стиле Роблокса, собранный кодом. Настоящая анимация по суставам:
## ходьба, сидит, стоит (с оглядыванием), машет, радуется.

var mode: String = "ground"  # ground | sit | cheer | stand_here
var walk_phase: float = 0.0
var idle_time: float = 0.0
var wave_timer: float = 0.0
var _t: float = 0.0

var hips: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var thigh_l: Node3D
var thigh_r: Node3D
var shin_l: Node3D
var shin_r: Node3D
var torso: Node3D

const SKIN := Color(1.0, 0.8, 0.58)
const SHIRT := Color(0.9, 0.38, 0.2)
const PANTS := Color(0.2, 0.32, 0.62)
const SHOES := Color(0.15, 0.15, 0.18)
const HAIR := Color(0.32, 0.2, 0.1)


func _caps(parent: Node3D, r: float, h: float, pos: Vector3, col: Color) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 8
	m.rings = 2
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = BlockDefs.mat(col, 0.0, 0.8)
	mi.position = pos
	parent.add_child(mi)
	return mi


func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _ready() -> void:
	hips = _joint(self, Vector3(0, 0.8, 0))
	torso = _joint(hips, Vector3.ZERO)
	BlockDefs._put(torso, _rbox(0.5, 0.58, 0.28), Vector3(0, 0.31, 0), SHIRT, Vector3.ZERO, 0.0, 0.8)
	BlockDefs._put(torso, _rbox(0.52, 0.12, 0.3), Vector3(0, 0.04, 0), PANTS, Vector3.ZERO, 0.0, 0.8)
	head = _joint(torso, Vector3(0, 0.74, 0))
	BlockDefs._sph(head, 0.2, Vector3(0, 0.16, 0), SKIN, 0.0, 0.7, 0.0, 10)
	BlockDefs._sph(head, 0.205, Vector3(0, 0.22, 0.03), HAIR, 0.0, 0.9, 0.0, 10)
	BlockDefs._sph(head, 0.035, Vector3(-0.07, 0.17, -0.185), Color(0.08, 0.08, 0.1), 0.0, 0.5, 0.0, 6)
	BlockDefs._sph(head, 0.035, Vector3(0.07, 0.17, -0.185), Color(0.08, 0.08, 0.1), 0.0, 0.5, 0.0, 6)
	BlockDefs._box(head, Vector3(0.1, 0.02, 0.02), Vector3(0, 0.08, -0.19), Color(0.6, 0.2, 0.2))
	arm_l = _joint(torso, Vector3(-0.34, 0.54, 0))
	arm_r = _joint(torso, Vector3(0.34, 0.54, 0))
	for a in [arm_l, arm_r]:
		_caps(a, 0.085, 0.5, Vector3(0, -0.2, 0), SHIRT)
		BlockDefs._sph(a, 0.085, Vector3(0, -0.46, 0), SKIN, 0.0, 0.7, 0.0, 8)
	thigh_l = _joint(hips, Vector3(-0.13, 0.0, 0))
	thigh_r = _joint(hips, Vector3(0.13, 0.0, 0))
	for t in [thigh_l, thigh_r]:
		_caps(t, 0.1, 0.44, Vector3(0, -0.2, 0), PANTS)
	shin_l = _joint(thigh_l, Vector3(0, -0.4, 0))
	shin_r = _joint(thigh_r, Vector3(0, -0.4, 0))
	for s in [shin_l, shin_r]:
		_caps(s, 0.09, 0.44, Vector3(0, -0.2, 0), PANTS)
		BlockDefs._put(s, _rbox(0.17, 0.1, 0.3), Vector3(0, -0.38, -0.05), SHOES, Vector3.ZERO, 0.0, 0.8)


func _rbox(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m


func set_mode(m: String) -> void:
	mode = m
	idle_time = 0.0


func wave(seconds: float = 1.6) -> void:
	wave_timer = seconds


func _rot(n: Node3D, target: Vector3, k: float) -> void:
	n.rotation = n.rotation.lerp(target, k)


## speed - горизонтальная скорость при ходьбе (м/с)
func tick(delta: float, speed: float = 0.0) -> void:
	if hips == null:
		return
	_t += delta
	var k: float = minf(1.0, delta * 14.0)
	var hip_y: float = 0.8
	var al := Vector3.ZERO
	var ar := Vector3.ZERO
	var tl := Vector3.ZERO
	var tr := Vector3.ZERO
	var sl := Vector3.ZERO
	var sr := Vector3.ZERO
	var hd := Vector3.ZERO
	match mode:
		"swim":
			hip_y = 0.8
			al = Vector3(-2.0 + sin(_t * 5.0) * 0.5, 0, -0.2)
			ar = Vector3(-2.0 - sin(_t * 5.0) * 0.5, 0, 0.2)
			tl = Vector3(sin(_t * 8.0) * 0.45, 0, 0)
			tr = Vector3(-sin(_t * 8.0) * 0.45, 0, 0)
		"sitg":
			hip_y = 0.12
			tl = Vector3(PI * 0.5 - 0.15, 0, 0.12)
			tr = Vector3(PI * 0.5 - 0.15, 0, -0.12)
			sl = Vector3(-0.1, 0, 0)
			sr = sl
			al = Vector3(0.5, 0, -0.35)
			ar = Vector3(0.5, 0, 0.35)
			hd = Vector3(0, sin(_t * 0.9) * 0.5, 0)
		"sit", "cheer":
			hip_y = 0.4
			tl = Vector3(PI * 0.5, 0, 0)
			tr = tl
			sl = Vector3(-PI * 0.5, 0, 0)
			sr = sl
			al = Vector3(0.9, 0, -0.1)
			ar = Vector3(0.9, 0, 0.1)
			if mode == "cheer":
				var w: float = sin(_t * 9.0) * 0.3
				al = Vector3(0, 0, -2.7 + w)
				ar = Vector3(0, 0, 2.7 - w)
				hip_y = 0.4 + absf(sin(_t * 9.0)) * 0.03
			else:
				hd = Vector3(0, sin(_t * 0.8) * 0.12, 0)
		_:
			if speed > 0.4:
				idle_time = 0.0
				walk_phase += delta * (4.0 + speed * 1.6)
				var sw: float = sin(walk_phase)
				tl = Vector3(sw * 0.85, 0, 0)
				tr = Vector3(-sw * 0.85, 0, 0)
				sl = Vector3(-maxf(0.0, -cos(walk_phase)) * 1.0 - 0.1, 0, 0)
				sr = Vector3(-maxf(0.0, cos(walk_phase)) * 1.0 - 0.1, 0, 0)
				al = Vector3(-sw * 0.75, 0, 0)
				ar = Vector3(sw * 0.75, 0, 0)
				hip_y = 0.78 + absf(cos(walk_phase)) * 0.05
			else:
				idle_time += delta
				hip_y = 0.8 + sin(_t * 2.0) * 0.008
				al = Vector3(0, 0, -0.08)
				ar = Vector3(0, 0, 0.08)
				if wave_timer > 0.0:
					wave_timer -= delta
					ar = Vector3(0, 0, 2.4 + sin(_t * 12.0) * 0.35)
				elif idle_time > 5.0:
					# оглядывается, руки в боки
					al = Vector3(0, 0, -0.55)
					ar = Vector3(0, 0, 0.55)
					hd = Vector3(0, sin(_t * 1.2) * 0.7, 0)
				if mode == "stand_here":
					al = Vector3(0.7, 0, -0.1)
					ar = Vector3(0.7, 0, 0.1)
	hips.position.y = lerpf(hips.position.y, hip_y, k)
	_rot(arm_l, al, k)
	_rot(arm_r, ar, k)
	_rot(thigh_l, tl, k)
	_rot(thigh_r, tr, k)
	_rot(shin_l, sl, k)
	_rot(shin_r, sr, k)
	_rot(head, hd, k)
