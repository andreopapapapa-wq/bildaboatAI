class_name BlockData
extends RefCounted
## Один поставленный блок: тип, цвет, направление и режим (для моторов/поршней).

var type: String = "wood"
var color: Color = Color(0, 0, 0, 0)  # alpha = 0 -> цвет по умолчанию
var dir: int = 0
var mode: int = 0
var scl: float = 1.0


func _init(t: String = "wood", c: Color = Color(0, 0, 0, 0), d: int = 0, m: int = 0, s: float = 1.0) -> void:
	scl = s
	type = t
	color = c
	dir = d
	mode = m


func clone() -> BlockData:
	return BlockData.new(type, color, dir, mode, scl)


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
	return [cell.x, cell.y, cell.z, type, color.to_html(true), dir, mode, scl]


static func cell_key(cell: Vector3i) -> Vector3i:
	return cell
