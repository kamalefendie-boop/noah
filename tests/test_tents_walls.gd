extends GutTest
## Палатки серой арки (отыгрыш автора 23.12.2026, #506): стены по рисунку, вход один, «нельзя» — внутри.
const Layout = preload("res://scenes/levels/camp_grid.gd")
const Places = preload("res://scenes/levels/camp_places.gd")

var layout: Layout


func before_each() -> void:
	TestKit.reset(12345, true)
	layout = Layout.new()


func _tents() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Layout.LAYOUT))
	for row: Dictionary in rows["items"]:
		if row["kind"] == "tent":
			out.append(row)
	return out


func test_every_tent_can_be_entered_and_beds_are_reachable() -> void:
	var yard: Vector2i = WorldState.noah_cell()
	for row: Dictionary in _tents():
		var room: Array = layout.rooms[row["id"]]
		assert_gt(room.size(), 3, str(row["id"]))
		for cell: Vector2i in room:
			assert_true(Grid.is_walkable(cell), "%s %s" % [row["id"], cell])
			assert_false(Grid.astar.get_id_path(yard, cell).is_empty(), "%s %s" % [row["id"], cell])
		for bed: Vector2i in Places.beds_of(row["id"]):
			assert_true(room.has(bed), "%s: лежанка %s внутри" % [row["id"], bed])


## Закрыть проём — и внутрь не попасть ниоткуда: у обозной палатки входили с любой стороны.
func test_the_door_is_the_only_way_in() -> void:
	for row: Dictionary in _tents():
		Grid.build()
		var center: Vector2 = Vector2(row["world"][0], row["world"][1])
		var angle: float = deg_to_rad(row["rot_deg"])
		var half: float = float(row["size"][0]) * 0.5
		var fire: Vector2 = Vector2(69.8, 88.1)
		var door: float = 1.0 if (fire - center).rotated(-angle).x >= 0.0 else -1.0
		var room: Array = layout.rooms[row["id"]]
		var inner: Vector2i = Vector2i(-1, -1)
		for cell: Vector2i in room:
			var p: Vector2 = (Vector2(cell) + Vector2(0.5, 0.5) - center).rotated(-angle)
			if door * p.x < -0.2 and inner.x < 0:
				inner = cell
		assert_gt(inner.x, 0, str(row["id"]))
		var yard: Vector2i = WorldState.noah_cell()
		assert_false(Grid.astar.get_id_path(yard, inner).is_empty(), str(row["id"]))
		for y: int in range(int(center.y) - 5, int(center.y) + 6):
			for x: int in range(int(center.x) - 5, int(center.x) + 6):
				var p: Vector2 = (Vector2(x + 0.5, y + 0.5) - center).rotated(-angle)
				if door * p.x > half - 0.75 and door * p.x < half + 0.9 and absf(p.y) < 1.5:
					Grid.astar.set_point_solid(Vector2i(x, y), true)
		assert_true(Grid.astar.get_id_path(yard, inner).is_empty(), "%s: в стене дыра" % row["id"])
	Grid.build()


func test_ban_is_inside_and_the_yard_is_free() -> void:
	# Клетки, где автора ловили, хотя он шёл мимо: у входа в шатёр капитана и у палатки Ласки.
	for cell: Vector2i in [Vector2i(59, 85), Vector2i(58, 86), Vector2i(59, 84), Vector2i(89, 89), Vector2i(89, 91)]:
		assert_eq(Perception.access_at(cell), "allowed", str(cell))
	for zone: String in ["captain_tent", "laska_tent"]:
		var inside: Dictionary = Perception.zone_access_data[zone]["inside"]
		assert_gt(inside.size(), 3)
		for cell: Vector2i in inside:
			assert_eq(Perception.access_at(cell), "forbidden", "%s %s" % [zone, cell])
	assert_true(Perception.zones_now().any(func(z: Dictionary) -> bool: return not (z["cells"] as Array).is_empty()))


func test_standing_places_are_not_in_doorways() -> void:
	for id: String in ArcData.zones():
		for spot: Array in ArcData.zones()[id].get("spots", []):
			var cell: Vector2i = Vector2i(int(spot[0]), int(spot[1]))
			assert_true(Grid.is_walkable(cell), "%s %s" % [id, spot])
			assert_true(Rules.in_zone(cell, id), "%s %s" % [id, spot])


func test_pot_and_barrels_are_solid_but_seen_over() -> void:
	assert_false(Grid.things.is_empty())
	for cell: Vector2i in Grid.things:
		assert_false(Grid.is_walkable(cell))
		assert_false(Grid.blocks_sight(cell))
		var near: Vector2i = Grid.beside(cell, WorldState.noah_cell())
		assert_true(Grid.is_walkable(near))
		assert_eq(Grid.metres(near, cell), 1)
	TestKit.start_at("rp1")  # утро вторника: Ной не у самого котла
	var pot: Vector2i = Actions.object_cells["supper_pot"]
	Body.move_command("%d,%d" % [pot.x, pot.y], WorldState.step)
	assert_false(WorldState.path.is_empty(), "щелчок по котлу ведёт к нему")
	assert_eq(Grid.metres(WorldState.path.back(), pot), 1)
