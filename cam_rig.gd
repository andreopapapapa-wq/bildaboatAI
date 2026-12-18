class_name CamRig
extends Node3D
## Камера вокруг цели: вращение пальцем, щипок для зума.

var yaw: float = 0.6
var pitch: float = -0.45
var distance: float = 11.0
var min_dist: float = 4.0
var max_dist: float = 80.0
var focus: Vector3 = Vector3.ZERO
var follow_speed: float = 8.0
var auto_follow_yaw: bool = false
var target_yaw: float = 0.0
var idle_time: float = 99.0
var camera: Camera3D
var collide_mask: int = 0


func _ready() -> void:
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 65.0
	camera.near = 0.1
	camera.far = 600.0
	camera.current = true
	add_child(camera)
	_apply()


func rotate_by(dx: float, dy: float) -> void:
	yaw -= dx * 0.006
	pitch = clampf(pitch - dy * 0.005, -1.45, -0.05)
	idle_time = 0.0


func zoom_by(factor: float) -> void:
	distance = clampf(distance * factor, min_dist, max_dist)


func snap_to(target_pos: Vector3) -> void:
	focus = target_pos
	_apply()


func follow(target_pos: Vector3, delta: float) -> void:
	focus = focus.lerp(target_pos, minf(1.0, delta * follow_speed))
	idle_time += delta
	if auto_follow_yaw and idle_time > 2.0:
		yaw = lerp_angle(yaw, target_yaw, minf(1.0, delta * 1.5))
	_apply()


func _apply() -> void:
	var b := Basis.from_euler(Vector3(pitch, yaw, 0))
	global_transform = Transform3D(b, focus)
	var dist: float = distance
	if collide_mask != 0 and is_inside_tree():
		var from: Vector3 = focus
		var to: Vector3 = global_transform * Vector3(0, 0, distance)
		var q := PhysicsRayQueryParameters3D.create(from, to, collide_mask)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			dist = maxf(1.0, from.distance_to(hit["position"]) - 0.5)
	camera.position = Vector3(0, 0, dist)
