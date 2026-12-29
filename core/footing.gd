class_name Footing
extends RefCounted
## Где в клетке стоят ноги (#722). Мир ходит по метровым клеткам, а шест, сундук или конец бревна занимают
## часть клетки: фигура встаёт рядом с предметом и огибает его по дороге. Это только показ — клетка, время
## шага и видимость прежние. Где обойти нельзя, клетка закрыта для всех: в мире — сеткой лагеря
## (camp_grid.gd), в бою — здесь (closed). Числа считает tools/footing по настоящим формам сцены.

const FILE := "res://data/camp_footing.json"
static var _stand: Dictionary[Vector2i, Vector3] = {}
static var _round: Dictionary[Vector4i, PackedVector3Array] = {}
static var _fight: Dictionary[Vector2i, Vector3] = {}
static var _closed: Array[Vector2i] = []
static var _world_closed: Array[Vector2i] = []
static var _loaded := false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	for row: Array in raw["stand"]:
		_stand[Vector2i(int(row[0]), int(row[1]))] = Vector3(row[2], 0., row[3])
	for row: Array in raw["fight_stand"]:
		_fight[Vector2i(int(row[0]), int(row[1]))] = Vector3(row[2], 0., row[3])
	for row: Array in raw["round"]:
		var way := PackedVector3Array()
		for i: int in range(4, row.size(), 2):
			way.append(Vector3(row[i], 0., row[i + 1]))
		_round[Vector4i(int(row[0]), int(row[1]), int(row[2]), int(row[3]))] = way
	for row: Array in raw["fight_closed"]:
		_closed.append(Vector2i(int(row[0]), int(row[1])))
	for row: Array in raw["closed"]:
		_world_closed.append(Vector2i(int(row[0]), int(row[1])))


## Клетки мира, где предмет не обойти: их закрывает сетка лагеря.
static func world_closed() -> Array[Vector2i]:
	_load()
	return _world_closed


## Клетки боя (0,75 м), центр которых занят предметом.
static func fight_closed() -> Array[Vector2i]:
	_load()
	return _closed


## Точка на земле, где стоит человек этой клетки мира.
static func at(cell: Vector2i) -> Vector3:
	var middle := Vector3(cell.x + .5, 0., cell.y + .5)
	if not Grid.painted_camp:
		return middle
	_load()
	return _stand.get(cell, middle)


## То же для клетки боя: в палатках боец сдвинут от шеста и ската, в поле стоит ровно посередине.
static func fight(cell: Vector2i, middle: Vector3) -> Vector3:
	if not Grid.painted_camp:
		return middle
	_load()
	return _fight.get(cell, middle)


## Место и направление на переходе между соседними клетками, t — доля пути.
static func between(from: Vector2i, to: Vector2i, t: float) -> Dictionary:
	var a := at(from)
	var b := at(to)
	if not Grid.painted_camp:
		return {"pos": a.lerp(b, t), "dir": b - a}
	var way: PackedVector3Array = _round.get(Vector4i(from.x, from.y, to.x, to.y), PackedVector3Array())
	if way.is_empty() and _round.has(Vector4i(to.x, to.y, from.x, from.y)):
		way = _round[Vector4i(to.x, to.y, from.x, from.y)].duplicate()
		way.reverse()
	if way.is_empty():
		return {"pos": a.lerp(b, t), "dir": b - a}
	way = way.duplicate()
	way.insert(0, a)
	way.append(b)
	var total := 0.
	for i: int in way.size() - 1:
		total += way[i].distance_to(way[i + 1])
	var left := total * t
	for i: int in way.size() - 1:
		var piece := way[i].distance_to(way[i + 1])
		if left <= piece or i == way.size() - 2:
			return {"pos": way[i].lerp(way[i + 1], clampf(left / maxf(piece, .0001), 0., 1.)), "dir": way[i + 1] - way[i]}
		left -= piece
	return {"pos": b, "dir": b - a}
