extends GutTest
## Доступность R меняется в течение жизни, сама прошлая запись — только при восстановлении.

var _camp: Node3D
var _hint: Label


func before_each() -> void:
	TestKit.reset()
	assert_true(LoopManager.save())
	_camp = (load("res://scenes/camp.tscn") as PackedScene).instantiate()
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
	assert_eq(WorldState.fingerprint(), before)
	_record(false)
	assert_true(LoopManager.load_save_data(LoopManager.save_data()))
	_camp._update_replay_hint()
	assert_true(_hint.visible)
	assert_false(_hint.text.contains("Shift+R"))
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
