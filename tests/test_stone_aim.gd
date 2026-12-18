extends GutTest
## Бросок камня прицелом (#357; решение автора 18.12): куда долетит — до stone_range, в передней половине,
## по прямой; щелчок по тёмной клетке — в ближайшую доступную; время в прицеле стоит; Esc — без броска.
## Двойной щелчок — бег; под дугой — только день; реплика невидимого знакомого — с именем.

const SETTINGS_PATH: String = "user://test_stone_aim_settings.json"
var _scene: Node3D
var _hud: Hud
var _view: WorldView


func before_each() -> void:
	TestKit.reset()
	Thoughts.clear()
	SaveFile.remove_all(SETTINGS_PATH)
	Settings.load_from(SETTINGS_PATH)
	assert_true(LoopManager.save())
	_scene = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(_scene)
	_hud = _scene.get("_hud")
	_view = _scene.get("_view")
	WorldState.items["pockets"] = ["stone"]
	World.clear_queue()


func after_each() -> void:
	Clock.running = false
	Clock.paused = false
	LoopManager.booted = false
	Thoughts.clear()
	SaveFile.remove_all(SETTINGS_PATH)
	Settings.load_from(TestKit.SETTINGS)


## Свободное место: Ной в центре открытого куска, смотрит вправо.
func _open_ground() -> void:
	for y: int in range(8, ArcData.map_size().y - 8):
		for x: int in range(8, ArcData.map_size().x - 8):
			var ok: bool = true
			for dy: int in range(-3, 4):
				for dx: int in range(-3, 4):
					if not Grid.is_walkable(Vector2i(x + dx, y + dy)):
						ok = false
			if ok:
				WorldState.noah_x = x
				WorldState.noah_y = y
				WorldState.noah_dir = 0
				return
	fail_test("нет открытого места")


func test_world_checks_range_and_line_aim_checks_cone() -> void:
	_open_ground()
	var at: Vector2i = WorldState.noah_cell()
	assert_true(Actions.stone_reach(at + Vector2i(3, 0)))
	assert_true(Actions.stone_reach(at + Vector2i(-2, 0)), "мир: конус — правило прицела, не мира (#362)")
	assert_false(Actions.stone_reach(at), "под ноги нельзя")
	assert_false(Actions.stone_reach(at + Vector2i(Actions.STONE_RANGE + 1, 0)), "дальше stone_range нельзя")
	var cells: Array[Vector2i] = Actions.stone_cells(0.0)  # тело смотрит по оси x
	assert_false(cells.is_empty())
	for c: Vector2i in cells:
		assert_true(Rules.dist(at, c) <= Actions.STONE_RANGE)
		assert_true(c.x > at.x, "только перед телом")
		assert_true(absi(c.y - at.y) <= ceili((c.x - at.x) * 1.74), "в конусе ±60°")
	assert_false(cells.has(at + Vector2i(0, 2)), "вбок нельзя")
	var behind: Vector2i = at + Vector2i(-2, 0)
	var landing: Vector2i = Actions.stone_landing(behind, cells)
	assert_eq(landing, at + Vector2i(1, 0), "за спиной — ближайшая в конусе, прямо перед Ноем")


func test_throw_into_cell_turns_noah_and_old_command_still_works() -> void:
	_open_ground()
	var at: Vector2i = WorldState.noah_cell()
	var target: Vector2i = at + Vector2i(0, 3)
	World.submit("action:" + Actions.stone_id(at + Vector2i(Actions.STONE_RANGE + 1, 0)))
	World.step()
	assert_true(WorldState.has_item("stone"), "дальше stone_range — команда не принята")
	World.submit("action:" + Actions.stone_id(target))
	World.step()
	assert_false(WorldState.has_item("stone"))
	assert_eq(WorldState.ground.size(), 1)
	assert_eq(Vector2i(int(WorldState.ground[0][0]), int(WorldState.ground[0][1])), target, "лежит там, куда целился")
	assert_eq(WorldState.noah_dir, Rules.dir_towards(at, target), "бросил — смотрит туда")
	assert_eq(Actions.stone_target("b:stone:3;x"), DeathMark.NO_CELL)


func test_aim_stops_time_escape_lowers_hand_click_throws() -> void:
	_open_ground()
	_scene._on_ticked()
	_hud._refresh_buttons()
	_hud.press_button_id("b:stone")
	assert_true(_scene.aiming, "кнопка включает прицел")
	assert_true(World.queue.is_empty(), "команды ещё нет")
	_scene._process(0.016)
	assert_true(Clock.paused, "в прицеле время стоит")
	var aim: StoneAim = _scene.get("_stone_aim")
	assert_true(aim.visible)
	var esc: InputEventKey = InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	_scene._unhandled_input(esc)
	assert_false(_scene.aiming, "Esc — опустить руку")
	assert_false(aim.visible)
	assert_true(World.queue.is_empty(), "без броска")
	assert_true(WorldState.has_item("stone"))
	_hud.press_button_id("b:stone")
	var at: Vector2i = WorldState.noah_cell()
	_view.hover_cell = at + Vector2i(-2, 0)  # за спиной — метка на ближайшей доступной
	var landing: Vector2i = _scene.aim_landing()
	assert_true(Actions.stone_reach(landing))
	_scene.throw_stone()
	assert_false(_scene.aiming)
	assert_eq(World.queue.size(), 1)
	assert_string_contains(str(World.queue[0]), Actions.stone_id(landing))


## Конус вокруг угла прицела; поворот за мышью — не дальше stone_turn от тела (#362).
func test_cone_and_turn_limit() -> void:
	assert_eq(Actions.STONE_CONE, 120)
	assert_eq(Actions.STONE_TURN, 30)
	assert_true(Actions.in_stone_cone(Vector2i(3, 0), 0.0))
	assert_true(Actions.in_stone_cone(Vector2i(1, 1), 0.0), "45° — в конусе")
	assert_false(Actions.in_stone_cone(Vector2i(1, 2), 0.0), "63° — вне")
	assert_false(Actions.in_stone_cone(Vector2i(-1, 0), 0.0), "за спину — вне")
	assert_almost_eq(Actions.aim_angle(0.0, deg_to_rad(20.0)), deg_to_rad(20.0), 0.001, "за мышью")
	assert_almost_eq(Actions.aim_angle(0.0, deg_to_rad(80.0)), deg_to_rad(30.0), 0.001, "не дальше 30°")
	assert_almost_eq(Actions.aim_angle(0.0, deg_to_rad(-170.0)), deg_to_rad(-30.0), 0.001, "за спину — край поворота")
	assert_true(Actions.in_stone_cone(Vector2i(1, 2), Actions.aim_angle(0.0, PI * 0.5)), "повернулся — 63° уже в конусе")


func test_aim_turns_body_after_mouse() -> void:
	_open_ground()
	_view.face_angle(0.0)
	_scene.start_aim()
	assert_almost_eq(_scene.aim_angle, 0.0, 0.001, "опора — куда смотрит тело")
	var before: Array[Vector2i] = Actions.stone_cells(0.0)
	_scene.turn_aim(PI * 0.5)
	assert_almost_eq(_scene.aim_angle, deg_to_rad(30.0), 0.001)
	assert_almost_eq(_view.body_angle(), deg_to_rad(30.0), 0.001, "тело повернулось вместе с прицелом")
	assert_ne(Actions.stone_cells(_scene.aim_angle), before)
	_scene.end_aim()
	assert_almost_eq(_view.body_angle(), 0.0, 0.001, "опустил руку — тело как было")


func test_double_click_runs() -> void:
	var target: Vector2i = TestKit.free_run_right(3)
	assert_true(Grid.is_walkable(target))
	var camera: Camera3D = _scene.get("_camera")
	var mouse: InputEventMouseButton = InputEventMouseButton.new()
	mouse.pressed = true
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.double_click = true
	mouse.position = camera.unproject_position(WorldView.cell_center(target))
	World.clear_queue()
	_scene._unhandled_input(mouse)
	assert_eq(World.queue.size(), 1)
	assert_string_contains(str(World.queue[0]), ",run", "двойной щелчок — бег")


func test_unseen_speaker_named_only_if_known() -> void:
	var who: String = "yon"
	var line: String = "«Это что у тебя?»"
	assert_eq(_scene.speech_text(line, who, true), line, "незнакомый голос — без имени")
	Head.faces[who] = {}
	assert_eq(_scene.speech_text(line, who, true), "%s: %s" % [ArcData.npc_name(who), line])
	assert_eq(_scene.speech_text(line, who, false), line, "видно — без имени")


func test_clock_line_shows_only_the_day() -> void:
	_scene._on_ticked()
	_scene._update_player_view()
	var text: String = _scene.bar._time.text
	assert_true(text.begins_with("День "), text)
	assert_false(text.contains("·"), "без части суток")
