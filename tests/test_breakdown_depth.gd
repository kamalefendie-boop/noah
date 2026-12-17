extends GutTest
## Срыв с выбором глубины (каркас 14.12, раздел 4; #118): ближняя или дальняя точка, откат памяти
## при сохранении тела, добровольный срыв после N смертей подряд в одну точку, забытое не даёт очка.


func before_each() -> void:
	TestKit.reset()
	Development.auto_depth = ""


func _wake_after(minutes: int) -> void:
	TestKit.steps(minutes * Clock.STEPS_PER_MINUTE)
	LoopManager.note_wake()
	World.step()


## Три пробуждения: точка — второе, раньше неё — первое; точка ноль — начало арки.
func _three_wakes() -> Array[String]:
	var ids: Array[String] = []
	for i: int in range(3):
		_wake_after(30)
		ids.append(str(Head.wakes[Head.wakes.size() - 1]["id"]))
	return ids


func test_depths_near_and_far() -> void:
	var w: Array[String] = _three_wakes()
	assert_eq(Head.current_point, w[1])
	var d: Dictionary = Development.breakdown_depths()
	assert_eq(str(d["near"]), w[0], "ближняя — точка до текущей")
	assert_eq(str(d["far"]), ArcData.first_point_id(), "дальняя — начало арки, оно ещё в пределах недели")


func test_breakdown_at_limit_waits_for_depth_then_rolls_back_memory_not_body() -> void:
	Knowledge.learn("horst_temper")
	var w: Array[String] = _three_wakes()
	Knowledge.learn("sivy_drinks_evenings")
	Head.skills["throwing"] = 1
	Head.stress = Development.limit - 1
	TestKit.die("debug")
	assert_false(Head.breakdown_choice.is_empty(), "срыв ждёт выбора глубины")
	assert_false(Head.cracked)
	Development.choose_breakdown("near")
	assert_true(Head.cracked, "трещина")
	assert_eq(Head.current_point, w[0], "проснулся в ближней точке")
	assert_eq(WorldState.step, Snapshots.point_step(w[0]), "мир — снимок той точки")
	assert_true(Head.facts.has("horst_temper"), "узнанное до точки помнит")
	assert_false(Head.facts.has("sivy_drinks_evenings"), "узнанное после точки забыто")
	assert_true(Head.forgotten.has("sivy_drinks_evenings"), "забытое — размытой записью")
	assert_eq(Head.skill_rank("throwing"), 1, "навыки остаются")
	assert_eq(Head.stress, Development.after_breakdown, "стресс — как после срыва")
	assert_eq(Head.wakes.size(), 1, "пробуждения после точки выброшены")


func test_relearned_fact_is_not_new() -> void:
	_three_wakes()
	Knowledge.learn("sivy_drinks_evenings")
	Head.stress = Development.limit - 1
	TestKit.die("debug")
	Development.choose_breakdown("far")
	assert_eq(Head.current_point, ArcData.first_point_id())
	assert_false(Head.facts.has("sivy_drinks_evenings"))
	Knowledge.learn("sivy_drinks_evenings")
	assert_true(Head.facts.has("sivy_drinks_evenings"), "вспомнил")
	assert_false(Head.forgotten.has("sivy_drinks_evenings"))
	assert_false(Head.saw_new_this_life(), "вспомненное — не новое: очка не даст")


## Добровольный срыв (#219): после N смертей подряд в одну точку; цена — стресс растёт, трещины нет;
## доступен всю арку, и после трещины.
func test_voluntary_costs_stress_and_works_after_crack() -> void:
	_three_wakes()
	var need: int = ArcData.return_setting("voluntary_breakdown_after")
	var price: int = ArcData.return_setting("voluntary_breakdown_stress")
	for i: int in range(need):
		assert_false(Development.can_break_voluntarily(), "смертей пока %d" % i)
		TestKit.die("debug")
		TestKit.wait_unfrozen()
	assert_true(Development.can_break_voluntarily(), "N смертей подряд в одну точку")
	var stress: int = Head.stress
	Development.break_voluntarily()
	assert_true(bool(Head.breakdown_choice["voluntary"]))
	Development.choose_breakdown("near")
	assert_eq(Head.stress, stress + price, "цена — стресс растёт")
	assert_false(Head.cracked, "трещину ставит только срыв от предела")
	assert_true(bool(Head.deaths[Head.deaths.size() - 1]["voluntary"]))
	Head.cracked = true
	TestKit.wait_unfrozen()
	for i: int in range(need):
		TestKit.die("debug")
		TestKit.wait_unfrozen()
	assert_true(Development.can_break_voluntarily(), "и после трещины — можно")


func test_choice_survives_save() -> void:
	_three_wakes()
	Head.stress = Development.limit - 1
	TestKit.die("debug")
	var choice: Dictionary = Head.breakdown_choice.duplicate()
	assert_true(LoopManager.save())
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_eq(Head.breakdown_choice, choice, "загрузка посреди выбора — тот же выбор")
