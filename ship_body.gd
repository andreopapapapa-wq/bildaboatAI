class_name ShipBody
extends RigidBody3D
## Тело корабля: сообщает о сильных ударах (кораблю - чтобы ломать блоки).

signal hit(pos: Vector3, impulse: float, collider: Object)


func _ready() -> void:
	add_to_group("shipbody")
	contact_monitor = true
	max_contacts_reported = 8


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var best: float = 0.0
	var bpos: Vector3 = Vector3.ZERO
	var bcol: Object = null
	for i in state.get_contact_count():
		var imp: float = state.get_contact_impulse(i).length()
		if imp > best:
			best = imp
			bpos = state.get_contact_local_position(i)
			bcol = state.get_contact_collider_object(i)
	if best > 4.0:
		hit.emit(bpos, best, bcol)
