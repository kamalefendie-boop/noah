extends GutTest
## Второй предел кончает арку худшим исходом, перезапуск арки, «прощающий режим» (каркас, раздел 5; #119).

const CONFIG: String = "user://arc_restart_settings.json"


func before_each() -> void:
	TestKit.reset()
	SaveFile.remove_all(CONFIG)
	Settings.load_from(CONFIG)
	LoopManager.new_game(777)


func after_each() -> void:
	SaveFile.remove_all(CONFIG)
	Settings.load_from(TestKit.SETTINGS)


func _second_limit() -> void:
	Head.cracked = true
	Head.stress = Development.limit  # любая смерть оставляет стресс у предела
	TestKit.die()


func test_second_limit_ends_arc_with_worst_outcome_and_keeps_save() -> void:
	assert_eq(Outcomes.worst_outcome(), "ambush", "в заглушках худший помечен worst")
	var lives: int = Head.life
	var step: int = WorldState.step
	LoopManager.booted = true  # как в игре: конец арки сразу пишет сохранение
	watch_signals(LoopManager)
	_second_limit()
	assert_signal_emitted(LoopManager, "arc_ended")
	assert_eq(WorldState.arc_outcome, "ambush")
	assert_gt(WorldState.step, step, "мир остался на миг смерти, без отката — по нему посчитан итог")
	var record: Dictionary = LoopManager.last_record()
	assert_true(bool(record["limit"]))
	assert_eq(int(record["lives"]), lives + 1)
	assert_true(Head.legacy.has("%s:outcome=ambush" % Head.arc), "мир помнит исход в наследии")
	assert_eq(Head.deaths.size(), 1, "смерть посчитана")
	var saved: Dictionary = SaveFile.read(TestKit.SAVE_PATH)
	assert_false(saved.is_empty(), "сохранение цело")
	Head.reset()
	assert_true(LoopManager.load_save_data(saved))
	assert_eq(WorldState.arc_outcome, "ambush")
	assert_true(bool(LoopManager.last_record()["limit"]))


func test_restart_arc_starts_world_and_noah_over_keeps_attempts() -> void:
	var fp: String = WorldState.fingerprint()
	var start: Dictionary = Head.start_of_arc()
	assert_false(LoopManager.can_restart_arc(), "пока арка идёт — нечего начинать заново")
	TestKit.steps(40)
	_second_limit()
	assert_true(LoopManager.can_restart_arc())
	assert_true(LoopManager.restart_arc())
	assert_eq(WorldState.arc_outcome, "")
	assert_eq(WorldState.fingerprint(), fp, "мир как на начале арки")
	assert_eq(Head.chronicle.size(), 1, "прежний конец — в летописи как попытка")
	assert_true(bool(Head.chronicle[0]["limit"]))
	var now: Dictionary = Head.start_of_arc()
	now.erase("chronicle")
	start.erase("chronicle")
	assert_eq(now, start, "Ной как на начале арки")
	assert_true(Head.legacy.is_empty(), "наследия этой арки ещё нет")
	assert_false(Head.cracked)
	# Перезапуск ещё раз — то же начало: сохранение и загрузка его не портят.
	Head.reset()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_false(Head.arc_start.is_empty())
	assert_eq(WorldState.fingerprint(), fp)


func test_forgiving_mode_rolls_back_a_week() -> void:
	TestKit.steps(40)
	LoopManager.arc_end("ford_held")
	assert_false(LoopManager.can_forgive(), "по умолчанию прощающий режим выключен")
	assert_false(LoopManager.forgive())
	Settings.forgiving = true
	assert_true(LoopManager.can_forgive())
	var life: int = Head.life
	var first: String = ArcData.first_point_id()
	assert_eq(LoopManager.forgive_point(), first, "начало арки ближе недели — туда")
	assert_true(LoopManager.forgive())
	assert_eq(WorldState.arc_outcome, "")
	assert_eq(WorldState.step, Snapshots.point_step(first))
	assert_eq(Head.current_point, first)
	assert_eq(Head.life, life + 1)
	assert_eq(Head.chronicle.size(), 1, "конец остаётся попыткой")
	for e: String in Head.legacy:
		assert_false(e.begins_with(Head.arc + ":"), "арка ещё идёт — её наследия нет")


func test_forgiving_point_is_oldest_wake_within_a_week() -> void:
	var day: int = Clock.STEPS_PER_DAY
	var base: int = Snapshots.point_step(ArcData.first_point_id())
	WorldState.step = base + 10 * day
	Head.wakes = [
		{"id": "w:%d" % (base + 2 * day), "step": base + 2 * day, "world": {}, "head": {}},
		{"id": "w:%d" % (base + 4 * day), "step": base + 4 * day, "world": {}, "head": {}},
		{"id": "w:%d" % (base + 9 * day), "step": base + 9 * day, "world": {}, "head": {}},
	]
	assert_eq(LoopManager.forgive_point(), "w:%d" % (base + 4 * day))
