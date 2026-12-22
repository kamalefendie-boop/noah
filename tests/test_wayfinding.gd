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
	assert_eq(Wayfinding.place_at(cell, ArcData.zones(), rects), LifeWords.place_of(cell.x, cell.y))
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


## Отдельный вьюпорт изолирует мышь лагеря от панели GUT.
func _camp() -> Node3D:
	TestKit.reset()
	World.step()
	assert_true(LoopManager.save())
	var window: SubViewport = SubViewport.new()
	window.size = Vector2i(1152, 648)
	window.own_world_3d = true
	add_child_autofree(window)
	var camp: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	window.add_child(camp)
	Clock.running = false
	camp.set_process(false)
	camp._update_player_view()
	camp._camera.position = camp._view.noah.position + camp._camera.global_basis.z * camp.CAMERA_DISTANCE
	return camp


func after_each() -> void:
	Clock.running = false
	LoopManager.booted = false
	# Контейнеры интерфейса снимают старые дочерние узлы через queue_free().
	await wait_process_frames(2)


func _button(hud: Hud, id: String) -> Button:
	for i: int in range(hud._buttons.size()):
		if hud._buttons[i]["id"] == id:
			return hud.buttons_box.get_child(i) as Button
	return null


func test_places_fit_between_hero_and_speech() -> void:
	var frame: Rect2 = Rect2(10, 50, 340, 300)
	var taken: Array[Rect2] = [Rect2(150, 160, 60, 90), Rect2(30, 100, 300, 60)]
	for i: int in range(3):
		var next: Rect2 = Wayfinding.label_rect(Vector2(180, 190), Vector2(100, 20), frame, taken)
		assert_true(frame.encloses(next))
		for previous: Rect2 in taken:
			assert_false(next.intersects(previous))
		taken.append(next)


func test_errand_flag_contour_and_alt_follow_the_camera() -> void:
	var camp: Node3D = _camp()
	var camera: Camera3D = camp._camera
	var places: Wayfinding = camp._places
	var rects: Dictionary = Rules.ctx()["zone_rects"]
	var area: Rect2i = Wayfinding.errand_area(WorldState.errand, Errands.current(), rects)
	assert_true(area.has_area())
	camera.position = Wayfinding.ground_center(area) + camera.global_basis.z * camp.CAMERA_DISTANCE
	var frame: Rect2 = Rect2(26, 26, 1100, 512)
	camp._view.hover_cell = area.get_center()
	camp._update_wayfinding(null, frame)
	assert_true(places._outline.is_empty())
	assert_true(places._labels.is_empty(), "название места за курсором не ездит (#503)")
	camp._view.inspect_all = true
	camp._update_wayfinding(camp._errand_label, frame)
	assert_eq(places._outline, Wayfinding.zone_outline(area, camera))
	assert_false(places._labels.is_empty())
	camera.h_offset = 30.0
	camp._update_edge_people()
	var flags: Array = camp._edge_people.marks.filter(func(m: Dictionary) -> bool: return m["mark"] == "⚑")
	assert_eq(flags.size(), 1)
	WorldState.errand["status"] = "done"
	camp._update_edge_people()
	assert_true(camp._edge_people.marks.all(func(m: Dictionary) -> bool: return m["mark"] != "⚑"))
	assert_true(places._outline.is_empty())


func test_action_focus_both_directions_without_changing_the_world() -> void:
	var camp: Node3D = _camp()
	var view: WorldView = camp._view
	var hud: Hud = camp._hud
	var cell: Vector2i = Actions.object_cells["wine_barrel"]
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	hud._refresh_buttons()
	var btn: Button = _button(hud, "take_wine")
	assert_not_null(btn)
	if btn == null:
		return
	var before: String = WorldState.fingerprint()
	var body: MeshInstance3D = view._object_bodies["wine_barrel"]
	var frame: Rect2 = Rect2(26, 26, 1100, 512)
	camp._service.push(camp.RUN_HINT)
	camp._update_wayfinding(btn, frame)
	assert_true(camp._service.text.is_empty())
	assert_not_null(body.material_overlay)
	view.focus_light("wine_barrel", cell)
	camp._update_wayfinding(btn, frame)
	assert_eq(body.material_overlay, view._focus_glow)
	view.focus_light("", Vector2i.ZERO)
	camp._update_wayfinding(btn, frame)
	assert_eq(body.material_overlay, view._button_light)
	view._pointed = body
	camp._update_wayfinding(null, frame)
	assert_null(body.material_overlay)
	assert_true(btn.has_theme_color_override("font_color"))
	view._pointed = null
	view.hover_cell = Vector2i(-1, -1)
	camp._update_wayfinding(null, frame)
	assert_false(btn.has_theme_color_override("font_color"))
	camp._update_wayfinding(btn, frame)
	assert_not_null(body.material_overlay)
	hud.journal.show()
	camp._update_edge_people()
	assert_null(body.material_overlay)
	assert_false(camp._places.visible)
	assert_eq(WorldState.fingerprint(), before)


func test_open_lead_marks_the_existing_action() -> void:
	var camp: Node3D = _camp()
	var area: Rect2i = Rules.ctx()["zone_rects"]["woodpile"]
	WorldState.noah_x = area.position.x
	WorldState.noah_y = area.position.y
	camp._hud._refresh_buttons()
	var btn: Button = _button(camp._hud, "look_woodpile")
	assert_not_null(btn)
	if btn != null:
		assert_string_contains(btn.text, Hud.LEAD_MARK)
		assert_string_contains(btn.text, str(Actions.actions["look_woodpile"]["label"]))
		var frame: Rect2 = Rect2(26, 26, 1100, 512)
		camp._update_wayfinding(btn, frame)
		assert_eq(camp._places._outline, Wayfinding.zone_outline(area, camp._camera))
		camp._view._pointed = null
		camp._view.hover_cell = area.get_center()
		camp._update_wayfinding(null, frame)
		assert_true(btn.has_theme_color_override("font_color"))


func test_queued_speech_follows_the_visible_speaker_only() -> void:
	var camp: Node3D = _camp()
	var view: WorldView = camp._view
	var line: Label = camp._subtitle
	var frame: Rect2 = Rect2(26, 26, 1100, 512)
	var first: Node3D = view._people["sivy"]["node"]
	var second: Node3D = view._people["yon"]["node"]
	var origin: Vector2i = WorldState.person_cell("yon")
	first.position = view.noah.position
	camp._camera.position = first.position + camp._camera.global_basis.z * camp.CAMERA_DISTANCE
	first.show()
	second.hide()
	Perception.overheard.emit("sivy", "Раз")
	Perception.overheard.emit("yon", "Длинная строка у края. ".repeat(6))
	camp._update_wayfinding(null, frame)
	assert_eq(line.text, "«Раз»")
	assert_false(camp._places._heard)
	assert_ne(line.get_parent(), camp._messages)
	var start: Vector2 = line.position
	first.position += camp._camera.global_basis.x
	camp._update_wayfinding(null, frame)
	assert_gt(line.position.x, start.x)
	# При размере 7 над головой может не хватить места. Проверяем
	# обход говорящего и границы, затем прежнее расположение при 11.
	assert_eq(camp._camera.size, 7.0)
	assert_true(frame.grow(1).encloses(line.get_rect()))
	assert_false(line.get_rect().grow(10).has_point(camp._places._speaker_tip))
	camp._camera.size = 11.0
	camp._update_wayfinding(null, frame)
	assert_gt(camp._places._speaker_tip.y, line.get_rect().end.y)
	camp._camera.h_offset = 30.0
	camp._update_wayfinding(null, frame)
	assert_true(camp._places._heard)
	camp._camera.h_offset = 0.0
	WorldState.npcs["yon"]["x"] += 3
	camp._subtitle.tick(3.0)
	camp._update_wayfinding(null, frame)
	await wait_process_frames(2)
	camp._update_wayfinding(null, frame)
	assert_true(camp._places._heard)
	assert_eq(camp._subtitle.source, origin, "не следим за перемещением невидимого человека")
	assert_eq(camp._places._wave, camp._camera.unproject_position(WorldView.cell_center(origin)).clamp(frame.position, frame.end))
	assert_false(line.text.contains(ArcData.npc_name("yon")))
	assert_true(frame.grow(1).encloses(line.get_rect()))
	camp._subtitle.clear()
	camp._update_wayfinding(null, frame)
	assert_false(camp._places._heard)
