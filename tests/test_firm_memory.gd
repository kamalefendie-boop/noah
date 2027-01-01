extends GutTest
## Узнанное в трёх разных жизнях срыв не стирает (#696).

const FACT: String = "sivy_drinks_evenings"


func before_each() -> void:
	TestKit.reset()
	Development.auto_depth = ""


func _wake_after(minutes: int) -> void:
	TestKit.steps(minutes * Clock.STEPS_PER_MINUTE)
	LoopManager.note_wake()
	World.step()


## Три пробуждения, потом Ной узнаёт факт в стольких жизнях подряд; последняя смерть доводит до срыва.
func _learn_in(lives: int, voluntary: bool = false) -> void:
	for i: int in range(3):
		_wake_after(30)
	for i: int in range(lives):
		Knowledge.learn(FACT)
		assert_eq(Head.fact_life_count(FACT), i + 1)
		if i == lives - 1 and not voluntary:
			Head.stress = Development.limit - 1
		TestKit.die("debug")
		if i < lives - 1:
			TestKit.wait_unfrozen()
	if voluntary:
		while not Development.can_break_voluntarily():
			TestKit.wait_unfrozen()
			TestKit.die("debug")
		Development.break_voluntarily()
	assert_false(Head.breakdown_choice.is_empty())


func test_three_lives_survive_the_breakdown() -> void:
	_learn_in(3)
	var snapshot: Dictionary = (Head.wakes[0]["head"] as Dictionary).duplicate(true)
	var wake: Dictionary = Head.wakes[0]
	Development.choose_breakdown("near")
	assert_true(Head.cracked)
	assert_true(Head.facts.has(FACT), "узнанное в трёх жизнях помнит")
	assert_false(Head.forgotten.has(FACT))
	assert_eq(Head.fact_life_count(FACT), 3, "и счёт жизней тот же")
	var errors: Array[String] = []
	assert_true(Rules.check_one(Rules.compile_condition("fact:" + FACT, "тест", errors)), "реплика с этим фактом открыта")
	assert_eq(errors, [] as Array[String])
	assert_false(Head.saw_new_this_life(), "оставшееся — не новое")
	assert_eq(wake["head"], snapshot, "снимок пробуждения цел")


func test_two_lives_do_not() -> void:
	_learn_in(2)
	Development.choose_breakdown("near")
	assert_false(Head.facts.has(FACT))
	assert_true(Head.forgotten.has(FACT))


func test_voluntary_breakdown_keeps_the_same() -> void:
	_learn_in(3, true)
	Development.choose_breakdown("far")
	assert_false(Head.cracked)
	assert_true(Head.facts.has(FACT))
	assert_eq(Head.current_point, ArcData.first_point_id())


func test_kept_through_a_second_breakdown_and_save() -> void:
	_learn_in(3)
	Development.choose_breakdown("near")
	assert_true(LoopManager.save())
	Head.reset()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_true(Head.facts.has(FACT))
	assert_true(Head.is_firm(FACT))
	TestKit.wait_unfrozen()
	while not Development.can_break_voluntarily():
		TestKit.die("debug")
		TestKit.wait_unfrozen()
	Development.break_voluntarily()
	Development.choose_breakdown("far")
	assert_true(Head.facts.has(FACT), "второй срыв тоже не стирает")


func test_old_blot_does_not_come_back() -> void:
	Knowledge.learn(FACT)
	Head.corrupted[FACT] = true
	for i: int in range(3):
		_wake_after(30)
	for i: int in range(2):
		TestKit.die("debug")
		TestKit.wait_unfrozen()
		Knowledge.learn(FACT)
	assert_false(Head.corrupted.has(FACT))
	Head.stress = Development.limit - 1
	TestKit.die("debug")
	Development.choose_breakdown("near")
	assert_true(Head.facts.has(FACT))
	assert_false(Head.corrupted.has(FACT), "запись из трёх жизней не портится и после срыва")


func test_guess_from_firm_facts_stays_and_is_not_new() -> void:
	var rule: Dictionary = Knowledge.deductions[0]
	for i: int in range(3):
		_wake_after(30)
	for i: int in range(3):
		for f: String in rule["from"]:
			Knowledge.learn(f)
		if i == 2:
			Head.stress = Development.limit - 1
		TestKit.die("debug")
		if i < 2:
			TestKit.wait_unfrozen()
	assert_true(Head.facts.has(str(rule["id"])))
	Development.choose_breakdown("near")
	for f: String in rule["from"]:
		assert_true(Head.facts.has(f))
	assert_true(Head.facts.has(str(rule["id"])), "факты на месте — догадка тоже")
	assert_false(Head.saw_new_this_life())


func test_choice_screen_does_not_promise_to_forget_it() -> void:
	var panel := BreakdownChoice.new(ThemeDB.fallback_font)
	add_child_autofree(panel)
	panel.show_choice({"near": ArcData.first_point_id(), "far": ArcData.first_point_id(), "voluntary": false})
	var said: bool = false
	for l: Node in panel.find_children("*", "Label", true, false):
		said = said or (l as Label).text.contains("узнал в трёх жизнях")
	assert_true(said)
