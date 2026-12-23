extends GutTest
## Набор мелких предметов: у каждой вещи и у каждого занятия есть модель, серых коробок не осталось (#510).
const Kit = preload("res://scenes/levels/prop_kit.gd")
const Loose = preload("res://scenes/levels/loose_props.gd")
const Utensils = preload("res://scenes/levels/camp_utensils.gd")
const HandLoad = preload("res://scenes/levels/hand_load.gd")
const HealerRoom = preload("res://scenes/levels/healer_room.gd")
const CampGrid = preload("res://scenes/levels/camp_grid.gd")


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
