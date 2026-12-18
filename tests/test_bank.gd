extends GutTest
## Копилка роста (каркас, раздел 7; #120; решение автора 17.12, #284): очко дают бой с новым противником
## (одно на бой) и «выжить» (та же угроза снова, Ной жив); знание людей — нет. Потолок за арку — в данных.


func before_each() -> void:
	TestKit.reset()


func test_knowing_people_gives_no_points() -> void:
	Faces.hear("sivy", "drinks")
	Faces.see("sivy", "drinks")
	Faces.see("sivy", "guards:agnes")
	Faces.see("yon", "teaches:cooking")
	assert_eq(Head.skill_points, 0, "знание людей копилку не наполняет (решение 17.12)")


func test_fight_with_new_foes_is_one_point() -> void:
	var thoughts: Array[String] = []
	Head.noah_thought.connect(func(kind: String, _text: String) -> void: thoughts.append(kind))
	Growth.fought(["kind:spear", "kind:cutter"] as Array[String])
	assert_eq(Head.skill_points, 1, "двое новых в одном бою — одно очко")
	assert_true(thoughts.has("point"))
	Growth.fought(["kind:spear"] as Array[String])
	assert_eq(Head.skill_points, 1, "с этим уже бился — без очка")
	Growth.fought(["kind:spear", "sivy"] as Array[String])
	assert_eq(Head.skill_points, 2, "среди прежних новый — очко")


func test_points_stop_at_the_arc_cap() -> void:
	var cap: int = Growth.points_cap()
	assert_eq(cap, 15, "первая арка — 15 (stress.json)")
	Head.arc_points = cap - 1
	Growth.fought(["kind:spear"] as Array[String])
	Growth.fought(["kind:cutter"] as Array[String])
	assert_eq(Head.skill_points, 1, "сверх потолка очков нет")
	assert_eq(Head.fought.size(), 2, "противники всё равно засчитаны")


func test_survive_the_same_threat_once_per_pair() -> void:
	LoopManager.die("debug", DeathMark.NO_CELL, "sivy")
	World.step()
	TestKit.wait_unfrozen()
	Head.stress = 5
	Growth.survived("sivy", "poison")
	assert_eq(Head.skill_points, 0, "способ «отладка» выживается в бою, не ядом")
	Growth.survived("yon", "combat")
	assert_eq(Head.skill_points, 0, "Йон Ноя не убивал")
	Growth.survived("sivy", "combat")
	assert_eq(Head.skill_points, 1, "та же угроза сработала, а Ной жив — очко")
	assert_eq(Head.stress, 5 - int(ArcData.stress_data()["relief"]["overcome"]), "преодоление снимает стресс")
	Growth.survived("sivy", "combat")
	assert_eq(Head.skill_points, 1, "каждая пара — один раз")


func test_points_are_spent_on_death_and_cards_can_be_skipped() -> void:
	TestKit.die()
	assert_true(Head.skill_deal.is_empty(), "ноль очков — нет карт")
	Head.skill_points = 1
	TestKit.wait_unfrozen()
	TestKit.die()
	assert_false(Head.skill_deal.is_empty(), "очко — карты на смерти")
	Development.skip_cards()
	assert_true(Head.skill_deal.is_empty())
	assert_eq(Head.skill_points, 1, "карту можно не брать — очко остаётся")


func test_bank_survives_save() -> void:
	Growth.fought(["kind:spear"] as Array[String])
	Head.survived.append("blade|sivy")
	assert_true(LoopManager.save())
	Head.reset()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_eq(Head.arc_points, 1)
	assert_eq(Head.fought, ["kind:spear"] as Array[String])
	assert_eq(Head.survived, ["blade|sivy"] as Array[String])


func test_bank_marks() -> void:
	assert_eq(LifeWords.bank_marks(0), "")
	assert_eq(LifeWords.bank_marks(2), "●●")
	assert_eq(LifeWords.bank_marks(7), "●●●●●+2")


func test_cards_by_way_and_by_what_was_survived() -> void:
	LoopManager.die("debug", DeathMark.NO_CELL, "sivy")
	World.step()
	TestKit.wait_unfrozen()
	Head.deaths[0]["way"] = "blade"  # как будто Сивый зарубил
	Growth.survived("sivy", "combat")
	assert_eq(Head.survived_life, ["blade"] as Array[String])
	Head.skill_points = 3
	TestKit.die("debug")
	var dealt: Array[String] = []
	for c: Dictionary in Head.skill_deal:
		dealt.append(str(c["skill"]))
	assert_true(dealt.has("knife_close"), "пережил клинок — карта ножа вблизи среди связанных")
	assert_true(Head.survived_life.is_empty(), "новая жизнь — пережитое с нуля")

