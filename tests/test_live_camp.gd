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
	assert_false(Grid.is_walkable(Vector2i(69, 88)))
	assert_true(Perception.line_clear(Vector2i(68, 88), Vector2i(72, 88)))
	assert_false(Perception.line_clear(Vector2i(59, 83), Vector2i(50, 83)))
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


func test_meals_work_and_beds_follow_the_clock() -> void:
	TestKit.reset()
	var game: Camp = LEVEL.instantiate()
	game.profile = TestKit.run_path("household/")
	add_child_autofree(game)
	Clock.running = false
	Clock.paused = false
	var view := game.view() as Camp.CampWorld
	assert_eq(view.routines.size(), Schedules.codes.size())
	var occupied := {}
	var observed := {}
	for time: String in ["d2 10:30","d2 12:28","d2 19:30","d2 23:40"]:
		game.layout.config.start = time
		game.session._place_party()
		occupied.clear()
		view._update_people(1.)
		view._update_people(1.)
		for code: String in view.routines:
			var motion := view.routines[code]
			var person: Dictionary = view._people[code]
			var cell := WorldState.person_cell(code)
			if not motion.active:
				continue
			observed[motion.mode] = true
			assert_true(motion.props.visible)
			if motion.mode == "sleep" or motion.seated:
				assert_false(occupied.has(person.node.position))
				occupied[person.node.position] = true
				if motion.mode == "sleep":
					assert_true(view.beds.has(cell))
					assert_true(person.node.position.is_equal_approx(view.beds[cell].origin))
				else:
					assert_true(motion.seated)
			if motion.mode == "eat":
				assert_true(motion.seated)
				var sk: Skeleton3D = person.figure.skeleton
				person.node.show()
				motion._process_modification()
				var hips := motion.Pose.point(sk,"Hips")
				assert_almost_eq(hips.y,.52+.105*motion.size,.01)
				var tip := motion.props.hand_tool.position
				motion.phase += 1.8
				sk.reset_bone_poses()
				motion._process_modification()
				assert_gt(tip.distance_to(motion.props.hand_tool.position),.005)
				sk.reset_bone_poses()
	for activity: String in ["eat","cook","desk","sit","sleep"]:
		assert_true(observed.has(activity),activity)


func test_residents_can_reach_all_places_and_change_shifts() -> void:
	TestKit.reset()
	var session := Camp.Session.new()
	session.prepare(TestKit.run_path("routines/"))
	session.start()
	assert_eq(World.data_errors, [])
	var source: Dictionary = ArcData.load_json(session.roster.source + "schedules.json")
	assert_eq(Schedules.codes.size(), 13)
	var initial := {}
	for code: String in Schedules.codes:
		initial[code] = WorldState.person_cell(code)
	# Расстановка не должна зависеть от занятых клеток предыдущего дня.
	for i: int in Schedules.codes.size():
		var other: Vector2i = initial[Schedules.codes[(i + 1) % Schedules.codes.size()]]
		WorldState.npcs[Schedules.codes[i]].x = other.x
		WorldState.npcs[Schedules.codes[i]].y = other.y
	session.roster.settle()
	for code: String in Schedules.codes:
		assert_eq(WorldState.person_cell(code), initial[code])
		assert_eq(Schedules.entries[code].size(), source[code].size())
		assert_eq(WorldState.npcs[code].out, "")
	for zone: String in Schedules.spots:
		for cell: Vector2i in Schedules.spots[zone]:
			assert_true(Rules.in_zone(cell, zone), zone)
			assert_false(Grid.astar.get_id_path(WorldState.noah_cell(), cell).is_empty(), zone)
	var moved := {}
	var slept := {}
	var changed := {}
	var blocked := 0
	var doubled := 0
	var missing := 0
	var late := 0
	var since := {}
	for step: int in range(WorldState.step, WorldState.step + Clock.STEPS_PER_DAY):
		WorldState.step = step
		Schedules.on_step(step)
		Occupancy.separate()
		var occupied := {WorldState.noah_cell(): true}
		for code: String in Schedules.codes:
			var npc: Dictionary = WorldState.npcs[code]
			var cell := WorldState.person_cell(code)
			if not Grid.is_walkable(cell):
				blocked += 1
			if occupied.has(cell):
				doubled += 1
			occupied[cell] = true
			if npc.activity == "sleep" and npc.states.awake == 0:
				slept[code] = true
			if npc.entry < 0:
				continue
			var row: Dictionary = Schedules.entries[code][npc.entry]
			if changed.get(code, -1) != npc.entry:
				changed[code] = npc.entry
				since[code] = step
			if not npc.path.is_empty():
				moved[code] = true
				if step - since[code] > 45 * Clock.STEPS_PER_MINUTE:
					late += 1
			elif row.zone != Schedules.AT_NOAH and not Rules.in_zone(cell, row.zone):
				missing += 1
	assert_eq(blocked, 0)
	assert_eq(doubled, 0)
	assert_eq(missing, 0)
	assert_eq(late, 0)
	assert_eq(moved.size(), Schedules.codes.size())
	assert_gt(slept.size(), 0)
