class_name Plot
extends RefCounted
## Remembers which circles of land are taken, so nothing is put inside
## something else. A lookup touches only the nearby cells.

const CELL_M := 16.0

var _cells: Dictionary[Vector2i, PackedVector3Array] = {}


func take(x: float, z: float, radius: float) -> void:
	for cell in _around(x, z, radius):
		if not _cells.has(cell):
			_cells[cell] = PackedVector3Array()
		_cells[cell].append(Vector3(x, z, radius))


func release(x: float, z: float, radius: float) -> void:
	for cell in _around(x, z, radius):
		_cells[cell].erase(Vector3(x, z, radius))


func vacant(x: float, z: float, radius: float) -> bool:
	for cell in _around(x, z, radius):
		for circle in _cells.get(cell, PackedVector3Array()):
			if Vector2(circle.x - x, circle.y - z).length_squared() < pow(circle.z + radius, 2.0):
				return false
	return true


func _around(x: float, z: float, radius: float) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for column in range(floori((x - radius) / CELL_M), floori((x + radius) / CELL_M) + 1):
		for row in range(floori((z - radius) / CELL_M), floori((z + radius) / CELL_M) + 1):
			cells.append(Vector2i(column, row))
	return cells
