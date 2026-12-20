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

const SKIN := Color("#ffc18c")
const NAVY := Color("#203555")
const BLUE := Color("#1786a0")
const FOAM := Color("#fff3d4")
const VEST := Color("#ff672e")
const GOLD := Color("#ffbd38")
const INK := Color("#251d2c")
var eyes: Node3D
var elbows: Array[Node3D] = []


func _part(parent: Node3D, size: Vector3, pos: Vector3, color: Color, tilt: float = 0.0) -> void:
	BlockDefs._put(parent, BlockDefs._box_mesh(size), pos, color, Vector3(0, 0, tilt))


func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _ready() -> void:
	hips = _joint(self, Vector3(0, 0.8, 0))
	torso = _joint(hips, Vector3.ZERO)
	_part(torso, Vector3(0.52,0.59,0.31), Vector3(0,0.31,0), BLUE)
	_part(torso, Vector3(0.54,0.12,0.34), Vector3(0,0.055,0), NAVY)
	_part(torso, Vector3(0.51,0.44,0.07), Vector3(0,0.37,0.17), VEST)
	_part(torso, Vector3(0.46,0.07,0.02), Vector3(0,0.46,0.21), FOAM)
	_part(torso, Vector3(0.21,0.12,0.23), Vector3(0,0.63,0), SKIN)
	head = _joint(torso, Vector3(0,0.66,0))
	_part(head, Vector3(0.46,0.42,0.42), Vector3(0,0.2,0), SKIN)
	_part(head, Vector3(0.48,0.29,0.13), Vector3(0,0.25,0.167), INK)
	eyes = _joint(head, Vector3(0,0.21,-0.212))
	_part(head, Vector3(0.105,0.022,0.012), Vector3(0,0.096,-0.212), INK)
	# Капитанская фуражка с золотым ромбом.
	_part(head, Vector3(0.52,0.105,0.47), Vector3(0,0.395,0), NAVY)
	_part(head, Vector3(0.57,0.13,0.51), Vector3(0,0.487,0), FOAM, -4)
	_part(head, Vector3(0.48,0.035,0.18), Vector3(0,0.36,-0.25), NAVY)
	_part(head, Vector3(0.083,0.083,0.025), Vector3(0,0.455,-0.26), GOLD, 45)
	for side in [-1.0, 1.0]:
		var x: float = side
		_part(eyes, Vector3(0.045,0.078,0.013), Vector3(x*0.095,0,0), INK)
		_part(eyes, Vector3(0.016,0.021,0.008), Vector3(x*0.095-0.007,0.017,-0.009), FOAM)
		_part(head, Vector3(0.043,0.021,0.012), Vector3(x*0.063,0.107,-0.212), INK, x*32)
		_part(head, Vector3(0.038,0.15,0.16), Vector3(x*0.23,0.287,0), INK)
		_part(torso, Vector3(0.205,0.46,0.095), Vector3(x*0.148,0.37,-0.17), VEST)
		_part(torso, Vector3(0.165,0.067,0.015), Vector3(x*0.148,0.47,-0.22), FOAM)
	_part(torso, Vector3(0.53,0.074,0.03), Vector3(0,0.25,-0.218), NAVY)
	_part(torso, Vector3(0.108,0.092,0.04), Vector3(0,0.25,-0.235), GOLD)
	arm_l = _joint(torso, Vector3(-0.365,0.52,0))
	arm_r = _joint(torso, Vector3(0.365,0.52,0))
	for arm in [arm_l, arm_r]:
		_part(arm, Vector3(0.19,0.3,0.24), Vector3(0,-0.08,0), BLUE)
		var elbow := _joint(arm, Vector3(0,-0.225,0))
		elbows.append(elbow)
		_part(elbow, Vector3(0.18,0.23,0.21), Vector3(0,-0.095,0), NAVY)
		_part(elbow, Vector3(0.185,0.045,0.215), Vector3(0,-0.17,0), FOAM)
		_part(elbow, Vector3(0.17,0.16,0.18), Vector3(0,-0.265,0), SKIN)
	thigh_l = _joint(hips, Vector3(-0.13,0,0))
	thigh_r = _joint(hips, Vector3(0.13,0,0))
	shin_l = _joint(thigh_l, Vector3(0,-0.4,0))
	shin_r = _joint(thigh_r, Vector3(0,-0.4,0))
	for thigh in [thigh_l, thigh_r]:
		_part(thigh, Vector3(0.24,0.42,0.26), Vector3(0,-0.18,0), NAVY)
	for shin in [shin_l, shin_r]:
		_part(shin, Vector3(0.225,0.32,0.24), Vector3(0,-0.125,0), NAVY)
		_part(shin, Vector3(0.24,0.13,0.34), Vector3(0,-0.31,-0.045), BLUE)
		_part(shin, Vector3(0.245,0.045,0.35), Vector3(0,-0.38,-0.045), FOAM)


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
	var k: float = 1.0 - exp(-16.0 * delta)
	var hip_y: float = 0.8
	var al := Vector3.ZERO
	var ar := Vector3.ZERO
	var tl := Vector3.ZERO
	var tr := Vector3.ZERO
	var sl := Vector3.ZERO
	var sr := Vector3.ZERO
	var hd := Vector3.ZERO
	var lean := Vector3.ZERO
	var bend: float = 0.12
	var blink: float = absf(fmod(_t, 3.8) - 3.5)
	eyes.scale.y = smoothstep(0.0, 0.085, blink) * 0.94 + 0.06
	match mode:
		"swim":
			var stroke: float = sin(_t * 5.0)
			hip_y = 0.48 + 0.045 * cos(_t * 5.0)
			lean = Vector3(-0.88, 0, stroke * 0.17)
			hd.x = 0.73
			bend = 0.45
			al = Vector3(1.85 + stroke * 0.95, 0, -0.55)
			ar = Vector3(1.85 - stroke * 0.95, 0, 0.55)
			tl.x = -0.62 + stroke * 0.36
			tr.x = -0.62 - stroke * 0.36
			sl.x = -0.35 - stroke * 0.28
			sr.x = -0.35 + stroke * 0.28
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
			bend = 0.48
			al = Vector3(0.83, -0.35, -0.04)
			ar = Vector3(0.83, 0.35, 0.04)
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
				bend = clampf(speed * 0.11, 0.2, 0.85)
				lean = Vector3(-bend * 0.22, -sw * 0.14, sw * 0.055)
				hd = -lean * 0.65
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
	_rot(torso, lean, k)
	for elbow in elbows:
		_rot(elbow, Vector3(bend, 0, 0), k)
	_rot(head, hd, k)
