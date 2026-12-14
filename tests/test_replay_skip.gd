extends GutTest
## Сверяем не только шаг, но и обычный ввод, отпечаток и запись новой жизни.


func before_each() -> void:
	TestKit.reset()
	Thoughts.clear()


func after_each() -> void:
	Clock.running = false
	Clock.paused = false
	LoopManager.booted = false
	Replay.reset()
	Thoughts.clear()
	ArcData.overlay = {}
	ArcData.clear_cache()


func _record(commands: Array, fingerprints: Array = []) -> void:
	Head.recordings[Head.current_point] = [{"commands": commands, "fingerprints": fingerprints}]


## Переносим тестовую точку за минуту до нужной границы. Данные арки не меняем.
func _before_part(at: int) -> void:
	var start: int = at - Clock.STEPS_PER_MINUTE
	var points: Dictionary = ArcData.load_json("return_points.json")
	var point: Dictionary = points["points"][0]
	point["time"] = Clock.format_step(start)
	ArcData.overlay["return_points.json"] = points
	var snap: Dictionary = WorldState.snapshot()
	snap["step"] = start
	ArcData.overlay["snapshots/" + str(point["snapshot"])] = snap
	TestKit.start_at(Head.current_point)


func _run_skip() -> void:
	for i: int in range(100):
		if not Replay.skipping_path():
			break
		Replay.skip_step()
	assert_false(Replay.active, "повтор остановился")


func _check_part(target: Replay.Target, at: int, reason: String) -> void:
	_before_part(at)
	World.submit("look:2")
	World.submit("sneak:on")
	TestKit.steps(Clock.STEPS_PER_MINUTE)
	assert_eq(WorldState.step, at)
	var fp: String = WorldState.fingerprint()
	var record: Dictionary = Recorder.to_dict()
	var commands: Array = record["commands"].duplicate(true)
	commands.append([at, 0, "sneak:off"])
	commands.append([at + 5, 0, "look:3"])
	commands.append([at + 9, 0, "sneak:on"])
	_record(commands, record["fingerprints"])
	TestKit.start_at(Head.current_point)
	assert_true(Replay.start(0, false, target))
	assert_true(Replay.rewinding())
	watch_signals(World)
	_run_skip()
	assert_signal_not_emitted(World, "ticked")
	assert_eq(Replay.stopped_reason, reason)
	assert_eq(WorldState.step, at)
	assert_eq(WorldState.fingerprint(), fp)
	assert_eq(Recorder.to_dict(), record)
	assert_false(World.silent())


func test_night_before_input_on_boundary() -> void:
	_check_part(Replay.Target.NIGHT, Clock.time_to_step(1, 22, 0), "night")


func test_morning_before_input_on_boundary() -> void:
	_check_part(Replay.Target.MORNING, Clock.time_to_step(2, 5, 0), "morning")


func test_next_morning_crosses_midnight_from_return_point() -> void:
	assert_true(Clock.day_part(WorldState.step) == "evening")
	_record([[WorldState.step, 0, "look:1"], [WorldState.step + Clock.STEPS_PER_DAY, 0, "sneak:on"]])
	assert_true(Replay.start(0, false, Replay.Target.MORNING))
	assert_eq(Replay._boundary, Clock.time_to_step(2, 5, 0))


func test_last_decision_keeps_ordinary_end_step_and_ignores_trailing_look() -> void:
	var start: int = WorldState.step
	World.submit("sneak:on")
	TestKit.steps(5)
	var fp: String = WorldState.fingerprint()
	var before: Dictionary = Recorder.to_dict()
	TestKit.start_at(Head.current_point)
	_record([[start, 0, "sneak:on"], [start + 4, 0, "sneak:off"], [start + 5, 0, "look:4"]])
	assert_true(Replay.start(0))
	_run_skip()
	assert_eq(Replay.stopped_reason, "end")
	assert_eq(WorldState.step, start + 5)
	assert_eq(WorldState.fingerprint(), fp)
	assert_eq(Recorder.to_dict(), before)


func _begin_fight() -> void:
	Combat.no_quiet = true
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	Combat.start("goblin_ravine")


func test_fight_stops_before_first_order_but_shift_r_continues() -> void:
	var start: int = WorldState.step
	World.submit("look:1")
	TestKit.steps(3)
	_begin_fight()
	var fp: String = WorldState.fingerprint()
	var record: Dictionary = Recorder.to_dict()
	TestKit.start_at(Head.current_point)
	_record([[start, 0, "look:1"], [start + 3, 0, "cend"], [start + 8, 0, "cend"]])
	assert_true(Replay.start(0, false, Replay.Target.FIGHT))
	for i: int in range(3):
		Replay.skip_step()
	_begin_fight()
	Replay.skip_step()
	assert_eq(Replay.stopped_reason, "fight")
	assert_eq(WorldState.step, start + 3)
	assert_eq(WorldState.fingerprint(), fp)
	assert_eq(Recorder.to_dict(), record)
	TestKit.start_at(Head.current_point)
	assert_true(Replay.start(0, true))
	assert_true(Replay.rewinding())
	TestKit.steps(3)
	_begin_fight()
	assert_true(Replay.active)
	assert_false(Replay.rewinding())


func test_fingerprint_mismatch_takes_priority_over_day_boundary() -> void:
	var at: int = Clock.time_to_step(1, 22, 0)
	_before_part(at)
	_record([[WorldState.step, 0, "look:1"], [at + 2, 0, "sneak:on"]], [[at, "другой мир"]])
	assert_true(Replay.start(0, false, Replay.Target.NIGHT))
	_run_skip()
	assert_eq(Replay.stopped_reason, "diverged")
	assert_eq(WorldState.step, at)


func test_unavailable_action_and_missing_fight_stop_early() -> void:
	var start: int = WorldState.step
	_record([[start, 0, "action:no_such_action"], [start + 8, 0, "sneak:on"]])
	assert_true(Replay.start(0, false, Replay.Target.NIGHT))
	_run_skip()
	assert_eq(Replay.stopped_reason, "unavailable")
	TestKit.start_at(Head.current_point)
	_record([[start, 0, "look:1"], [start + 3, 0, "cend"]])
	assert_true(Replay.start(0, false, Replay.Target.FIGHT))
	_run_skip()
	assert_eq(Replay.stopped_reason, "diverged")
	assert_eq(Recorder.commands.size(), 1)


func test_unavailable_order_before_last_decision_on_same_step() -> void:
	var start: int = WorldState.step
	_record([[start, 0, "action:no_such_action"], [start, 1, "sneak:on"]])
	assert_true(Replay.start(0))
	watch_signals(World)
	_run_skip()
	assert_signal_not_emitted(World, "ticked")
	assert_eq(Replay.stopped_reason, "unavailable")
	assert_eq(Recorder.commands, [[start, 0, "action:no_such_action"]])


func test_unavailable_discards_rest_of_step_before_last_decision() -> void:
	var start: int = WorldState.step
	_record([[start, 0, "action:no_such_action"], [start, 1, "sneak:on"], [start, 2, "sneak:off"]])
	assert_true(Replay.start(0))
	_run_skip()
	assert_eq(Replay.stopped_reason, "unavailable")
	assert_false(WorldState.sneak)
	assert_eq(Recorder.commands, [[start, 0, "action:no_such_action"]])
	assert_true(World.queue.is_empty())


func test_world_step_stops_at_unavailable_even_with_more_input() -> void:
	var start: int = WorldState.step
	_record([[start, 0, "action:no_such_action"], [start, 1, "sneak:on"], [start, 2, "sneak:off"]])
	assert_true(Replay.start(0))
	World.step()
	assert_eq(Replay.stopped_reason, "unavailable")
	assert_false(WorldState.sneak)
	assert_eq(Recorder.commands, [[start, 0, "action:no_such_action"]])
	assert_true(World.queue.is_empty())


func test_both_replays_discard_remaining_input_on_refusal() -> void:
	var start: int = WorldState.step
	for shift: bool in [false, true]:
		for delay: int in [0, 3]:
			TestKit.start_at(Head.current_point)
			_record([[start, 0, "action:no_such_action"], [start, 1, "sneak:on"], [start + delay, 2 if delay == 0 else 0, "cend"]])
			assert_true(Replay.start(0, shift))
			if shift:
				World.step()
			else:
				_run_skip()
			assert_eq(Replay.stopped_reason, "unavailable")
			assert_false(WorldState.sneak)
			assert_eq(Recorder.commands, [[start, 0, "action:no_such_action"]])
			assert_true(World.queue.is_empty())


func test_shift_r_keeps_valid_input_before_last_decision() -> void:
	var start: int = WorldState.step
	_record([[start, 0, "look:1"], [start, 1, "sneak:on"], [start, 2, "cend"]])
	assert_true(Replay.start(0, true))
	World.step()
	assert_eq(Replay.stopped_reason, "end")
	assert_true(WorldState.sneak)
	assert_eq(Recorder.commands, [[start, 0, "look:1"], [start, 1, "sneak:on"]])
	assert_true(World.queue.is_empty())


func test_death_ends_skip_without_replaying_new_life() -> void:
	var start: int = WorldState.step
	var lives: int = Head.total_lives
	_record([[start, 0, "debug_die:debug"], [start + 8, 0, "sneak:on"]])
	assert_true(Replay.start(0))
	_run_skip()
	assert_eq(Head.total_lives, lives + 1)
	assert_true(Recorder.commands.is_empty())
	assert_false(World.silent())


func _camp() -> Node3D:
	var scene: Node3D = (load("res://scenes/camp.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	Clock.running = false
	TestKit.start_at(ArcData.first_point_id())
	var start: int = WorldState.step
	_record([[start, 0, "sneak:on"], [start + 3, 0, "sneak:off"]])
	return scene


func _key(scene: Node3D, code: Key, shift: bool = false) -> void:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = code
	key.shift_pressed = shift
	key.pressed = true
	scene._unhandled_input(key)


func _start_dialogue_rewind(with_answer: bool) -> void:
	var start: int = WorldState.step
	var commands: Array = [[start, 0, "talk:yon"]]
	if with_answer:
		commands.append([start, 1, "say:yon_bye"])
	commands.append([start + 3, 0, "cend"])
	_record(commands)
	assert_true(Replay.start(0, true))
	var yon: Vector2i = WorldState.person_cell("yon")
	WorldState.noah_x = yon.x + 1
	WorldState.noah_y = yon.y
	if not World.is_walkable(WorldState.noah_cell()):
		WorldState.noah_x = yon.x - 1


func test_shift_r_returns_control_when_dialogue_blocks_next_command() -> void:
	var scene: Node3D = _camp()
	var start: int = WorldState.step
	_start_dialogue_rewind(false)
	World.step()
	assert_true(Dialogues.is_open())
	assert_true(Replay.rewinding())
	var view: WorldView = scene.get("_view")
	scene._rewind()
	assert_eq(Replay.stopped_reason, "diverged")
	assert_false(World.silent())
	assert_eq(WorldState.step, start)
	assert_eq(Recorder.commands, [[start, 0, "talk:yon"]])
	assert_ne(scene.get("_view"), view)
	assert_true(scene.get("_hud").dialogue.visible)
	scene._submit("say:yon_bye")
	assert_false(Dialogues.is_open())


func test_shift_r_accepts_dialogue_answer_on_same_step() -> void:
	var start: int = WorldState.step
	_start_dialogue_rewind(true)
	World.step()
	assert_false(Dialogues.is_open())
	assert_true(Replay.rewinding())
	assert_eq(WorldState.step, start + 1)
	assert_eq(Recorder.commands, [[start, 0, "talk:yon"], [start, 1, "say:yon_bye"]])


func test_menu_escape_missing_fight_and_short_repeat() -> void:
	var scene: Node3D = _camp()
	var menu: ReplayMenu = scene.get("_replay_menu")
	World.submit("look:3")
	World.step()
	var before: Dictionary = Recorder.to_dict()
	var fp: String = WorldState.fingerprint()
	_key(scene, KEY_R)
	assert_true(menu.visible)
	assert_true(Clock.paused)
	assert_false(menu._buttons[Replay.Target.FIGHT].visible)
	_key(scene, KEY_3)
	assert_true(menu.visible)
	assert_false(Replay.active)
	_key(scene, KEY_ESCAPE)
	assert_false(menu.visible)
	assert_false(Clock.paused)
	assert_false(scene.get("_hud").journal.visible)
	assert_eq(Recorder.to_dict(), before)
	assert_eq(WorldState.fingerprint(), fp)
	_key(scene, KEY_R)
	_key(scene, KEY_4)
	assert_true(Replay.skipping_path())
	var view: WorldView = scene.get("_view")
	for i: int in range(10):
		if Replay.active:
			scene._process(0.01)
	assert_false(Replay.active)
	assert_ne(scene.get("_view"), view)
	assert_eq(Thoughts.text(), str(scene.REPLAY_STOPPED["end"]))
	assert_eq(Recorder.commands.size(), 1)
	assert_false(World.skipping)


func test_menu_click_interrupts_without_sending_move_and_shift_r_bypasses_menu() -> void:
	var scene: Node3D = _camp()
	var start: int = WorldState.step
	_record([[start, 0, "look:3"], [start + 15, 0, "cend"]])
	var menu: ReplayMenu = scene.get("_replay_menu")
	_key(scene, KEY_R)
	assert_true(menu._buttons[Replay.Target.FIGHT].visible)
	menu._buttons[Replay.Target.FIGHT].pressed.emit()
	assert_true(Replay.skipping_path())
	Replay.skip_step()
	var step: int = WorldState.step
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	scene._unhandled_input(click)
	assert_eq(Replay.stopped_reason, "player")
	assert_eq(WorldState.step, step)
	assert_true(World.queue.is_empty())
	assert_false(World.silent())
	_key(scene, KEY_R, true)
	assert_false(menu.visible)
	assert_true(Replay.rewinding())
	assert_false(Replay.skipping_path())
