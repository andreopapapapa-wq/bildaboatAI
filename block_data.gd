class_name BlockData
extends RefCounted
## Один поставленный блок: тип, цвет, направление и режим (для моторов/поршней).

var type: String = "wood"
var color: Color = Color(0, 0, 0, 0)  # alpha = 0 -> цвет по умолчанию
var dir: int = 0
var mode: int = 0
var sz: Vector3 = Vector3.ONE


func _init(t: String = "wood", c: Color = Color(0, 0, 0, 0), d: int = 0, m: int = 0, s: Vector3 = Vector3.ONE) -> void:
	sz = s
	type = t
	color = c
	dir = d
	mode = m


func clone() -> BlockData:
	return BlockData.new(type, color, dir, mode, sz)


func display_color() -> Color:
	if color.a > 0.0:
		return color
	return BlockDefs.get_def(type)["color"]


## Канал управления: 0 - газ, 1 - руль, 2 - кнопка
func channel() -> int:
	return mode % 3


func inverted() -> bool:
	return mode >= 3


func to_array(cell: Vector3i) -> Array:
	return [cell.x, cell.y, cell.z, type, color.to_html(true), dir, mode, sz.x, sz.y, sz.z]


static func cell_key(cell: Vector3i) -> Vector3i:
	return cell


## Размер из массива сохранения (старый формат: 8-й элемент - общий масштаб)
static func sz_from(a: Array) -> Vector3:
	if a.size() >= 10:
		return Vector3(clampf(float(a[7]), 0.25, 4.0), clampf(float(a[8]), 0.25, 4.0), clampf(float(a[9]), 0.25, 4.0))
	if a.size() == 8:
		var k: float = clampf(float(a[7]), 0.25, 4.0)
		return Vector3(k, k, k)
	return Vector3.ONE


func volume() -> float:
	return sz.x * sz.y * sz.z
