extends GutTest
## Подсказки местности (#23). Мир не нужен для проверки геометрии кадра.


func test_errand_uses_the_target_not_a_pass_zone() -> void:
	var areas: Dictionary = {"pass": Rect2i(0, 0, 20, 20), "goal": Rect2i(3, 8, 4, 3)}
	var errand: Dictionary = {"id": "job", "target": "goal", "zones": ["pass"]}
	var state: Dictionary = {"id": "job", "status": "active"}
	var area: Rect2i = Wayfinding.errand_area(state, errand, areas)
	assert_eq(area, areas["goal"])
	assert_eq(Wayfinding.ground_center(area), Vector3(5.0, 0.0, 9.5))
	assert_eq(Wayfinding.errand_area(state, {}, areas), Rect2i())
	assert_eq(Wayfinding.errand_area(state, errand, {}), Rect2i())
	assert_eq(Wayfinding.errand_area({}, errand, areas), Rect2i())
	for status: String in ["done", "abandoned"]:
		state["status"] = status
		assert_eq(Wayfinding.errand_area(state, errand, areas), Rect2i())
	assert_eq(Wayfinding.errand_area({"id": "old", "status": "active"}, errand, areas), Rect2i())


func test_mark_follows_projection_and_stays_above_the_hud() -> void:
	var frame: Rect2 = Rect2(20, 20, 960, 480)
	var center: Vector2 = Vector2(500, 300)
	var mark: Dictionary = Wayfinding.errand_mark(Vector2(1300, 500), center, frame)
	assert_eq(mark["pos"], Vector2(980, 420))
	assert_almost_eq(mark["dir"], Vector2(4, 1).normalized(), Vector2.ONE * 0.0001)
	assert_true(mark["edge"])
	assert_ne(mark["mark"], "")
	assert_false(mark["enemy"])
	assert_false(mark["alert"])
	mark = Wayfinding.errand_mark(Vector2(300, 700), center, frame)
	assert_eq(mark["pos"], Vector2(400, 500))
	# После отвода камеры проекция цели попала в кадр, затем вышла через левый край.
	assert_eq(Wayfinding.errand_mark(Vector2(600, 400), center, frame), {})
	assert_eq(Wayfinding.errand_mark(center, center, frame), {})
	assert_eq(Wayfinding.errand_mark(Vector2(-100, 300), center, frame)["pos"], Vector2(20, 300))
	assert_eq(Wayfinding.errand_mark(Vector2(500, -20), center, frame)["pos"], Vector2(500, 20))


func test_smallest_named_place_and_half_open_edges() -> void:
	var zones: Dictionary = {"large": {"label": "снаружи"}, "small": {"label": "внутри"},
			"empty": {"label": ""}, "other": {"label": "рядом"}}
	var rects: Dictionary = {"large": Rect2i(1, 2, 6, 4), "small": Rect2i(2, 2, 3, 2),
			"empty": Rect2i(2, 2, 1, 1), "other": Rect2i(3, 3, 3, 2)}
	assert_eq(Wayfinding.place_at(Vector2i(2, 2), zones, rects), "внутри")
	assert_eq(Wayfinding.place_at(Vector2i(3, 3), zones, rects), "внутри")
	assert_eq(Wayfinding.place_at(Vector2i(5, 2), zones, rects), "снаружи")
	assert_eq(Wayfinding.place_at(Vector2i(2, 4), zones, rects), "снаружи")
	assert_eq(Wayfinding.place_at(Vector2i(7, 2), zones, rects), "")


func test_lead_is_matched_by_code_including_collapsed_entries() -> void:
	var opened: Array[Dictionary] = [{"id": "a"}, {"id": "b"}, {"id": "c"}, {"id": "d"}]
	var action: Dictionary = {"lead": "d"}
	assert_true(Wayfinding.has_lead(action, opened))
	opened.pop_back()
	assert_false(Wayfinding.has_lead(action, opened))
	assert_false(Wayfinding.has_lead({}, opened))
	assert_false(Wayfinding.has_lead({"lead": ""}, opened))


func test_hover_distinguishes_people_and_objects_with_the_same_code() -> void:
	var actions: Dictionary = {"ask@a": {"kind": "npc", "target": "a"},
			"ask@b": {"kind": "npc", "target": "b"}, "give": {"kind": "serve", "target": "a"},
			"look": {"kind": "object", "target": "a"}, "rest": {"kind": "self", "target": ""}}
	assert_eq(Wayfinding.button_target("ask@a", actions), "npc:a")
	assert_eq(Wayfinding.button_target("ask@b", actions), "npc:b")
	assert_eq(Wayfinding.button_target("give", actions), "npc:a")
	assert_eq(Wayfinding.button_target("look", actions), "object:a")
	assert_eq(Wayfinding.button_target("b:follow:a", actions), "npc:a")
	assert_eq(Wayfinding.button_target("b:pick:a", actions), "")
	assert_eq(Wayfinding.button_target("rest", actions), "")


func test_speech_stays_in_frame_at_both_edges_and_below_the_top() -> void:
	var frame: Rect2 = Rect2(20, 20, 960, 480)
	var size: Vector2 = Vector2(300, 80)
	assert_eq(Wayfinding.speech_position(Vector2(400, 300), size, frame), Vector2(250, 220))
	assert_eq(Wayfinding.speech_position(Vector2(30, 50), size, frame), Vector2(20, 50))
	assert_eq(Wayfinding.speech_position(Vector2(970, 540), size, frame), Vector2(680, 420))


func test_errand_in_test_arc_matches_the_journal_without_changing_the_world() -> void:
	TestKit.reset()
	World.step()
	var before: String = WorldState.fingerprint()
	var rects: Dictionary = Rules.ctx()["zone_rects"]
	var area: Rect2i = Wayfinding.errand_area(WorldState.errand, Errands.current(), rects)
	assert_true(area.has_area())
	var cell: Vector2i = area.get_center()
	assert_eq(Wayfinding.place_at(cell, ArcData.zones(), rects), Hud._place_of(cell.x, cell.y))
	assert_eq(WorldState.fingerprint(), before)


func test_camera_pan_moves_outline_and_edge_mark_together() -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var camera: Camera3D = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 11.0
	camera.rotation_degrees = Vector3(-50, 45, 0)
	viewport.add_child(camera)
	camera.make_current()
	var area: Rect2i = Rect2i(8, 12, 5, 4)
	var frame: Rect2 = Rect2(26, 26, 1100, 512)
	var center: Vector2 = Vector2(viewport.size) / 2.0
	camera.position = Wayfinding.ground_center(area) + camera.basis.z * 40.0
	var outline: PackedVector2Array = Wayfinding.zone_outline(area, camera)
	assert_eq(outline.size(), 5)
	assert_eq(outline[0], outline[4])
	assert_almost_eq((outline[0] + outline[2]) / 2.0, center, Vector2.ONE * 0.01)
	assert_eq(Wayfinding.project_errand(area, camera, frame), {})
	camera.position += camera.basis.x * 30.0
	var mark: Dictionary = Wayfinding.project_errand(area, camera, frame)
	assert_false(mark.is_empty())
	if not mark.is_empty():
		var moved: PackedVector2Array = Wayfinding.zone_outline(area, camera)
		var direction: Vector2 = ((moved[0] + moved[2]) / 2.0 - center).normalized()
		assert_almost_eq(mark["dir"], direction, Vector2.ONE * 0.001)
		assert_almost_eq(mark["pos"], Vector2(frame.position.x, center.y), Vector2.ONE * 0.01)
	assert_true(Wayfinding.zone_outline(Rect2i(), camera).is_empty())
	assert_eq(Wayfinding.project_errand(Rect2i(), camera, frame), {})
