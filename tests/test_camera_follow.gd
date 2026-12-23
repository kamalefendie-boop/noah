extends GutTest
## Камера — только показ (#17). Управление и проекция проверяются на сцене лагеря.

const TEST_SETTINGS: String = "user://test_camera_follow.json"
var _camp: Node3D
var _camera: Camera3D
var _follow: CameraFollow
var _view: WorldView


func before_each() -> void:
	TestKit.reset()
	SaveFile.remove_all(TEST_SETTINGS)
	Settings.load_from(TEST_SETTINGS)
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	Settings.camera_lead = true  # по умолчанию выключено (#503), сам сдвиг проверяем здесь
	_camp = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	viewport.add_child(_camp)
	_camera = _camp.get("_camera")
	_follow = _camp.get_node("CameraFollow")
	_view = _camp.get("_view")
	WorldState.path.clear()
	WorldState.noah_dir = 0
	_camera.position = _view.noah.position + _camera.basis.z * _camp.CAMERA_DISTANCE
	_follow._process(0.0)


func after_each() -> void:
	Clock.running = false
	# Дать сцене добавить отложенные элементы интерфейса до освобождения viewport.
	_camp.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().process_frame
	LoopManager.booted = false
	SaveFile.remove_all(TEST_SETTINGS)
	Settings.load_from(TestKit.SETTINGS)


func _drag(by: Vector2) -> void:
	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_MIDDLE
	press.pressed = true
	_follow._unhandled_input(press)
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = Vector2(576, 324)
	motion.relative = by
	motion.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	_follow._unhandled_input(motion)
	press.pressed = false
	_follow._unhandled_input(press)
	_follow._process(0.016)


func _home(shift: bool = false) -> void:
	var key: InputEventKey = InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_HOME
	key.shift_pressed = shift
	_follow._unhandled_input(key)


func _center() -> Vector2:
	return CameraFollow.ground_at(_camera, Vector2(576, 324))


func _hero() -> Vector2:
	return Vector2(_view.noah.position.x, _view.noah.position.z)


func test_game_camera_fixed_pitch_and_yaw() -> void:
	assert_eq(_camera.size, 7.0)
	assert_eq(_camera.projection, Camera3D.PROJECTION_ORTHOGONAL)
	assert_true(_camera.rotation_degrees.is_equal_approx(Vector3(-50.0, 45.0, 0.0)))


func test_held_direction_and_half_turn_pass_through_noah() -> void:
	var east: Vector2 = _follow.advance_lead(0.6, Vector2.RIGHT, true)
	assert_between(east.x, 2.0, 3.0)
	assert_eq(_follow.advance_lead(0.8, Vector2.RIGHT.rotated(deg_to_rad(30.0)), true), east)
	assert_eq(_follow.advance_lead(0.05, Vector2.LEFT, true), east)
	assert_eq(_follow.advance_lead(0.1, Vector2.RIGHT, true), east)
	var previous: Vector2 = east
	var closest: float = east.length()
	for i: int in range(55):
		var current: Vector2 = _follow.advance_lead(0.01, Vector2.LEFT, true)
		closest = minf(closest, current.length())
		assert_eq(current.y, 0.0)
		assert_lte(current.x, previous.x)
		assert_lt(current.distance_to(previous), 0.25)
		previous = current
	assert_lt(closest, 0.15)
	assert_almost_eq(previous, -east, Vector2.ONE * 0.001)


func test_moving_uses_path_and_standing_uses_look() -> void:
	WorldState.noah_dir = 2
	WorldState.path.append(WorldState.noah_cell() + Vector2i.RIGHT)
	_follow._process(1.0)
	assert_gt((_center() - _hero()).x, 1.9)
	WorldState.path.clear()
	WorldState.sneak = true
	_follow._process(1.0)
	assert_gt((_center() - _hero()).y, 1.9)
	assert_almost_eq(_center().x, _hero().x, 0.02)


func test_manual_pan_home_auto_return_and_map_edges() -> void:
	_follow._process(1.0)
	var start: Vector2 = _center()
	_drag(Vector2(95, 45))
	assert_gt(_center().distance_to(start), 1.0)
	_home()
	_follow._process(0.01)
	assert_gt(_center().distance_to(start), 0.5)
	_follow._process(0.8)
	assert_almost_eq(_center(), start, Vector2.ONE * 0.02)
	_drag(Vector2(10000, 10000))
	assert_true(Rect2(Vector2.ZERO, Vector2(ArcData.map_size())).grow(0.03).has_point(_center()))
	WorldState.path.append(WorldState.noah_cell() + Vector2i.RIGHT)
	_follow._process(1.0)
	assert_almost_eq(_center(), start, Vector2.ONE * 0.02)


func test_combat_has_no_lead_but_allows_manual_pan() -> void:
	_follow._process(1.0)
	WorldState.combat = {"turn": 1}
	_follow._process(1.0)
	assert_almost_eq(_center(), _hero(), Vector2.ONE * 0.02)
	_drag(Vector2(140, 0))
	assert_gt(_center().distance_to(_hero()), 1.0)
	_home()
	_follow._process(1.0)
	assert_almost_eq(_center(), _hero(), Vector2.ONE * 0.02)
	WorldState.combat.clear()


func test_setting_survives_reload_and_does_not_change_world() -> void:
	var fingerprint: String = WorldState.fingerprint()
	assert_true(Settings.camera_lead)
	Settings.wasd = true
	Settings.test_build = true
	_home(true)
	Settings.test_build = false
	Settings.load_from(TEST_SETTINGS)
	assert_false(Settings.camera_lead)
	assert_false(Settings.test_build, "тестовая сборка в настройках не хранится (В10)")
	assert_true(Settings.wasd)
	_follow._process(1.0)
	assert_almost_eq(_center(), _hero(), Vector2.ONE * 0.02)
	_drag(Vector2(90, -60))
	_home()
	assert_eq(WorldState.fingerprint(), fingerprint)


func test_clicks_and_pixel_alignment_at_three_zooms() -> void:
	var cell: Vector2i = WorldState.noah_cell() + Vector2i(1, 1)
	for zoom: float in [7.0, 11.0, 13.0]:
		_camera.size = zoom
		_home()
		_follow._process(1.0)
		var before: Vector2 = _camera.unproject_position(WorldView.cell_center(cell))
		_drag(Vector2(75, -43))
		var screen: Vector2 = _camera.unproject_position(WorldView.cell_center(cell))
		assert_almost_eq(screen - before, Vector2(75, -43), Vector2.ONE * 0.01)
		assert_eq(_camp._cell_under(screen), cell)
		_home()
		for i: int in range(15):
			_follow._process(0.016)
			var origin: Vector2 = _camera.unproject_position(Vector3.ZERO)
			assert_almost_eq(origin, origin.round(), Vector2.ONE * 0.002)
			assert_eq(_camp._cell_under(_camera.unproject_position(WorldView.cell_center(cell))), cell)


func test_pause_blocks_drag_and_rebuilding_forgets_pan() -> void:
	_follow._process(1.0)
	var start: Vector2 = _center()
	_camp._hud.show_journal_page("Настройки")
	_drag(Vector2(130, 40))
	assert_almost_eq(_center(), start, Vector2.ONE * 0.02)
	_camp._hud.toggle_journal()
	_drag(Vector2(130, 40))
	assert_gt(_center().distance_to(start), 1.0)
	_camp._rebuild_view()
	_view = _camp.get("_view")
	_follow._process(0.0)
	assert_false(_camp._camera_panned)
	assert_almost_eq(_center(), _hero(), Vector2.ONE * 0.02)


func test_manual_pan_does_not_turn_noah_and_yields_to_prologue() -> void:
	Clock.running = false
	_drag(Vector2(160, 0))
	assert_true(_camp._camera_panned)
	World.clear_queue()
	_camp._update_look()
	assert_true(World.queue.is_empty(), "осмотр карты не посылает команд взгляда")
	assert_true(Prologue.active())
	var cell: Vector2i = WorldState.noah_cell() + Vector2i(2, 1)
	var shot: PrologueView = _camp._prologue
	ArcData.overlay["prologue.json"] = {"focus": [{"id": "far", "cell": [cell.x, cell.y], "seconds": 2.0, "done": ["wounded"]}]}
	var errors: Array[String] = []
	Prologue.load_arc(errors)
	ArcData.overlay.erase("prologue.json")
	assert_eq(errors, [] as Array[String])
	shot.refresh()
	shot.go()
	_follow._process(PrologueView.TRAVEL)
	_camp._process(PrologueView.TRAVEL)
	assert_false(_camp._camera_panned)
	assert_almost_eq(_center(), Vector2(cell) + Vector2(0.5, 0.5), Vector2.ONE * 0.02)
	_drag(Vector2(-200, 50))
	assert_false(_camp._camera_panned)
	_follow._process(3.0)
	_camp._process(3.0)
	assert_false(shot.showing())
	assert_almost_eq(_center(), _hero(), Vector2.ONE * 0.02)


func test_attention_points_to_the_same_person_after_pan() -> void:
	var people: Dictionary = _view.get("_people")
	var who: String = str(people.keys()[0])
	for code: String in people:
		(people[code]["node"] as Node3D).visible = (code == who)
	var person: Node3D = people[who]["node"]
	WorldState.npcs[who]["out"] = ""
	WorldState.npcs[who]["chase"] = WorldState.step + 1
	person.global_position = _view.noah.global_position + Vector3.RIGHT
	var frame: Rect2 = Rect2(26, 26, 1100, 512)
	var before: Array[Dictionary] = _view.attention_marks(_camera, frame)
	assert_eq(before.size(), 1)
	if not before.is_empty():
		assert_false(before[0]["edge"])
	_drag(Vector2(720, 0))
	var after: Array[Dictionary] = _view.attention_marks(_camera, frame)
	assert_eq(after.size(), 1)
	if not after.is_empty():
		var projection: Vector2 = _camera.unproject_position(person.global_position + Vector3(0, 1.6, 0))
		assert_true(after[0]["edge"])
		assert_eq(after[0]["pos"].x, frame.end.x)
		assert_eq(after[0]["dir"], (projection - frame.get_center()).normalized())


func test_follow_smooths_a_step_and_keeps_subpixel_motion() -> void:
	Settings.camera_lead = false
	var start: Vector2 = _center()
	_view.noah.position.x += 1.0
	_camera.position = _view.noah.position + _camera.basis.z * _camp.CAMERA_DISTANCE
	_follow._process(0.016)
	assert_gt(_center().x, start.x)
	assert_lt(_center().x, _hero().x)
	_follow._process(1.0)
	assert_almost_eq(_center(), _hero(), Vector2.ONE * 0.02)
	var origin: Vector2 = _camera.unproject_position(Vector3.ZERO)
	for i: int in range(80):
		_view.noah.position.x += 0.001
		_camera.position = _view.noah.position + _camera.basis.z * _camp.CAMERA_DISTANCE
		_follow._process(0.016)
		var projected: Vector2 = _camera.unproject_position(Vector3.ZERO)
		assert_almost_eq(projected, projected.round(), Vector2.ONE * 0.002)
	assert_gt(_camera.unproject_position(Vector3.ZERO).distance_to(origin), 1.0)
