extends GutTest
## Проверяем весь путь от координат во viewport до команды, которую получает мир.
const HERE: Vector2i = Vector2i(22, 18)
const PERSON: Vector2i = Vector2i(21, 18)
var _viewport: SubViewport
var _camp: Node3D
var _view: WorldView
var _camera: Camera3D


func before_each() -> void:
	TestKit.reset()
	LoopManager.save()  # Входим в лагерь с первой точки после обучения.
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1152, 648)
	_viewport.own_world_3d = true
	_viewport.handle_input_locally = true
	add_child(_viewport)
	_camp = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_viewport.add_child(_camp)
	Clock.running = false
	TestKit.start_at(ArcData.first_point_id())
	_view = _camp.get("_view")
	_camera = _camp.get("_camera")
	WorldState.path.clear()
	WorldState.noah_x = HERE.x
	WorldState.noah_y = HERE.y
	WorldState.noah_dir = WorldState.DIRS.find(PERSON - HERE)
	_place("yon", PERSON)
	_view._update_noah()
	_view._update_people()
	_camera.position = _view.noah.position + _camera.global_basis.z * _camp.CAMERA_DISTANCE
	_camera.force_update_transform()


func after_each() -> void:
	# Дать отложенным контролам лагеря войти в дерево до удаления viewport.
	_camp.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().process_frame
	await get_tree().process_frame
	_viewport.free()
	Clock.running = false
	LoopManager.booted = false
	SessionLog.stop()
	Thoughts.clear()


func _place(code: String, cell: Vector2i) -> void:
	var npc: Dictionary = WorldState.npcs[code]
	npc["x"] = cell.x
	npc["y"] = cell.y
	npc["path"] = []
	npc["out"] = ""


func test_fallen_enemy_stays_after_recovery_and_disappears_on_rollback() -> void:
	var before: Dictionary = WorldState.snapshot()
	var stock: int = WorldState.items.knives
	WorldState.npcs.yon.out = "gone"
	FallenState.of().bodies.append({"uid":"g_cutter", "battle":"goblin_ravine", "npc":"",
			"kind":"goblin", "armor":"none", "ai":"melee", "dir":0, "x":PERSON.x, "y":PERSON.y,
			"knives":[{"part":"leg", "side":0}, {"part":"body", "side":0}]})
	_view._update_people()
	_view.refresh()
	var body: MeshInstance3D = _view.fallen.entries[0].body
	var pixel: Vector2 = _camera.unproject_position(body.global_position)
	assert_eq(_view.pick_at(_camera, pixel).fallen, 0)
	assert_eq(_view._embedded.size(), 2)
	_camp._click(pixel, false, "body")
	World.apply_queued()
	_view.refresh()
	assert_eq(WorldState.items.knives, stock + 2)
	assert_true(_view._embedded.is_empty())
	assert_true(body.is_visible_in_tree())
	WorldState.restore(before)
	_view.refresh()
	assert_true(_view.fallen.entries.is_empty())
	assert_false(body.is_visible_in_tree())
	assert_eq(WorldState.items.knives, stock)


func _click(at: Vector2) -> Array:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	_viewport.push_input(motion, true)
	_camp._update_look()
	World.clear_queue()
	for pressed: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = at
		click.global_position = at
		_viewport.push_input(click, true)
	return World.queue.duplicate()


func _choose_talk(at: Vector2) -> Array:
	assert_true(_click(at).is_empty(), "сам щелчок не отправляет команду")
	assert_eq(_camp.menu.target, "yon")
	_camp.menu.digit_pressed(1)
	return World.queue.duplicate()


func _speaker_pixel(height: float) -> Vector2:
	var speaker: Node3D = _view._people["yon"]["node"]
	return _camera.unproject_position(speaker.global_position + Vector3.UP * height).round()


func test_upper_and_lower_pixels_choose_same_speaker() -> void:
	assert_true(Perception.can_see("noah", "yon"))
	var upper := _speaker_pixel(1.45)
	var lower := _speaker_pixel(0.25)
	assert_lt(upper.y, lower.y)
	for at: Vector2 in [upper, lower]:
		assert_eq(_choose_talk(at), ["talk:yon"], str(at))
		assert_eq(_view.hover_cell, PERSON, str(at))
	assert_false(_camp.get("_run_hint_shown"))


func test_stationary_and_walking_speaker_at_three_zooms_and_camera_offsets() -> void:
	var center: Vector3 = _camera.position
	var npc: Dictionary = WorldState.npcs["yon"]
	var root: Node3D = _view._people["yon"]["node"]
	var label: Label3D = _view._people["yon"]["label"]
	for walking: bool in [false, true]:
		if walking:
			npc["path"] = [[PERSON.x, PERSON.y - 1]]
			npc["move_started_step"] = WorldState.step - 3
			npc["next_cell_step"] = WorldState.step + 1
			_view._update_people()
			assert_almost_eq(root.position.z, PERSON.y - 0.25, 0.01)
		for zoom: float in [7.0, 11.0, 13.0]:
			_camera.size = zoom
			for amount: float in [1.0, 0.5, 0.0]:
				# Отвод камеры смещает проекцию, фокус меняет её положение.
				_camera.h_offset = 0.75 * amount
				_camera.v_offset = -0.25 * amount
				_camera.position = center + Vector3(-2.0, 0, 1.0) * amount
				_camera.force_update_transform()
				for height: float in [1.55, 0.85, 0.18]:
					var pixel: Vector2 = _camera.unproject_position(root.global_position + Vector3.UP * height)
					assert_eq(_choose_talk(pixel), ["talk:yon"], "%s, %s, %s" % [walking, zoom, height])
					assert_eq(_view.hover_cell, PERSON)
					_view._update_people()
					assert_string_contains(label.text, ArcData.npc_name("yon"))


func test_turn_before_next_frame_changes_visibility_for_input() -> void:
	var pixel := _speaker_pixel(1.0)
	WorldState.noah_dir = WorldState.DIRS.find(Vector2i.RIGHT)
	assert_false(Perception.can_see("noah", "yon"))
	assert_false(_click(pixel).has("talk:yon"))
	assert_false(_camp.menu.visible)
	WorldState.noah_dir = WorldState.DIRS.find(Vector2i.LEFT)
	assert_eq(_choose_talk(pixel), ["talk:yon"])


func test_overlap_selects_nearest_surface_and_ignores_hidden_figure() -> void:
	_place("sivy", PERSON + Vector2i.UP)
	_view._update_people()
	var rear: Node3D = _view._people["sivy"]["node"]
	var front: Node3D = _view._people["yon"]["node"]
	var pixel: Vector2 = _camera.unproject_position(front.global_position + Vector3.UP)
	rear.global_position = front.global_position - _camera.global_basis.z * 0.8
	assert_true(rear.is_visible_in_tree())
	assert_eq(_view.pick_at(_camera, pixel).person, "yon")
	rear.global_position = front.global_position + _camera.global_basis.z * 0.8
	assert_eq(_view.pick_at(_camera, pixel).person, "sivy")
	rear.visible = false
	assert_eq(_view.pick_at(_camera, pixel).person, "yon")
	front.visible = false
	assert_eq(_view.pick_at(_camera, pixel).person, "")
	assert_false(_click(pixel).has("talk:yon"))
	assert_false(_camp.menu.visible)


func test_gap_is_ground_even_on_the_speakers_cell() -> void:
	# Обе фигуры видимы. Луч через зазор пересекает клетку первой,
	# но не поверхность капсулы. По клетке нельзя «дотянуться» до разговора.
	_place("sivy", PERSON + Vector2i.UP)
	_view._update_people()
	var gap: Vector3 = WorldView.cell_center(PERSON) + Vector3(0.38, 0, -0.38)
	var pixel: Vector2 = _camera.unproject_position(gap)
	assert_eq(_click(pixel), ["move:21,18"])
	_view._update_people()
	var label: Label3D = _view._people["yon"]["label"]
	assert_false(label.text.contains(ArcData.npc_name("yon")))


func test_hud_consumes_click_above_speaker() -> void:
	var pixel := _speaker_pixel(1.0)
	assert_eq(_view.pick_at(_camera, pixel).person, "yon")
	var blocker: ColorRect = ColorRect.new()
	blocker.size = Vector2(50, 80)
	blocker.position = pixel - blocker.size * 0.5
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	_camp.get("_hud").add_child(blocker)
	assert_true(_click(pixel).is_empty())
	assert_eq(_viewport.gui_get_hovered_control(), blocker)
	assert_false(_camp.menu.visible)
	assert_false(_camp.get("_run_hint_shown"))
