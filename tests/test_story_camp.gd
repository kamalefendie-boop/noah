extends GutTest
## Вход через меню и сверка сетки сюжетной карты с полигоном.
const Layout = preload("res://scenes/levels/camp_grid.gd")
const Camp = preload("res://scenes/levels/camp_world.gd")

class MainCamp extends "res://scenes/exploration/exploration.gd":
	func _ready() -> void:
		_show_start()


func after_each() -> void:
	World.skipping = false
	Clock.running = false
	LoopManager.booted = false
	SessionLog.stop()
	TestKit.reset()


func test_story_geometry_and_access() -> void:
	TestKit.reset(12345, true)
	assert_eq(World.data_errors.size(), 0)
	var layout := Layout.new()
	var map := ArcData.map()
	assert_eq(int(map.width), int(layout.terrain.width))
	assert_eq(int(map.height), int(layout.terrain.height))
	var painted: Variant = JSON.parse_string(JSON.stringify(layout.terrain.props))
	assert_true(map.props == painted, "препятствия совпадают с рисунком")
	assert_eq(map.bush_cells.size(), layout.terrain.bush_cells.size())
	for cell: Vector2i in layout.terrain.bush_cells:
		assert_true(Grid.in_bush(cell))
	for cell: Vector2i in layout.terrain.low_cells:
		assert_false(Grid.blocks_sight(cell))
	var origin := WorldState.noah_cell()
	assert_true(Grid.is_walkable(origin))
	for cell: Vector2i in Actions.object_cells.values():
		assert_false(Grid.astar.get_id_path(origin, cell).is_empty())


func test_story_start_from_menu() -> void:
	TestKit.reset(12345, true)
	var screen := SubViewport.new()
	screen.size = Vector2i(1280,720)
	screen.own_world_3d = true
	add_child_autofree(screen)
	var game := MainCamp.new()
	game.add_child(CameraFollow.new())
	screen.add_child(game)
	assert_null(game.view())
	for child: Node in game.get_children():
		if child is StartMenu:
			child.chosen.emit(true)
	Clock.running = false
	assert_true(LoopManager.booted)
	assert_true(Prologue.active())
	assert_true(game.view() is Camp)
	assert_true(game.camera().rotation_degrees.is_equal_approx(Vector3(-40, 45, 0)))
	assert_eq(game.camera().size, 11.0)
	assert_not_null(game.view().get_node_or_null("CampBackdrop"))
	var fill: DirectionalLight3D = game.view().get_node("FigureLight")
	assert_eq(fill.light_cull_mask & 1, 0)
	var lit := false
	for part: MeshInstance3D in game.view().noah.find_children("*", "MeshInstance3D", true, false):
		if part.layers & fill.light_cull_mask:
			lit = true
	assert_true(lit)
	for id: String in Actions.object_cells:
		assert_true(game.view()._object_bodies[id].has_node("Appearance"))
	assert_eq(game.find_children("*","Camera3D",true,false).size(), 1)
	assert_true(LoopManager.has_save_files())
