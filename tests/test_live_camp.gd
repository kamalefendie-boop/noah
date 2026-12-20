extends GutTest

const Camp = preload("res://scenes/levels/live_camp.gd")
const LEVEL: PackedScene = preload("res://scenes/levels/live_camp.tscn")


func after_each() -> void:
	Clock.running = false
	LoopManager.booted = false
	TestKit.reset()
	Thoughts.clear()


func test_paths_respect_the_painted_map_and_ford() -> void:
	TestKit.reset()
	var layout := Camp.Layout.new()
	ArcData.overlay["map.json"] = layout.terrain
	Grid.build()
	assert_eq(ArcData.map_size(), Vector2i(150, 140))
	assert_true(Grid.is_walkable(Vector2i(66, 88)))
	assert_false(Grid.is_walkable(Vector2i(55, 82)))
	assert_false(Grid.is_walkable(Vector2i(70, 107)))
	assert_true(Grid.is_walkable(Vector2i(83, 107)))
	assert_false(Grid.astar.get_id_path(Vector2i(66, 88), Vector2i(83, 112)).is_empty())
	for id: String in layout.config.stations:
		var at := Vector2i(layout.anchors[id])
		assert_eq(layout.footprint.get(at), id)
		assert_false(Grid.is_walkable(at))
		var goal := layout.approach(id, Vector2i(66, 88))
		assert_true(Grid.is_walkable(goal))
		assert_eq(Rules.dist(goal, at), 1)


func _click(game: Camp, id: String) -> void:
	var point: Vector2 = game.layout.anchors[id]
	var screen := game.camera().unproject_position(Vector3(point.x, .45, point.y))
	game._click(screen, false, "body")
	for tick: int in 60:
		World.step()
		if WorldState.path.is_empty() and World.queue.is_empty():
			break


func test_single_camera_walk_loot_and_fight() -> void:
	TestKit.reset()
	var game: Camp = LEVEL.instantiate()
	game.profile = TestKit.run_path("live/")
	add_child_autofree(game)
	Clock.running = false
	var view := game.view()
	var stage := view.get_node("CampBackdrop")
	assert_same(stage.get_node("Grass").hero, view.noah)
	assert_same(stage.get_node("Forest").hero, view.noah)
	assert_same(stage.get_node("Floor").camera, game.camera())
	assert_eq(game.find_children("*", "Camera3D", true, false).size(), 1)
	assert_eq(game.camera().size, 7.0)
	assert_true(view._target.mesh is TorusMesh)
	assert_true(view._stealth.soften_exploration)
	for part: MeshInstance3D in view.get_node("NoahLocator")._dressed:
		assert_false(part.mesh is PlaneMesh)
	assert_eq(WorldState.noah_cell(), Vector2i(66, 88))
	World.advance(4)
	assert_true(WorldState.combat.is_empty())
	_click(game, "big_fire")
	assert_true(WorldState.has_item("supper_bowl"))
	assert_true(WorldState.combat.is_empty())
	_click(game, "weapon_rack")
	assert_same(game.view(), view)
	assert_true(Combat.is_noah_turn())
	game._update_look()
	assert_eq(WorldState.noah_heading, 6)
	assert_true(Combat.can_throw("g_cutter"))
	assert_false(WorldState.combat.get("units", {}).has("g_spear"))
	assert_true(Rules.in_zone(WorldState.noah_cell(), "plaza"))
	game._submit("cthrow:g_cutter,body,hit")
	assert_eq(WorldState.items.knives, 3)
	assert_true(view.is_playing())
