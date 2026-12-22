extends GutTest
## Ошибки петли, найденные случайной игрой (tools/fuzz_loop.gd, #471).


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	Replay.reset()
	LoopManager.booted = false


func _run_skip() -> void:
	for i: int in 200:
		if not Replay.skipping_path():
			break
		Replay.skip_step()


## Последнее решение прошлой жизни пришлось на последний шаг минуты: отпечаток этой минуты уже с ним,
## а повтор его не подаёт. Мир тот же — повтор доходит до конца, а не «мир пошёл иначе».
func test_last_decision_on_any_step_of_the_minute_ends_the_replay() -> void:
	var start: int = WorldState.step
	for shift: int in Clock.STEPS_PER_MINUTE:
		TestKit.start_at(Head.current_point)
		World.submit("look:1")
		TestKit.steps(Clock.STEPS_PER_MINUTE + shift)
		World.submit("sneak:on")
		TestKit.steps(Clock.STEPS_PER_MINUTE)
		var record: Dictionary = Recorder.to_dict()
		assert_eq(int(record["commands"].back()[0]), start + Clock.STEPS_PER_MINUTE + shift)
		Head.recordings[Head.current_point] = [record]
		TestKit.start_at(Head.current_point)
		assert_true(Replay.start(0))
		_run_skip()
		assert_eq(Replay.stopped_reason, "end", "сдвиг %d" % shift)


## Другой мир до последнего решения по-прежнему останавливает повтор.
func test_other_world_before_last_decision_still_diverges() -> void:
	var start: int = WorldState.step
	var minute: int = Clock.STEPS_PER_MINUTE
	Head.recordings[Head.current_point] = [{"commands": [[start, 0, "look:1"], [start + minute * 2 - 1, 0, "sneak:on"]],
			"fingerprints": [[start + minute, "другой мир"]]}]
	assert_true(Replay.start(0))
	_run_skip()
	assert_eq(Replay.stopped_reason, "diverged")
	assert_eq(WorldState.step, start + minute)


## Запись жизни в голове одна и та же до сохранения и после загрузки.
func test_life_record_in_head_survives_save_unchanged() -> void:
	World.submit("look:1")
	World.submit("sneak:on")
	TestKit.steps(20)
	World.submit("debug_die:debug")
	TestKit.steps(1)
	assert_eq(Head.records_for(Head.current_point).size(), 1)
	var before: String = JSON.stringify(Head.to_dict(), "", true)
	Head.from_dict(JSON.parse_string(JSON.stringify(Head.to_dict())) as Dictionary)
	assert_eq(JSON.stringify(Head.to_dict(), "", true), before)
