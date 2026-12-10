extends GutTest
## Непонятные смерти и «смерть не даёт фактов» (раздел 5, «Смерть», п. 4).


func before_each() -> void:
	TestKit.reset()


func test_unclear_death_writes_only_i_dont_know_and_opens_a_question() -> void:
	assert_true(ArcData.is_unclear_death("ravine_unknown"))
	assert_eq(ArcData.death_words("ravine_unknown"), ArcData.UNCLEAR_DEATH)
	assert_eq(ArcData.death_label("ravine_unknown"), ArcData.UNCLEAR_DEATH)
	assert_false(Knowledge.is_lead_open("what_killed_at_ravine"))
	TestKit.die("ravine_unknown")
	assert_true(Knowledge.is_lead_open("what_killed_at_ravine"), "зацепка-вопрос")
	assert_false(bool(Head.deaths[-1]["point"]), "зацепка — не факт: очка нет")


func test_unclear_death_still_gives_a_point_if_noah_learned_something_before() -> void:
	Knowledge.learn("horst_temper")
	TestKit.die("ravine_unknown")
	assert_true(bool(Head.deaths[-1]["point"]), "новая причина и новый факт до неё — как обычно")


func test_nothing_is_learned_in_the_moment_of_death() -> void:
	LoopManager.die("debug")
	var facts: int = Head.facts.size()
	Knowledge.learn("horst_temper")
	assert_eq(Head.facts.size(), facts, "в момент смерти факт не узнаётся")
	World.step()


func test_data_cannot_give_a_fact_with_death() -> void:
	var errors: Array[String] = []
	Rules.compile_effects(["learn:horst_temper", "die:debug"], "тест", errors)
	assert_eq(errors.size(), 1)
	assert_eq(World.data_errors, [] as Array[String], "в данных арки такого нет")


func test_ravine_at_night_is_an_unclear_death() -> void:
	# Ночью в темноте оврага не видно, что прилетело; днём там бой (без привязки к жизням).
	WorldState.step = Clock.time_to_step(2, 23, 30)
	var cell: Vector2i = Schedules.spots["ravine"][0]
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	World.step()
	assert_eq(str(Head.deaths[-1]["cause"]), "ravine_unknown")
