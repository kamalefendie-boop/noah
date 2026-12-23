extends GutTest
## Доступность R меняется в течение жизни, сама прошлая запись — только при восстановлении.

var _camp: Node3D
var _hint: ReplayChip


func before_each() -> void:
	TestKit.reset()
	assert_true(LoopManager.save())
	_camp = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(_camp)
	_camp.process_mode = Node.PROCESS_MODE_DISABLED
	Clock.running = false
	_hint = _camp._replay_hint


func after_each() -> void:
	LoopManager.booted = false
	Replay.reset()
	Clock.running = false
	await wait_process_frames(2)


func _record(with_fight: bool) -> void:
	var at: int = WorldState.step
	var commands: Array = [[at, 0, "look:1"], [at + 1, 0, "cend" if with_fight else "sneak:on"]]
	Head.recordings[Head.current_point] = [{"commands": commands, "fingerprints": [], "frozen_until": 0}]


func test_hidden_hint_does_not_scan_history() -> void:
	_record(true)
	_camp._hud.journal.show()
	_camp._update_replay_hint()
	assert_false(_hint.visible)
	assert_eq(_camp._replay_option, _camp.ReplayHint.UNKNOWN)
	_camp._hud.journal.hide()
	WorldState.step += ArcData.replay_window_minutes() * Clock.STEPS_PER_MINUTE + 1
	assert_false(Replay.can_start())
	for frame: int in range(5):
		_camp._update_player_view()
		assert_false(_hint.visible)
		assert_eq(_camp._replay_option, _camp.ReplayHint.UNKNOWN)


func test_hint_reuses_fight_until_load_then_checks_new_recording() -> void:
	_record(true)
	var before: String = WorldState.fingerprint()
	for frame: int in range(3):
		_camp._update_replay_hint()
		assert_true(_hint.visible)
		assert_string_contains(_hint.text, "Shift+R")
		assert_eq(_camp._replay_option, _camp.ReplayHint.FIGHT)
		assert_true(_hint._fight.visible, "к бою — отдельным знаком")
	assert_eq(WorldState.fingerprint(), before)
	_record(false)
	assert_true(LoopManager.load_save_data(LoopManager.save_data()))
	_camp._update_replay_hint()
	assert_true(_hint.visible)
	assert_false(_hint.text.contains("Shift+R"))
	assert_false(_hint._fight.visible)
	assert_eq(_camp._replay_option, _camp.ReplayHint.PATH)
	Recorder.record(WorldState.step, "sneak:on")
	_camp._update_replay_hint()
	assert_false(_hint.visible)


func test_card_text_and_active_turn_are_not_cached() -> void:
	_record(true)
	_camp._hud.skill_panel.show()
	_camp._update_replay_hint()
	assert_true(_hint.visible)
	assert_string_contains(_hint.text, "После выбора")
	_camp._hud.skill_panel.hide()
	_camp._update_replay_hint()
	assert_string_contains(_hint.text, "Shift+R")
	Replay.active = true
	_camp._update_replay_hint()
	assert_false(_hint.visible)
	WorldState.combat = {"turn": 3}
	_camp._update_replay_hint()
	assert_true(_hint.visible)
	assert_string_contains(_hint.text, "ход 3")
	assert_eq(_hint._count.text, "3")
	WorldState.combat["turn"] = 4
	_camp._update_replay_hint()
	assert_string_contains(_hint.text, "ход 4")
	WorldState.combat = {}


func test_no_decision_stays_hidden_until_a_new_life() -> void:
	Head.recordings[Head.current_point] = [{"commands": [[WorldState.step, 0, "look:1"]]}]
	_camp._update_replay_hint()
	assert_false(_hint.visible)
	assert_eq(_camp._replay_option, _camp.ReplayHint.NONE)
	World.submit("look:1")
	World.step()
	World.submit("sneak:on")
	World.step()
	TestKit.die()
	_camp._update_replay_hint()
	assert_true(_hint.visible)
	assert_eq(_camp._replay_option, _camp.ReplayHint.PATH)


func _press(code: Key = KEY_R) -> void:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = code
	key.pressed = true
	_camp._unhandled_input(key)


func test_missing_recording_including_other_point_explains_denial() -> void:
	_record(false)
	var first: String = Head.current_point
	var other: String = str(ArcData.return_points()[1]["id"])
	assert_ne(first, other)
	Head.recordings[other] = Head.recordings[first]
	Head.recordings.erase(first)
	_camp._update_replay_hint()
	assert_false(_hint.visible)
	assert_true(Replay.lives_here().is_empty())
	_camp._service.clear()
	_press()
	assert_string_contains(_camp._service.text, "нет записи")
	assert_false(_camp._replay_menu.visible)
	assert_false(Replay.active)


func test_window_and_look_at_last_allowed_step() -> void:
	_record(false)
	var data: Dictionary = ArcData.load_json("return_points.json")
	data["replay_window_minutes"] = 7
	ArcData.overlay["return_points.json"] = data
	Recorder.record(WorldState.step, "look:2")
	WorldState.step += 7 * Clock.STEPS_PER_MINUTE
	_camp._update_replay_hint()
	assert_true(Replay.can_start())
	assert_true(_hint.visible)
	assert_string_contains(_hint.text, "последний миг")
	assert_string_contains(_hint.text, "до первого действия")
	assert_string_contains(_hint.tooltip_text, "только смотрел")
	_press()
	assert_true(_camp._replay_menu.visible)
	_press(KEY_ESCAPE)
	WorldState.step += 1
	_camp._update_replay_hint()
	assert_false(Replay.can_start())
	assert_false(_hint.visible)
	_camp._service.clear()
	_press()
	assert_string_contains(_camp._service.text, "истекло")
	assert_string_contains(_camp._service.text, "7 мин")
	assert_false(_camp._replay_menu.visible)


func test_first_action_and_load_match_real_availability() -> void:
	_record(false)
	for i: int in range(100):
		Recorder.record(WorldState.step, "look:1")
	var looking: Dictionary = LoopManager.save_data()
	World.submit("move:30,30")
	World.step()
	var moved: Dictionary = LoopManager.save_data()
	for saved: Dictionary in [moved, looking, moved]:
		assert_true(LoopManager.load_save_data(saved))
		var available: bool = saved == looking
		for frame: int in range(4):
			_camp._update_replay_hint()
			assert_eq(Replay.can_start(), available)
			assert_eq(_hint.visible, available)
		if not available:
			_camp._service.clear()
			_press()
			assert_string_contains(_camp._service.text, "уже действовал")
			assert_false(_camp._replay_menu.visible)
			assert_false(Replay.active)


func test_hint_keeps_window_when_cards_close_without_rescanning() -> void:
	_record(true)
	_camp._hud.skill_panel.show()
	_camp._update_player_view()
	var duration: String = "%d мин" % ArcData.replay_window_minutes()
	assert_string_contains(_hint.text, duration)
	assert_string_contains(_hint.text, "После выбора — R")
	assert_string_contains(_hint.text, "до первого действия")
	assert_string_contains(_hint.tooltip_text, "только смотрел")
	assert_eq(_camp._replay_option, _camp.ReplayHint.FIGHT)
	_camp._hud.skill_panel.hide()
	# Меняем запись без восстановления. Новый поиск потерял бы ранее найденный бой.
	_record(false)
	for frame: int in range(4):
		_camp._update_player_view()
		assert_string_contains(_hint.text, "Shift+R")
		assert_string_contains(_hint.text, duration)
		assert_false(_hint.text.contains("После выбора"))


func test_stop_message_distinguishes_last_decision_and_divergence() -> void:
	for diverged: bool in [false, true]:
		var start: int = Snapshots.point_step(Head.current_point)
		var check: int = start + Clock.STEPS_PER_MINUTE
		Head.recordings[Head.current_point] = [{
			"commands": [[start, 0, "look:1"], [check + 1, 0, "sneak:on"]],
			"fingerprints": [[check, "другой мир"]] if diverged else [],
		}]
		_camp._start_replay(0)
		assert_true(Replay.active)
		for frame: int in range(10):
			if Replay.active:
				_camp._skip_path()
		assert_false(Replay.active)
		assert_eq(Replay.stopped_reason, "diverged" if diverged else "end")
		assert_string_contains(Thoughts.text(), "иначе" if diverged else "последнего решения")

func test_click_opens_the_same_repeat_picker() -> void:
	_record(false)
	_camp._update_replay_hint()
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_camp._replay_click(click)
	assert_true(_camp._replay_menu.visible)
	assert_false(Replay.active)
