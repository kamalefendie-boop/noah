extends RefCounted
## Метровые клетки общей сцены. Рисунок, препятствия и места действий берутся из одних координат.
const Places = preload("res://scenes/levels/camp_places.gd")
const Hearth = preload("res://scenes/levels/paint_probe/hearth.gd")
const LAYOUT := "res://scenes/levels/camp/camp_layout.json"
const FOREST := "res://scenes/levels/forest/forest_layout.json"
const GROUND := "res://docs/art/ground/ground_layout.json"
const SESSION := "res://scenes/levels/camp/live_camp.json"
var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SESSION))
var anchors: Dictionary[String, Vector2] = {}
var footprint: Dictionary[Vector2i, String] = {}
## Пол построек: код → клетки, где Ной внутри (стены не в счёт). По нему считается «внутри палатки».
var rooms: Dictionary[String, Array] = {}
## Палатка: стены толщиной в клетку по рисунку, вход — середина торца, что смотрит на большой костёр
## (как в scenes/levels/camp/profile.gd). Раньше клетки внутри открывались вручную тропинкой в одну
## клетку: в шесть палаток не войти совсем, а у обозной не хватало стен (отыгрыш 23.12.2026, #506).
const WALL: float = 0.5
const DOOR_HALF: float = 0.6
const DOOR_GAP: float = 0.75
const PORCH: float = 0.8
var _hearth: Vector2
var terrain: Dictionary = {}


func _init() -> void:
	var land: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GROUND))
	var buildings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var trees: Array = JSON.parse_string(FileAccess.get_file_as_string(FOREST))
	var props: Array[Dictionary] = []
	terrain = {"width": int(land.world_size[0]), "height": int(land.world_size[1]), "props": props, "low_cells": [], "bush_cells": []}
	for row: Dictionary in buildings.items:
		if row.id == "big_fire":
			_hearth = Vector2(row.world[0], row.world[1])
	for row: Dictionary in buildings.items:
		if not row.get("enabled", true):
			continue
		if row.kind == "tent":
			_pitch(row, props)
		else:
			_stamp(row, props)
			var floor_cells: Array[Vector2i] = Places.floor_of(row.id)
			if not floor_cells.is_empty():
				rooms[row.id] = floor_cells
	terrain.rooms = rooms
	# Колоды и древко знамени выступают за габариты очага и стойки.
	for angle: float in Hearth.BENCH_ANGLES:
		var center := anchors["big_fire"] + Vector2.from_angle(angle) * Hearth.BENCH_DISTANCE
		_stamp({"id": "bench", "world": [center.x, center.y], "size": [2., .35],
				"rot_deg": rad_to_deg(angle) + 90.}, props)
	var pole := Vector2i(anchors["weapon_rack"] + Vector2(1.66, -.13))
	props.append({"kind": "tree", "x": pole.x, "y": pole.y})
	footprint[pole] = "weapon_rack"
	# Колода и топор помещаются в уже занятую клетку перед штабелем.
	for tree: Dictionary in trees:
		if tree.type == "bush":
			terrain.bush_cells.append(Vector2i(tree.cell[0], tree.cell[1]))
		if tree.type in ["spruce", "birch", "sapling", "log", "boulder", "stump"]:
			props.append({"kind": "tree", "x": tree.cell[0], "y": tree.cell[1]})
		# Через пни и лежащие брёвна видно стоящего человека, но шаг занят.
		if tree.type in ["stump", "log"]:
			terrain.low_cells.append(Vector2i(tree.cell[0], tree.cell[1]))
	# Бревно длиннее клетки, коновязь тоньше: где предмет не обойти, шаг закрыт (#722).
	for cell: Vector2i in Footing.world_closed():
		props.append({"kind": "tent", "x": cell.x, "y": cell.y})
		terrain.low_cells.append(cell)
	var ford := _polygon(land.ford.polygon)
	for water: Dictionary in land.water:
		var river := _polygon(water.polygon)
		# Вода записана полосами, чтобы при падении не обходить каждую клетку реки.
		for y: int in terrain.height:
			var start := -1
			for x: int in range(terrain.width + 1):
				var p := Vector2(x + .5, y + .5)
				var wet: bool = x < terrain.width and Geometry2D.is_point_in_polygon(p, river) and not Geometry2D.is_point_in_polygon(p, ford)
				if wet and start == -1:
					start = x
				elif not wet and start >= 0:
					props.append({"kind": "bank", "x": start, "y": y, "w": x - start})
					start = -1


static func _polygon(points: Array) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	for p: Array in points:
		polygon.append(Vector2(p[0], p[1]))
	return polygon


## Клетки палатки: стена, пол или проём. Лежанка на границе стены остаётся полом, а снаружи неё стена
## отступает на клетку — иначе через лежанку можно выйти сквозь ткань.
func _pitch(row: Dictionary, props: Array[Dictionary]) -> void:
	var center := Vector2(row.world[0], row.world[1])
	var half := Vector2(row.size[0], row.size[1]) * .5
	var angle := deg_to_rad(row.rot_deg)
	var door := 1. if (_hearth - center).rotated(-angle).x >= 0. else -1.
	var walls: Array[Array] = [
		[Vector2(-half.x,-half.y), Vector2(half.x,-half.y)], [Vector2(-half.x,half.y), Vector2(half.x,half.y)],
		[Vector2(-door*half.x,-half.y), Vector2(-door*half.x,half.y)],
		[Vector2(door*half.x,-half.y), Vector2(door*half.x,-DOOR_GAP)],
		[Vector2(door*half.x,DOOR_GAP), Vector2(door*half.x,half.y)]]
	var beds: Array[Vector2i] = Places.beds_of(row.id)
	var reach := ceili(half.length() + 1.5)
	var solid: Dictionary[Vector2i, bool] = {}
	var hall := _hallway(center, Vector2(door, 0.).rotated(angle), half.x + PORCH)
	var room: Array[Vector2i] = []
	for y: int in range(floori(center.y) - reach, floori(center.y) + reach + 1):
		for x: int in range(floori(center.x) - reach, floori(center.x) + reach + 1):
			var cell := Vector2i(x, y)
			var p := (Vector2(cell) + Vector2(.5, .5) - center).rotated(-angle)
			var inside := absf(p.x) < half.x and absf(p.y) < half.y
			var aisle := Geometry2D.get_closest_point_to_segment(p, Vector2.ZERO, Vector2(door*(half.x+PORCH), 0.))
			if aisle.distance_to(p) < DOOR_HALF:
				hall[cell] = true
			elif not beds.has(cell) and not hall.has(cell):
				for wall: Array in walls:
					if Geometry2D.get_closest_point_to_segment(p, wall[0], wall[1]).distance_to(p) <= WALL:
						solid[cell] = true
						break
			if inside and not solid.has(cell) or beds.has(cell):
				room.append(cell)
	for bed: Vector2i in beds:
		for x: int in [-1, 0, 1]:
			for y: int in [-1, 0, 1]:
				var next := bed + Vector2i(x, y)
				if not room.has(next) and not hall.has(next):
					solid[next] = true
	for cell: Vector2i in solid:
		props.append({"kind": "tent", "x": cell.x, "y": cell.y})
	rooms[row.id] = room


## Проход от середины палатки за порог: клетки соседствуют сторонами — наискось мимо угла стены не ходят.
static func _hallway(from: Vector2, along: Vector2, length: float) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	var last := Vector2i(from.floor())
	var t := 0.
	while t <= length + .5:
		var cell := Vector2i((from + along * t).floor())
		if cell.x != last.x and cell.y != last.y:
			var side := Vector2i(cell.x, last.y)
			var other := Vector2i(last.x, cell.y)
			var mid := from + along * t
			out[side if (Vector2(side) + Vector2(.5, .5)).distance_to(mid) < (Vector2(other) + Vector2(.5, .5)).distance_to(mid) else other] = true
		out[cell] = true
		last = cell
		t += .05
	return out


func _stamp(row: Dictionary, props: Array[Dictionary]) -> void:
	var center := Vector2(row.world[0], row.world[1])
	var extent := Vector2(row.size[0], row.size[1]) * .5
	var angle := deg_to_rad(row.rot_deg)
	var radius := ceili(extent.length() + .5)
	var station: bool = config.stations.has(row.id)
	if station:
		anchors[row.id] = center
	for y: int in range(floori(center.y) - radius, floori(center.y) + radius + 1):
		for x: int in range(floori(center.x) - radius, floori(center.x) + radius + 1):
			var offset := (Vector2(x + .5, y + .5) - center).rotated(-angle).abs()
			var outside := (offset - extent).max(Vector2.ZERO)
			if row.id == "big_fire":
				if offset.length() > 1.21:
					continue
			elif outside.length() > .21:
				continue
			if preload("res://scenes/levels/camp_places.gd").open_floor(row.id, x, y):
				continue
			props.append({"kind": "tent", "x": x, "y": y})
			if row.id in ["bench", "big_fire", "small_fire"]:
				terrain.low_cells.append(Vector2i(x, y))
			if station:
				footprint[Vector2i(x, y)] = row.id


func approach(id: String, from: Vector2i) -> Vector2i:
	var cell := Vector2i(anchors[id])
	var best := Vector2i(-1, -1)
	var cost := INF
	for y: int in range(cell.y - 1, cell.y + 2):
		for x: int in range(cell.x - 1, cell.x + 2):
			var candidate := Vector2i(x, y)
			if not Grid.is_walkable(candidate) or Occupancy.holder(candidate, Occupancy.NOAH) != "":
				continue
			var path := Grid.astar.get_id_path(from, candidate)
			var score := path.size() + Vector2(candidate).distance_to(Vector2(from)) * .001
			if not path.is_empty() and score < cost:
				best = candidate
				cost = score
	return best
