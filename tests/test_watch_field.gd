extends GutTest
## Поле зрения (#39). Проверяем данные, которые получает шейдер, отдельно от цвета заливки.


func before_each() -> void:
	TestKit.reset()
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_woke_at = WorldState.step
	WorldState.noah_x = 17
	WorldState.noah_y = 15
	WorldState.noah_dir = 0
	WorldState.sneak = true
	for n: Dictionary in WorldState.npcs.values():
		n["out"] = "gone"
	_place("patrol_1", Vector2i(20, 15), 0)


func _place(who: String, cell: Vector2i, dir: int) -> void:
	var n: Dictionary = WorldState.npcs[who]
	n["x"] = cell.x
	n["y"] = cell.y
	n["dir"] = dir
	n["path"] = []
	n["states"]["awake"] = 1
	n["out"] = ""
	n["notice"] = 0
	n["chase"] = 0


func _mask(watchers: Array[String]) -> Image:
	return StealthOverlay.watch_mask(ArcData.map_size(), StealthOverlay.visible_cells(watchers))


func test_asymmetric_map_has_no_flipped_rows_or_bleeding() -> void:
	var cells: Dictionary[Vector2i, int] = {Vector2i(2, 0): 1, Vector2i(0, 1): 2}
	var mask: Image = StealthOverlay.watch_mask(Vector2i(3, 2), cells)
	assert_eq(mask.get_format(), Image.FORMAT_R8)
	assert_eq(mask.get_data(), PackedByteArray([0, 0, 128, 255, 0, 0]))
	assert_eq(StealthOverlay.watch_mask(Vector2i(3, 2), {}).get_data(), PackedByteArray([0, 0, 0, 0, 0, 0]))


func test_day_and_night_match_perception_in_every_cell() -> void:
	var origin: Vector2i = WorldState.person_cell("patrol_1")
	var dir: int = WorldState.person_dir("patrol_1")
	var size: Vector2i = ArcData.map_size()
	var daylight: PackedByteArray
	for hour: int in [12, 23]:
		WorldState.step = Clock.time_to_step(2, hour, 0)
		WorldState.noah_woke_at = WorldState.step
		var mask: PackedByteArray = _mask(["patrol_1"]).get_data()
		var expected: PackedByteArray = PackedByteArray()
		for y: int in range(size.y):
			for x: int in range(size.x):
				var cell: Vector2i = Vector2i(x, y)
				var seen: bool = Perception.can_see_cell(origin, dir, cell)
				if cell == WorldState.noah_cell():
					seen = Perception.can_see("patrol_1", "noah")
				expected.append((255 if Perception.in_center(origin, dir, cell) else 128) if seen else 0)
		assert_eq(mask, expected, "Поле зрения в %d часов" % hour)
		if hour == 12:
			daylight = mask
		else:
			assert_ne(mask, daylight, "При смене освещения поле обновилось")


func test_hover_isolates_one_observer_and_center_wins_over_edge() -> void:
	_place("yon", Vector2i(20, 17), 0)
	var view: WorldView = WorldView.new()
	add_child_autofree(view)
	var cell: Vector2i = Vector2i(22, 17)
	var all: Array[String] = view._watchers()
	assert_eq(all.size(), 2)
	assert_eq(_mask(all).get_pixelv(cell).r8, 255)
	all.reverse()
	assert_eq(_mask(all).get_pixelv(cell).r8, 255)
	view.hover_cell = WorldState.person_cell("patrol_1")
	assert_eq(view._watchers(), ["patrol_1"])
	assert_eq(_mask(view._watchers()).get_pixelv(cell).r8, 128)


func test_field_excludes_hidden_noah_and_cells_behind_cover() -> void:
	_place("patrol_1", Vector2i(20, 15), 4)
	var cell: Vector2i = WorldState.noah_cell()
	assert_eq(_mask(["patrol_1"]).get_pixelv(cell).r8, 255)
	WorldState.hidden = true
	assert_false(Perception.can_see("patrol_1", "noah"))
	assert_eq(_mask(["patrol_1"]).get_pixelv(cell).r8, 0)
	_place("patrol_1", Vector2i(10, 9), 2)
	assert_eq(_mask(["patrol_1"]).get_pixelv(Vector2i(10, 13)).r8, 0)


func test_attention_and_chase_are_separate_from_the_field() -> void:
	var n: Dictionary = WorldState.npcs["patrol_1"]
	var before: PackedByteArray = _mask(["patrol_1"]).get_data()
	assert_eq(Perception.notice_mark("patrol_1"), "")
	n["notice"] = Senses.notice_glance()
	assert_eq(Perception.notice_mark("patrol_1"), "?")
	assert_eq(_mask(["patrol_1"]).get_data(), before)
	n["chase"] = WorldState.step + 1
	assert_eq(Perception.notice_mark("patrol_1"), "!")
	assert_eq(_mask(["patrol_1"]).get_data(), before)


func test_material_reuses_mask_and_hides_when_no_one_watches() -> void:
	var overlay: StealthOverlay = StealthOverlay.new()
	add_child_autofree(overlay)
	var before: String = WorldState.fingerprint()
	var head: Dictionary = Head.to_dict()
	overlay.update_sight([])
	assert_false(overlay._watch.visible)
	overlay.update_sight(["patrol_1"])
	var field: ShaderMaterial = overlay._watch.material_override as ShaderMaterial
	var texture: ImageTexture = field.get_shader_parameter("sight")
	assert_true(overlay._watch.visible)
	assert_eq(texture.get_size(), Vector2(ArcData.map_size()))
	overlay.update_sight([])
	assert_false(overlay._watch.visible)
	overlay.update_sight(["patrol_1"])
	assert_true(overlay._watch.visible)
	assert_eq(field.get_shader_parameter("sight"), texture)
	assert_eq(WorldState.fingerprint(), before)
	assert_eq(Head.to_dict(), head)
	WorldState.sneak = false
	overlay.update_sight(["patrol_1"])
	assert_false(overlay._watch.visible)

func test_preview_follows_command_and_uses_the_visible_field() -> void:
	var cam: Camera3D = Camera3D.new()
	add_child_autofree(cam)
	cam.position = Vector3(20, 8, 25)
	cam.look_at(Vector3(20, 0, 15))
	var ui: Wayfinding = Wayfinding.new()
	add_child_autofree(ui)
	var dest: Vector2i = Vector2i(22, 15)
	var fp: String = WorldState.fingerprint()
	var mask: Dictionary[Vector2i, int] = StealthOverlay.visible_cells(["patrol_1"])
	ui.sneak_preview(cam, dest, mask)
	assert_true(ui.warning.contains("На виду"))
	assert_true(ui._levels.has(2))
	assert_eq(WorldState.fingerprint(), fp)
	Body.move_command("22,15", WorldState.step)
	assert_eq(ui._path, WorldState.path)
	var turn: Vector2i = Vector2i(17, 16)
	ui.sneak_preview(cam, turn, mask)
	Body.move_command("17,16", WorldState.step)
	assert_eq(ui._path, WorldState.path)
	ui.sneak_preview(cam, Vector2i(-1, -1), mask)
	assert_true(ui._trail.is_empty())
	assert_eq(ui.warning, "")
	WorldState.sneak = false
	ui.sneak_preview(cam, dest, mask)
	assert_true(ui._trail.is_empty())


func test_route_respects_skill_and_drops_lost_watchers() -> void:
	var field: StealthOverlay = StealthOverlay.new()
	add_child_autofree(field)
	Head.skills["stealth"] = 3
	field.update_sight(["patrol_1"])
	var expected: Dictionary[Vector2i, int] = field.sight.duplicate()
	assert_false(expected.is_empty())
	for x: int in range(21, 30):
		WorldState.noah_x = x
		assert_eq(expected.has(WorldState.noah_cell()), Perception.can_see("patrol_1", "noah"))
	field.update_sight([])
	assert_true(field.sight.is_empty())
	assert_false(field._watch.visible)


func test_suspicion_pulse_only_on_a_visible_transition() -> void:
	var view: WorldView = WorldView.new()
	add_child_autofree(view)
	Sfx.played.clear()
	Sfx._last_ms.erase("notice_pulse")
	var n: Dictionary = WorldState.npcs["patrol_1"]
	n.notice = Senses.notice_glance()
	view._update_people()
	assert_eq(Sfx.played.count("notice_pulse"), 1)
	Sfx._last_ms.erase("notice_pulse")
	view._update_people()
	assert_eq(Sfx.played.count("notice_pulse"), 1)
	n.notice = 0
	view._update_people()
	WorldState.noah_dir = 4
	n.notice = Senses.notice_glance()
	view._update_people()
	assert_eq(Sfx.played.count("notice_pulse"), 1)


func test_hearing_preview_uses_real_steps_and_only_visible_awake_people() -> void:
	var preview: WorldView.WatchFeedback = WorldView.WatchFeedback.new()
	var people: Array[String] = ["patrol_1", "yon"]
	_place("yon", Vector2i(15, 15), 0)
	var at: Vector2i = Vector2i(19, 15)
	preview.listen(at, false, false, people)
	assert_true(preview.listeners.is_empty(), "Крадётся бесшумно")
	preview.listen(at, true, false, people)
	assert_eq(preview.listeners, {"patrol_1": at}, "Бросок слышно, людей за спиной не выдаём")
	WorldState.sneak = false
	# #436: один и тот же маршрут днём разрешён, ночью шаги вызывают подозрение.
	assert_false(Perception.steps_heard_at(WorldState.noah_cell()))
	preview.listen(at, false, true, people)
	assert_true(preview.listeners.is_empty(), "На разрешённом участке шаги не привлекают внимания")
	WorldState.step = Clock.time_to_step(2, 23, 30)
	WorldState.noah_woke_at = WorldState.step
	assert_true(Perception.steps_heard_at(WorldState.noah_cell()))
	var before: String = WorldState.fingerprint()
	preview.listen(at, false, true, people)
	assert_true(preview.listeners.has("patrol_1"))
	assert_ne(preview.listeners.get("patrol_1"), at, "Шаг звучит при уходе с клетки")
	assert_eq(WorldState.fingerprint(), before)
	WorldState.npcs["patrol_1"]["states"]["awake"] = 0
	preview.listen(at, true, false, people)
	assert_true(preview.listeners.is_empty())


func test_search_only_follows_observed_noise_and_stops_with_the_task() -> void:
	var view: WorldView = WorldView.new()
	add_child_autofree(view)
	var guard: Dictionary = WorldState.npcs["patrol_1"]
	var at: Vector2i = Vector2i(21, 16)
	Perception.make_noise(at, Actions.STONE_NOISE, true, true)
	Perception._react_to_noises(WorldState.step)
	Perception.clear_step()
	assert_eq(view.feedback.state("patrol_1"), "noise")
	guard["x"] = at.x
	guard["y"] = at.y
	assert_eq(view.feedback.state("patrol_1"), "scan")
	guard["goto"] = [23, 16, WorldState.step + 100]
	view.feedback.advance(0.1)
	assert_eq(view.feedback.state("patrol_1"), "", "Новое поручение не выдаёт себя за поиск")


func test_glance_chase_and_search_at_last_seen_cell() -> void:
	var view: WorldView = WorldView.new()
	add_child_autofree(view)
	var guard: Dictionary = WorldState.npcs["patrol_1"]
	guard.notice = 1
	assert_eq(view.feedback.state("patrol_1"), "watch")
	guard.notice = Senses.notice_glance()
	assert_eq(view.feedback.state("patrol_1"), "glance")
	guard.notice = 0
	Perception._start_chase("patrol_1", "test", WorldState.step)
	assert_eq(view.feedback.state("patrol_1"), "chase")
	var last: Vector2i = WorldState.noah_cell()
	WorldState.noah_x -= 1
	Perception._chase("patrol_1", WorldState.step + 1)
	assert_eq(view.feedback.state("patrol_1"), "lost")
	view.feedback.advance(1.2)
	assert_eq(view.feedback.state("patrol_1"), "search")
	assert_eq(view.feedback.searches.get("patrol_1", {}).get("cell"), last)
	WorldState.noah_dir = 4
	view.feedback.advance(0.1)
	assert_true(view.feedback.searches.is_empty())


func test_stationary_guard_turns_toward_actual_gaze() -> void:
	var view: WorldView = WorldView.new()
	add_child_autofree(view)
	view._update_people(0.5)
	var model: Node3D = view._people["patrol_1"]["node"]
	assert_almost_eq(model.rotation.y, PI * 0.5, 0.01)
	WorldState.npcs["patrol_1"]["dir"] = 2
	view._update_people(0.05)
	assert_between(model.rotation.y, 0.1, 1.5)
	view._update_people(0.5)
	assert_almost_eq(model.rotation.y, 0.0, 0.01)


func test_stone_impact_only_sounds_on_a_successful_throw() -> void:
	Sfx.played.clear()
	WorldState.items["pockets"] = ["stone"]
	var cmd: String = Actions.stone_id(Vector2i(19, 15))
	assert_true(Actions.start(cmd, WorldState.step))
	assert_false(Actions.start(cmd, WorldState.step))
	assert_eq(Sfx.played.count("throw_stone"), 1)


func test_attention_replaces_only_the_duplicate_alert_glyph() -> void:
	var view: WorldView = WorldView.new()
	add_child_autofree(view)
	var guard: Dictionary = WorldState.npcs["patrol_1"]
	guard.states.alert = 1
	guard.notice = Senses.notice_glance()
	view._update_people()
	var bounds: Rect2 = Rect2(250, 300, 90, 170)
	var labels: WorldView.FigureLabels = view.figure_labels()
	labels._screen = Rect2(0, 0, 1280, 720)
	labels._place_glyphs(view._people["patrol_1"], bounds)
	assert_true(labels._glyph_rows.is_empty(), "Реакция уже видна")
	guard.notice = 0
	view._update_people()
	labels._place_glyphs(view._people["patrol_1"], bounds)
	assert_eq(labels._glyph_rows.size(), 1, "После реакции остаётся значок настороженности")
