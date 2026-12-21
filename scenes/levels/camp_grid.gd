extends RefCounted
## Метровые клетки общей сцены. Рисунок, препятствия и места действий берутся из одних координат.
const Hearth = preload("res://scenes/levels/paint_probe/hearth.gd")
const LAYOUT := "res://scenes/levels/camp/camp_layout.json"
const FOREST := "res://scenes/levels/forest/forest_layout.json"
const GROUND := "res://docs/art/ground/ground_layout.json"
const SESSION := "res://scenes/levels/camp/live_camp.json"
var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SESSION))
var anchors: Dictionary[String, Vector2] = {}
var footprint: Dictionary[Vector2i, String] = {}
var terrain: Dictionary = {}


func _init() -> void:
	var land: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GROUND))
	var buildings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var trees: Array = JSON.parse_string(FileAccess.get_file_as_string(FOREST))
	var props: Array[Dictionary] = []
	terrain = {"width": int(land.world_size[0]), "height": int(land.world_size[1]), "props": props, "low_cells": [], "bush_cells": []}
	for row: Dictionary in buildings.items:
		if row.get("enabled", true):
			_stamp(row, props)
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
