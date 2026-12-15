class_name Character
extends Node3D
## Человечек из Quaternius. В файле нет скелета - это набор готовых поз,
## поэтому ходьба собирается покадрово (шаг левой/правой + покачивание).

const MODEL: PackedScene = preload("res://character.glb")
const HEIGHT := 1.7
const MODEL_HEIGHT := 3.83

# Куда смещать модель, чтобы человек "сидел" на верхней грани кресла
const SIT_OFFSET := Vector3(0, 0.38, 0.12)

var poses: Dictionary = {}
var holder: Node3D
var mode: String = "ground"  # ground | sit | cheer | stand_here
var walk_phase: float = 0.0
var idle_time: float = 0.0
var _current: String = ""
var _mirror: bool = false
var wave_timer: float = 0.0


func _ready() -> void:
	holder = Node3D.new()
	holder.name = "Holder"
	var s: float = HEIGHT / MODEL_HEIGHT
	holder.scale = Vector3(s, s, s)
	add_child(holder)
	var inst: Node = MODEL.instantiate()
	holder.add_child(inst)
	for n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		poses[mi.name] = mi
		mi.visible = false
	_set_pose("Male_Standing", false)


func _set_pose(pose_name: String, mirror: bool) -> void:
	if pose_name == _current and mirror == _mirror:
		return
	if not poses.has(pose_name):
		return
	if poses.has(_current):
		(poses[_current] as MeshInstance3D).visible = false
	var mi: MeshInstance3D = poses[pose_name]
	mi.visible = true
	mi.scale = Vector3(-1.0 if mirror else 1.0, 1.0, 1.0)
	_current = pose_name
	_mirror = mirror


func set_mode(m: String) -> void:
	mode = m
	idle_time = 0.0
	if m == "sit":
		holder.position = SIT_OFFSET * 0.0
		_set_pose("Male_Sitting", false)
	elif m == "cheer":
		_set_pose("Male_Sitting_Cheering", false)


## speed - горизонтальная скорость при ходьбе (м/с)
func tick(delta: float, speed: float = 0.0) -> void:
	match mode:
		"ground":
			if speed > 0.4:
				idle_time = 0.0
				walk_phase += delta * (2.2 + speed * 0.9)
				var step: int = int(walk_phase) % 4
				match step:
					0:
						_set_pose("Male_Walking", false)
					1:
						_set_pose("Male_Standing", false)
					2:
						_set_pose("Male_Walking", true)
					3:
						_set_pose("Male_Standing", false)
				holder.position.y = absf(sin(walk_phase * PI)) * 0.06
			else:
				holder.position.y = 0.0
				idle_time += delta
				if wave_timer > 0.0:
					wave_timer -= delta
					_set_pose("Male_Standing_Waving", false)
				elif idle_time > 9.0:
					_set_pose("Male_Standing_CoveringEyes", false)
					if idle_time > 12.0:
						idle_time = 0.0
				elif idle_time > 5.0:
					_set_pose("Male_Standing_Hips", false)
				else:
					_set_pose("Male_Standing", false)
		"stand_here":
			_set_pose("Male_Standing", false)
		"sit":
			_set_pose("Male_Sitting", false)
		"cheer":
			_set_pose("Male_Sitting_Cheering", false)


func wave(seconds: float = 1.6) -> void:
	wave_timer = seconds
