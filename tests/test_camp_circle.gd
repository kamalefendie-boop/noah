extends GutTest
const Sight = preload("res://scenes/exploration/camp_sight.gd")
const Menu = preload("res://scenes/exploration/person_menu.gd")
const Camp = preload("res://scenes/levels/live_camp.gd")
const LEVEL = preload("res://scenes/levels/live_camp.tscn")


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	Clock.running = false
	LoopManager.booted = false
	SessionLog.stop()
	TestKit.reset()
	Thoughts.clear()


func _field(at: Vector2i, hour: int = 12) -> void:
	var map := ArcData.map()
	map.painted_camp = true
	ArcData.overlay["map.json"] = map
	Grid.build()
	WorldState.step = Clock.time_to_step(2,hour,0)
	WorldState.noah_woke_at = WorldState.step
	WorldState.noah_fed_at = WorldState.step
	WorldState.noah_x = at.x
	WorldState.noah_y = at.y
	WorldState.noah_dir = 0


func _place(cell: Vector2i) -> void:
	var n: Dictionary = WorldState.npcs.yon
	n.x = cell.x
	n.y = cell.y
	n.path.clear()
	n.out = ""
	n.states.awake = 1


func test_all_directions_without_changing_perception() -> void:
	var here := Vector2i(20,30)
	_field(here)
	assert_true(Sight.active())
	for d: Vector2i in WorldState.DIRS:
		_place(here + d * 2)
		for heading: int in 8:
			WorldState.noah_dir = heading
			assert_true(Sight.person("yon"))
			assert_true(Menu.in_sight("yon"))
	_place(here + Vector2i.LEFT)
	WorldState.noah_dir = 0
	var before := WorldState.fingerprint()
	assert_true(StealthOverlay.visible_cells(["noah"]).has(here + Vector2i.LEFT))
	assert_false(Perception.can_see("noah","yon"))
	assert_false(Perception.noah_sees_cell(here + Vector2i.LEFT))
	assert_eq(before, WorldState.fingerprint())
	WorldState.npcs.yon.out = "gone"
	assert_false(Sight.person("yon"))


func test_wall_closed_corner_and_bush() -> void:
	var here := Vector2i(20,30)
	_field(here)
	_place(here + Vector2i.LEFT * 2)
	assert_true(Sight.person("yon"))
	Grid.astar.set_point_solid(here + Vector2i.LEFT)
	assert_false(Sight.person("yon"))
	assert_false(Menu.in_sight("yon"))
	Grid.astar.set_point_solid(here + Vector2i.UP)
	_place(here + Vector2i(-1,-1))
	assert_false(Sight.person("yon"))
	var bush := here + Vector2i.RIGHT * 4
	var map := ArcData.map()
	map.bush_cells = [bush]
	ArcData.overlay["map.json"] = map
	Grid.build()
	_place(bush)
	assert_true(Grid.in_bush(bush))
	assert_false(Sight.person("yon"))
	assert_false(Sight.fading(bush))


func test_night_light_and_radius_behind_noah() -> void:
	var here := Vector2i(32,5)
	_field(here,23)
	WorldState.noah_dir = 6
	var lit := Vector2i(34,13)
	_place(lit)
	assert_eq(Senses.light_at(lit),Senses.BRIGHT)
	assert_true(Sight.person("yon"))
	assert_false(Perception.can_see("noah","yon"))
	WorldState.objects.lantern_post = "out"
	assert_false(Sight.person("yon"))
	assert_false(Sight.fading(lit))
	assert_false(StealthOverlay.visible_cells(["noah"]).has(lit))


func test_same_heading_switches_immediately_to_sneak_and_fight() -> void:
	var here := Vector2i(20,30)
	_field(here)
	var back := here + Vector2i.LEFT * 2
	_place(back)
	assert_true(Sight.person("yon"))
	var free_key := Sight.key()
	WorldState.sneak = true
	assert_ne(Sight.key(),free_key)
	assert_false(Sight.person("yon"))
	assert_false(Menu.in_sight("yon"))
	assert_false(StealthOverlay.visible_cells(["noah"]).has(back))
	WorldState.sneak = false
	WorldState.hidden = true
	assert_false(Sight.person("yon"))
	WorldState.hidden = false
	WorldState.combat = {"units":{}}
	assert_false(Sight.person("yon"))
	assert_false(StealthOverlay.visible_cells(["noah"]).has(back))
	WorldState.combat = {}
	assert_true(Sight.person("yon"))


func test_camp_hover_and_fade_cancel_on_sneak() -> void:
	var game: Camp = LEVEL.instantiate()
	game.profile = TestKit.run_path("circle/")
	add_child_autofree(game)
	Clock.running = false
	var view := game.view()
	var here := Vector2i(67,88)
	WorldState.noah_x = here.x
	WorldState.noah_y = here.y
	WorldState.noah_dir = 6
	WorldState.step = Clock.time_to_step(2,23,0)
	WorldState.noah_woke_at = WorldState.step
	WorldState.noah_fed_at = WorldState.step
	var back := here + Vector2i.DOWN * 2
	_place(back)
	view._update_people()
	var item: Dictionary = view._people.yon
	assert_true(Sight.active())
	assert_true(item.node.visible)
	var camera := game.camera()
	camera.position = item.node.position + camera.global_basis.z * 16.
	camera.force_update_transform()
	var pixel := camera.unproject_position(item.body.global_position)
	assert_eq(view.pick_at(camera,pixel).person,"yon")
	WorldState.sneak = true
	assert_ne(view.pick_at(camera,pixel).person,"yon")
	assert_false(item.node.visible)
	WorldState.sneak = false
	assert_eq(view.pick_at(camera,pixel).person,"yon")
	# За пределами фонарей в темноте видно на три клетки.
	WorldState.noah_x = 66
	WorldState.noah_y = 84
	WorldState.noah_dir = 0
	_place(Vector2i(63,84))
	view._update_people()
	assert_true(item.node.visible)
	_place(Vector2i(62,84))
	view._update_people()
	assert_true(item.has("sight_fade"))
	assert_false(view._pickable.has(item.body))
	assert_null(view.visible_speaker("yon"))
	WorldState.sneak = true
	view._update_people()
	assert_false(item.has("sight_fade"))
	assert_false(item.node.visible)
	assert_eq(view._pickable.count(item.body),1)


func test_story_map_enables_circle_without_test_overlay() -> void:
	TestKit.reset(12345, true)
	assert_true(Grid.painted_camp)
	assert_true(Sight.active())


func test_boundary_reentry_and_expiry() -> void:
	var game: Camp = LEVEL.instantiate()
	game.profile = TestKit.run_path("circle_boundary/")
	add_child_autofree(game)
	Clock.running = false
	WorldState.step = Clock.time_to_step(2,23,0)
	WorldState.noah_woke_at = WorldState.step
	WorldState.noah_fed_at = WorldState.step
	WorldState.noah_x = 66
	WorldState.noah_y = 84
	WorldState.noah_dir = 0
	var view := game.view()
	var p: Dictionary = view._people.yon
	for pass_id: int in 2:
		_place(Vector2i(63,84))
		view._update_people()
		assert_true(p.node.visible)
		assert_true(p.body.visible)
		assert_eq(view._pickable.count(p.body),1)
		var last: Vector3 = p.node.position
		_place(Vector2i(62,84))
		view._update_people()
		assert_true(p.has("sight_fade"))
		assert_eq(p.node.position,last)
		assert_false(p.body.visible)
		if pass_id == 1 and p.has("sight_fade"):
			var fade: Tween = p.sight_fade
			fade.custom_step(.4)
			view._update_people()
			assert_false(p.node.visible)
			assert_false(p.has("sight_fade"))
			assert_eq(view._pickable.count(p.body),1)
