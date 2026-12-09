extends GutTest
## События по расписанию и отложенные события. События подкладываются прямо в Timeline,
## чтобы тест не зависел от заглушек сюжета.

var flag: String
var flag2: String


func before_each() -> void:
	TestKit.reset()
	var flags: Array = ArcData.declared_flags().keys()
	flag = str(flags[0])
	flag2 = str(flags[1])


func _add_event(id: String, at: int, cond: Array, then: Array, else_if: Array = [], else_: Array = []) -> void:
	(Rules.ctx()["events"] as Dictionary)[id] = true
	var errors: Array[String] = []
	var ei: Array = []
	for b: Variant in else_if:
		var br: Dictionary = b
		ei.append({"if": Rules.compile_conditions(br["if"], id, errors), "then": Rules.compile_effects(br["then"], id, errors)})
	Timeline.events[id] = {
		"id": id, "label": id, "at": at, "when": [] as Array[Dictionary], "lines": [],
		"if": Rules.compile_conditions(cond, id, errors),
		"then": Rules.compile_effects(then, id, errors),
		"else_if": ei,
		"else": Rules.compile_effects(else_, id, errors),
	}
	assert_eq(errors, [] as Array[String])
	if at >= 0:
		if not Timeline.by_step.has(at):
			Timeline.by_step[at] = []
		(Timeline.by_step[at] as Array).append(id)


func test_timed_event_fires_on_its_step() -> void:
	var s0: int = WorldState.step
	_add_event("t_timed", s0 + 5, [], ["set:" + flag])
	TestKit.steps(5)
	assert_false(bool(WorldState.flags.get(flag, false)), "шаги s0..s0+4 — ещё нет")
	TestKit.steps(1)
	assert_true(bool(WorldState.flags.get(flag, false)), "на шаге s0+5 — есть")


func test_branches() -> void:
	_add_event("t_branch", -1, ["flag:" + flag], ["set:" + flag2],
			[{"if": ["!flag:" + flag2], "then": ["set:" + flag]}], ["clear:" + flag])
	Timeline.fire("t_branch")
	assert_true(bool(WorldState.flags.get(flag, false)), "сработала ветка else_if")
	assert_false(bool(WorldState.flags.get(flag2, false)))
	Timeline.fire("t_branch")
	assert_true(bool(WorldState.flags.get(flag2, false)), "теперь сработала основная ветка")
	WorldState.flags.erase(flag)
	Timeline.fire("t_branch")
	assert_false(bool(WorldState.flags.get(flag, false)), "ни одна ветка не подошла — else")


func test_event_chain_fires_immediately() -> void:
	_add_event("t_second", -1, [], ["set:" + flag2])
	_add_event("t_first", -1, [], ["set:" + flag, "event:t_second"])
	Timeline.fire("t_first")
	assert_true(bool(WorldState.flags.get(flag2, false)))


func test_event_in_fires_after_minutes_and_rolls_back_with_world() -> void:
	_add_event("t_later", -1, [], ["set:" + flag2])
	_add_event("t_now", -1, [], ["event_in:3,t_later"])
	Timeline.fire("t_now")
	assert_eq(WorldState.event_queue.size(), 1, "очередь — часть мира")
	var snap: Dictionary = WorldState.snapshot()
	TestKit.steps(3 * Clock.STEPS_PER_MINUTE)
	assert_false(bool(WorldState.flags.get(flag2, false)))
	TestKit.steps(1)
	assert_true(bool(WorldState.flags.get(flag2, false)), "ровно через 3 минуты")
	assert_eq(WorldState.event_queue.size(), 0)
	WorldState.restore(JSON.parse_string(JSON.stringify(snap)))
	assert_eq(WorldState.event_queue.size(), 1, "после отката событие снова в очереди")
	assert_false(bool(WorldState.flags.get(flag2, false)))


func test_fired_signal_for_interface() -> void:
	_add_event("t_signal", -1, [], ["set:" + flag])
	watch_signals(Timeline)
	Timeline.fire("t_signal")
	assert_signal_emitted_with_parameters(Timeline, "fired", ["t_signal", "t_signal"])
