extends GutTest
## Набор мелких предметов: у каждой вещи и у каждого занятия есть модель, серых коробок не осталось (#510).
const Kit = preload("res://scenes/levels/prop_kit.gd")
const Loose = preload("res://scenes/levels/loose_props.gd")
const Utensils = preload("res://scenes/levels/camp_utensils.gd")
const HandLoad = preload("res://scenes/levels/hand_load.gd")
const HealerRoom = preload("res://scenes/levels/healer_room.gd")
const Signs = preload("res://scenes/environment_signs.gd")
const CampGrid = preload("res://scenes/levels/camp_grid.gd")
const Larder = preload("res://scenes/levels/larder.gd")


class MainCamp extends "res://scenes/exploration/exploration.gd":
	func _ready() -> void:
		_show_start()


func test_every_item_has_its_own_model() -> void:
	TestKit.reset(12345, true)
	for code: String in ArcData.items():
		if code != Combat.KNIFE_ITEM:
			assert_true(Kit.has(Loose.ALIAS.get(code, code)), code)


func test_every_job_is_built_from_the_kit() -> void:
	for job: String in ["sit", "eat", "serve", "drink", "cook", "wash", "desk", "prepare", "remedy",
			"grind", "knead", "scrub"]:
		var props := Utensils.new()
		add_child_autofree(props)
		props.prepare(job, .9)
		var parts := props.find_children("*", "MeshInstance3D", true, false)
		assert_gt(parts.size(), 0, job)
		for part: MeshInstance3D in parts:
			assert_true(part.mesh is ArrayMesh, job)


func test_healer_room_leaves_the_floor_free() -> void:
	var room := HealerRoom.new()
	add_child_autofree(room)
	room.furnish(1)
	var floor_cells: Array = CampGrid.new().rooms["healer_tent"]
	var tent := Transform3D(Basis(Vector3.UP, deg_to_rad(-5)), Vector3(48.6, 0, 87.0))
	for part: MeshInstance3D in room.get_children():
		if part.position.y > 1.:
			continue
		var at := tent * part.position
		assert_false(Vector2i(floori(at.x), floori(at.z)) in floor_cells, str(part.position))


func test_food_is_whole_and_cut() -> void:
	for food: String in ["turnip", "cabbage", "onion", "garlic", "carrot", "apple", "pear"]:
		for part: String in ["", "_half", "_cut"]:
			assert_true(Kit.has(food + part), food + part)
	for food: String in ["cheese", "cheese_piece", "cheese_cut", "lard", "lard_cut", "sausage", "sausage_cut",
			"eggs", "egg_half", "bread"]:
		assert_true(Kit.has(food), food)


## Припасы у котла стоят на клетках, которые навес занимал и раньше: проходы те же (#715).
func test_larder_leaves_the_paths_free() -> void:
	var taken: Dictionary[Vector2i, bool] = {}
	for prop: Dictionary in CampGrid.new().terrain.props:
		if prop.kind == "tent":
			taken[Vector2i(int(prop.x), int(prop.y))] = true
	var origin := Vector3.ZERO
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CampGrid.LAYOUT))
	for row: Dictionary in layout.items:
		if row.id == "kitchen":
			origin = Vector3(float(row.world[0]), 0., float(row.world[1]))
	var larder := Larder.new()
	add_child_autofree(larder)
	larder.position = origin
	larder.furnish()
	assert_eq(larder.get_child_count(), Larder.PLACES.size())
	for part: MeshInstance3D in larder.get_children():
		var box := part.global_transform * part.mesh.get_aabb()
		if part.position.y > 1.:
			assert_gt(box.position.y, 1.2, "связка висит выше корзин")
			continue
		assert_almost_eq(box.position.y, part.position.y, .01, "стоит на опоре")
		# По вершинам: у повёрнутого предмета рамка шире его самого.
		var outside: Dictionary[Vector2i, bool] = {}
		for surface: int in part.mesh.get_surface_count():
			for point: Vector3 in part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var at := part.global_transform * point
				var cell := Vector2i(floori(at.x), floori(at.z))
				if not taken.has(cell):
					outside[cell] = true
		assert_eq(outside.size(), 0, "%s %s" % [part.position, outside.keys()])


func test_ground_items_and_hands_in_the_camp() -> void:
	TestKit.reset(12345, true)
	var screen := SubViewport.new()
	screen.size = Vector2i(320, 180)
	screen.own_world_3d = true
	add_child_autofree(screen)
	var game := MainCamp.new()
	screen.add_child(game)
	for child: Node in game.get_children():
		if child is StartMenu:
			child.chosen.emit(true)
	Clock.running = false
	var view: WorldView = game.view()
	assert_true(view.find_child("HealerRoom", true, false) != null)
	assert_true(view.find_child("Larder", true, false) != null)
	var piece := view._add_loose(Vector2i(60, 90), WorldView.COLOR_ITEM, "bucket")
	assert_true(piece.mesh is ArrayMesh)
	assert_eq(Vector2i(floori(piece.position.x), floori(piece.position.z)), Vector2i(60, 90))
	var hands: HandLoad = view.get("load_in_hands")
	assert_not_null(hands)
	hands.update("bucket_full", true, .1)
	assert_true(hands.thing.visible)
	hands.update("bucket_full", false, .1)
	assert_false(hands.thing.visible, "в бою и при падении руки свободны")
	hands.update("", true, .1)
	assert_null(hands.thing)


## Предметы боя и знаки состояний — модели в каждом состоянии, а не цилиндры и шары (#619).
func test_field_and_signs_have_no_plain_shapes() -> void:
	TestKit.reset(12345, true)
	var states: Dictionary[String, Array] = {"brazier": ["lit", "tipped"], "guy_rope": ["tight", "cut"],
			"ford_rope": ["tight", "cut"], "stew": ["full", "spilled"], "tether": ["tied", "cut"]}
	for visual: String in FieldProp.VISUALS:
		for state: String in states[visual]:
			WorldState.objects["probe"] = state
			var prop := FieldProp.new()
			add_child_autofree(prop)
			prop.setup({"id": "probe", "visual": visual, "cell": [0, 0], "combat_actions": [{"rect": [1, 0, 3, 4]}]})
			_only_models(prop, "%s %s" % [visual, state])
	WorldState.objects.erase("probe")
	TestKit.reset()
	var view := WorldView.new()
	add_child_autofree(view)
	var signs := Signs.new()
	view.add_child(signs)
	signs.bind(view)
	for id: String in signs._bodies:
		for state: String in ArcData.objects().filter(func(o: Dictionary) -> bool: return o.id == id)[0].states:
			WorldState.objects[id] = state
			signs._sync(false)
			var made: Node = view._object_bodies[id].get_node("State")
			_only_models(made, "%s %s" % [id, state])


func _only_models(root: Node, what: String) -> void:
	var parts := root.find_children("*", "MeshInstance3D", true, false)
	for part: MeshInstance3D in parts:
		assert_true(part.mesh is ArrayMesh, what)
