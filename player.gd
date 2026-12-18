class_name Player
extends CharacterBody3D
## Человечек на острове стройки: ходьба, прыжок, столкновения с блоками.

const SPEED := 4.6
const JUMP_VELOCITY := 6.8
const GRAVITY := 20.0
const ISLAND_RADIUS := 43.0

var visual: Character
var move_input: Vector2 = Vector2.ZERO
var cam_yaw: float = 0.0
var jump_requested: bool = false
var active: bool = true
var sitting: bool = false
var sit_cell: Vector3i = Vector3i.ZERO
var has_cell: bool = false
var _face_yaw: float = 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	shape.shape = cap
	shape.position = Vector3(0, 0.85, 0)
	add_child(shape)
	visual = Character.new()
	visual.name = "Character"
	add_child(visual)
	floor_snap_length = 0.3
	safe_margin = 0.01


func attach_visual() -> void:
	if visual.get_parent() != self:
		if visual.get_parent() != null:
			visual.get_parent().remove_child(visual)
		add_child(visual)
	visual.position = Vector3.ZERO
	visual.rotation = Vector3.ZERO
	visual.set_mode("ground")


func _physics_process(delta: float) -> void:
	if not active:
		return
	# Направление относительно камеры: вверх на джойстике = от камеры
	var fwd := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	var dir: Vector3 = right * move_input.x + fwd * (-move_input.y)
	if dir.length() > 1.0:
		dir = dir.normalized()
	velocity.x = dir.x * SPEED
	velocity.z = dir.z * SPEED
	if is_on_floor():
		if jump_requested:
			velocity.y = JUMP_VELOCITY
		else:
			velocity.y = -1.0
	else:
		velocity.y -= GRAVITY * delta
	jump_requested = false
	move_and_slide()

	# Не уходим за пределы острова
	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > ISLAND_RADIUS:
		flat = flat.normalized() * ISLAND_RADIUS
		global_position.x = flat.x
		global_position.z = flat.y
	if global_position.y < -6.0:
		global_position = Vector3(0, 2.0, 10.0)
		velocity = Vector3.ZERO

	var hspeed: float = Vector2(velocity.x, velocity.z).length()
	if dir.length() > 0.1:
		var target: float = atan2(-dir.x, -dir.z)
		_face_yaw = lerp_angle(_face_yaw, target, minf(1.0, delta * 12.0))
		visual.rotation.y = _face_yaw
	visual.tick(delta, hspeed if is_on_floor() else 0.0)
