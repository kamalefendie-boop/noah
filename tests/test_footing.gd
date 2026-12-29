extends GutTest
## Никто не проходит сквозь предметы лагеря (просьба автора 28.12.2026, #722). Упал первый тест — предмет
## поставили на дорогу или сдвинули: пересчитать data/camp_footing.json (tools/footing/README.md).
const Atlas = preload("res://scenes/levels/forest/atlas.gd")
const Frame = preload("res://scenes/levels/forest/frame.gd")
const FOREST := "res://scenes/levels/forest/forest_layout.json"
const RES := .06
const LOW := .16
const HIGH := 1.6


class MainCamp extends "res://scenes/exploration/exploration.gd":
	func _ready() -> void:
		_show_start()


var _busy: PackedByteArray
var _wide: int


func after_all() -> void:
	TestKit.reset()


func _camp() -> WorldView:
	TestKit.reset(12345, true)
	var screen := SubViewport.new()
	screen.size = Vector2i(320, 180)
	screen.own_world_3d = true
	add_child_autofree(screen)
	var game := MainCamp.new()
	screen.add_child(game)
	for child: Node in game.get_children():
		if child is StartMenu:
			(child as StartMenu).chosen.emit(true)
	Clock.running = false
	return game._view


func _mark(p: Vector3) -> void:
	var x := floori(p.x / RES)
	var z := floori(p.z / RES)
	if x >= 0 and z >= 0 and x < _wide and z * _wide + x < _busy.size():
		_busy[z * _wide + x] = 1


## Точки поверхности чаще клетки растра: сквозь тонкую доску путь не проскочит.
func _stamp(mesh: Mesh, place: Transform3D) -> void:
	for surface: int in mesh.get_surface_count():
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arrays := mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = place * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var count := points.size() if order.is_empty() else order.size()
		for i: int in range(0, count - 2, 3):
			var a := points[i if order.is_empty() else order[i]]
			var b := points[i + 1 if order.is_empty() else order[i + 1]]
			var c := points[i + 2 if order.is_empty() else order[i + 2]]
			if maxf(a.y, maxf(b.y, c.y)) < LOW or minf(a.y, minf(b.y, c.y)) > HIGH:
				continue
			var n := ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / (RES * .8))
			for u: int in n + 1:
				for v: int in n + 1 - u:
					var p := a + (b - a) * (float(u) / n) + (c - a) * (float(v) / n) if n > 0 else a
					if p.y >= LOW and p.y <= HIGH:
						_mark(p)


func _survey(view: WorldView) -> void:
	_wide = ceili(ArcData.map_size().x / RES)
	_busy = PackedByteArray()
	_busy.resize(_wide * ceili(ArcData.map_size().y / RES))
	var soft := RegEx.create_from_string(JSON.parse_string(FileAccess.get_file_as_string(Footing.FILE))["soft"][0])
	var people: Array[Node] = [view.noah]
	for person: Dictionary in view._people.values():
		people.append(person.node)
	for node: MeshInstance3D in view.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null or node.layers == 0 or soft.search(str(view.get_path_to(node))) != null \
				or people.any(func(p: Node) -> bool: return p == node or p.is_ancestor_of(node)):
			continue
		_stamp(node.mesh, node.global_transform)
	# Лес рисует MultiMesh: без графики он мест не отдаёт — берём раскладку.
	var frames: Dictionary[int, Mesh] = {}
	for row: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(FOREST)):
		var id := Atlas.mesh_id(row.type, int(row.variant))
		var turn := Basis(Vector3.UP, deg_to_rad(row.rotation)).scaled(Vector3.ONE * float(row.scale))
		if row.get("mirror", false):
			turn = turn * Basis(Vector3(0., 0., 1.), Vector3.UP, Vector3(1., 0., 0.))
		var at := Vector3(row.cell[0] + .5, 0., row.cell[1] + .5)
		if Atlas.tree(id):
			for k: int in 24:
				_mark(at + Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 24.) * float(Atlas.RADII[id]) * float(row.scale))
		elif id >= 10:
			if not frames.has(id):
				frames[id] = Frame.new().build(id)
			_stamp(frames[id], Transform3D(turn, at))


func _hits(points: Array[Vector3]) -> bool:
	for p: Vector3 in points:
		if _busy[floori(p.z / RES) * _wide + floori(p.x / RES)] == 1:
			return true
	return false


func test_nobody_walks_through_anything() -> void:
	var view := _camp()
	_survey(view)
	assert_gt(_busy.count(1), 20000, "сцена снята")
	var wrong: Array[String] = []
	var steps := 0
	for y: int in ArcData.map_size().y:
		for x: int in ArcData.map_size().x:
			var from := Vector2i(x, y)
			if not Grid.is_walkable(from) or Grid.astar.get_id_path(WorldState.noah_cell(), from).is_empty():
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
				var to := from + d
				if not Grid.is_walkable(to) or d.x != 0 and d.y != 0 \
						and not (Grid.is_walkable(from + Vector2i(d.x, 0)) and Grid.is_walkable(from + Vector2i(0, d.y))):
					continue
				steps += 1
				var line: Array[Vector3] = []
				for i: int in 25:
					line.append(Footing.between(from, to, i / 24.).pos)
				if _hits(line):
					wrong.append("%s → %s" % [from, to])
	assert_gt(steps, 60000)
	assert_eq(wrong.size(), 0, "шагов сквозь предмет: %s" % [wrong.slice(0, 12)])
	# В бою клетка 0,75 м: то же по сетке боя.
	var fight := {"subdivision": 4}
	var graph := CombatGrid.graph(fight)
	wrong.clear()
	for y: int in graph.region.size.y:
		for x: int in graph.region.size.x:
			var from := Vector2i(x, y)
			if graph.is_point_solid(from) or Grid.astar.get_id_path(WorldState.noah_cell(), CombatGrid.world(from, fight)).is_empty():
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
				var to := from + d
				if not CombatGrid.walkable(to, fight) or d.x != 0 and d.y != 0 \
						and not (CombatGrid.walkable(from + Vector2i(d.x, 0), fight) and CombatGrid.walkable(from + Vector2i(0, d.y), fight)):
					continue
				var line: Array[Vector3] = []
				for i: int in 19:
					line.append(CombatGrid.center(from, fight).lerp(CombatGrid.center(to, fight), i / 18.))
				if _hits(line):
					wrong.append("%s → %s" % [from, to])
	assert_eq(wrong.size(), 0, "шагов боя сквозь предмет: %s" % [wrong.slice(0, 12)])


func test_a_detour_starts_and_ends_at_the_feet() -> void:
	TestKit.reset(12345, true)
	Footing._load()
	assert_gt(Footing._round.size(), 0)
	for key: Vector4i in Footing._round:
		var from := Vector2i(key.x, key.y)
		var to := Vector2i(key.z, key.w)
		assert_almost_eq(Footing.between(from, to, 0.).pos, Footing.at(from), Vector3.ONE * .001)
		assert_almost_eq(Footing.between(from, to, 1.).pos, Footing.at(to), Vector3.ONE * .001)
		var last: Vector3 = Footing.at(from)
		for i: int in range(1, 21):
			var there: Vector3 = Footing.between(from, to, i / 20.).pos
			assert_lt(there.distance_to(last), .22, "без рывков")
			assert_almost_eq(Footing.between(to, from, 1. - i / 20.).pos, there, Vector3.ONE * .001, "обратно — той же дорогой")
			last = there


## Клетки остаются логикой: сдвиг ног не больше шага, а без рисованного лагеря его нет совсем.
func test_footing_is_only_for_show() -> void:
	TestKit.reset(12345, true)
	Footing._load()
	for cell: Vector2i in Footing._stand:
		assert_lt(Footing.at(cell).distance_to(WorldView.cell_center(cell)), 1.3, str(cell))
		assert_true(Grid.is_walkable(cell), str(cell))
	for cell: Vector2i in Footing.world_closed():
		assert_false(Grid.is_walkable(cell), str(cell))
		assert_false(Grid.blocks_sight(cell), "через бревно видно")
	for cell: Vector2i in Footing.fight_closed():
		assert_false(CombatGrid.walkable(cell, {"subdivision": 4}), str(cell))
	TestKit.reset()
	assert_false(Grid.painted_camp)
	assert_eq(Footing.at(Vector2i(80, 85)), Vector3(80.5, 0., 85.5))
	assert_eq(CombatGrid.center(Vector2i(4, 4), {"subdivision": 4}), Vector3(3.375, 0., 3.375))


func test_noah_and_people_are_drawn_beside_the_post() -> void:
	var view := _camp()
	var cell: Vector2i = Footing._stand.keys().filter(func(c: Vector2i) -> bool:
			return Footing.at(c).distance_to(WorldView.cell_center(c)) > .3)[0]
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	view._update_noah()
	assert_almost_eq(view.noah.position, Footing.at(cell), Vector3.ONE * .001)
	var shown: Dictionary = WorldView._lerp_cell(cell, [], 0, 0)
	assert_almost_eq(shown.pos, Footing.at(cell), Vector3.ONE * .001)


## Проверяем показ в середине обхода. Одни только правильные концы шага не исключают проход сквозь шест.
func test_noah_and_people_follow_the_detour_in_motion() -> void:
	var view := _camp()
	Footing._load()
	var start := WorldState.step
	var fraction := Clock.fraction
	WorldState.step = start + 3
	Clock.fraction = 0.
	var checked := 0
	for key: Vector4i in Footing._round:
		var from := Vector2i(key.x, key.y)
		var to := Vector2i(key.z, key.w)
		var half: Vector3 = Footing.between(from, to, .5).pos
		if half.distance_to(Footing.at(from).lerp(Footing.at(to), .5)) < .04:
			continue
		WorldState.noah_x = from.x
		WorldState.noah_y = from.y
		if Occupancy.holder(to) != "":
			continue
		WorldState.path = [to] as Array[Vector2i]
		WorldState.move_started_step = start
		WorldState.next_cell_step = start + 4
		view._update_noah()
		var shown: Dictionary = WorldView._lerp_cell(from, [[to.x, to.y]], start, start + 4)
		assert_almost_eq(view.noah.position, half, Vector3.ONE * .001, str(key))
		assert_almost_eq(shown.pos, half, Vector3.ONE * .001, str(key))
		checked += 1
	Clock.fraction = fraction
	assert_gt(checked, 0, "есть обходы с отклонением от прямой")
