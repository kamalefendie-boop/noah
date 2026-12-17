extends GutTest
## Копилка роста (каркас, раздел 7; #120, шаг 1): очки копятся в жизни — понимание людей (грань — 1,
## слух — ½, порог — доля всего понимания арки) и «выжить» (целое очко за пару), тратятся на смерти.


func before_each() -> void:
	TestKit.reset()


func test_threshold_is_a_share_of_all_understanding() -> void:
	var total: int = Growth.understanding_total()
	assert_gt(total, 0)
	var per_arc: int = int(ArcData.stress_data()["points_per_arc"])
	assert_eq(Growth.point_threshold(), maxi(1, (total + per_arc / 2) / per_arc))


func test_facets_fill_the_bank_rumor_is_half_once_per_arc() -> void:
	var t: int = Growth.point_threshold()
	Faces.hear("sivy", "drinks")
	assert_eq(Head.bank + Head.skill_points * t, 1, "слух — половина грани")
	Faces.see("sivy", "drinks")
	assert_eq(Head.bank + Head.skill_points * t, 2, "увидел — грань целиком, разница доливается")
	Faces.see("sivy", "guards:agnes")
	assert_eq(Head.bank + Head.skill_points * t, 4)
	# Срыв откатывает память, но заново узнанное очков не даёт.
	var before: int = Head.bank + Head.skill_points * t
	Head.restore_memory({})
	assert_eq(Faces.level("sivy", "weakness"), 0)
	Faces.see("sivy", "drinks")
	assert_eq(Head.bank + Head.skill_points * t, before, "повторно узнанное после срыва — без очка")


func test_point_comes_with_a_thought() -> void:
	var thoughts: Array[String] = []
	Head.noah_thought.connect(func(kind: String, _text: String) -> void: thoughts.append(kind))
	Growth.understand("sivy.weakness", Growth.point_threshold())
	assert_eq(Head.skill_points, 1)
	assert_true(thoughts.has("point"))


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
	Faces.hear("sivy", "drinks")
	Head.survived.append("blade|sivy")
	assert_true(LoopManager.save())
	var bank: int = Head.bank
	Head.reset()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_eq(Head.bank, bank)
	assert_eq(int(Head.understood["sivy.weakness"]), 1)
	assert_eq(Head.survived, ["blade|sivy"] as Array[String])


func test_bank_marks() -> void:
	assert_eq(LifeWords.bank_marks(0, 0, 4), "○")
	assert_eq(LifeWords.bank_marks(2, 2, 4), "●●◑")
	assert_eq(LifeWords.bank_marks(7, 3, 4), "●●●●●+2◕")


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


func test_teacher_skill_is_not_understanding() -> void:
	var t: int = Growth.point_threshold()
	Faces.see("yon", "teaches:cooking")
	assert_eq(Head.bank + Head.skill_points * t, 0, "умение учителя — не грань, копилку не наполняет")
