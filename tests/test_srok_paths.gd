extends GutTest
## Проверяем «Срок» от точки ноль после обучения. Только записанные команды
## игрока, без отключения бед, знаний из будущего или перемещения фигур вручную.


func before_each() -> void:
	TestKit.reset()
	var drafts: Array = preload("res://tools/each_arc.gd").drafts()
	ArcData.arcs_override = drafts.filter(func(arc: Dictionary) -> bool: return arc["id"] == "srok")
	ArcData.clear_cache()
	assert_true(ArcData.use_arc("srok"))
	Snapshots.clear()
	World.reset()
	Recorder.reset()
	LoopManager.reset(TestKit.SAVE_PATH)


func after_all() -> void:
	TestKit.reset()


func test_path_restores_the_run_seed_and_old_paths_start_at_zero() -> void:
	var path: Dictionary = {"from": ArcData.first_point_id(), "variants": {},
			"head": {"seed": "9007199254740993"}, "plan": []}
	Paths.execute_plan(path)
	assert_eq(Head.playthrough_seed, 9007199254740993)
	path["head"] = {}
	Paths.execute_plan(path)
	assert_eq(Head.playthrough_seed, 0)


func test_each_ending_has_two_routes_and_one_from_the_start() -> void:
	var paths: Array[Dictionary] = Paths.load_all()
	var errors: Array[String] = []
	Paths.check_data(paths, errors)
	assert_eq(errors, [] as Array[String])
	assert_eq(Paths.audit(paths), [] as Array[String])
	assert_eq(Outcomes.catalog.size(), 5)


func test_each_recorded_life_reaches_the_claimed_ending() -> void:
	assert_true(Troubles.enabled())
	var paths: Array[Dictionary] = Paths.load_all()
	assert_false(paths.is_empty())
	for path: Dictionary in paths:
		var id: String = path["id"]
		assert_false((path["commands"] as Array).is_empty(), id)
		assert_true((path["head"].get("facts", []) as Array).is_empty(), id)
		assert_true((path["head"].get("skills", {}) as Dictionary).is_empty(), id)
		# Recorder пишет и попытки. Дополнительно сверяем все завершённые действия
		# и выбранные ответы. Мгновенные встроенные кнопки не шлют finished.
		var expected: Array[String] = []
		var buttons: Dictionary = {}
		for entry: Array in path["commands"]:
			var command: String = entry[2]
			assert_false(command.begins_with("debug_"), id)
			if command.begins_with("action:"):
				buttons[int(entry[0])] = command.trim_prefix("action:")
			if command.begins_with("say:") or (command.begins_with("action:") and not command.begins_with("action:b:")):
				expected.append(command)
		var executed: Array[String] = []
		var action: Callable = func(code: String, _label: String) -> void: executed.append("action:" + code)
		var answer: Callable = func(_talk: String, option: String) -> void: executed.append("say:" + option)
		# Перед нажатием проверяем наличие кнопки у игрока, в том числе ответа на беду.
		var check_button: Callable = func() -> void:
			var step: int = WorldState.step
			if buttons.has(step) and WorldState.noah_sleep != "collapse":
				for button: Dictionary in Actions.available():
					if button["id"] == buttons[step]:
						buttons.erase(step)
						break
		Actions.finished.connect(action)
		Dialogues.said.connect(answer)
		World.ticked.connect(check_button)
		var result: Dictionary = Paths.run(path)
		World.ticked.disconnect(check_button)
		Actions.finished.disconnect(action)
		Dialogues.said.disconnect(answer)
		assert_eq(buttons, {}, "%s: недоступные кнопки" % id)
		assert_eq(executed, expected, id)
		assert_eq(Head.playthrough_seed, int(path["head"].get("seed", 0)), id)
		assert_false(result["stalled"], id)
		assert_false(result["died"], id)
		assert_eq(result["outcome"], path["outcome"], id)
		assert_eq(result["missing_keys"], [] as Array[String], id)
		assert_eq(Recorder.commands, path["commands"], id)
