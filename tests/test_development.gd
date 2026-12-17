extends GutTest
## Развитие: навыки за новые смерти, стадии стресса, порча памяти, срыв (тест 10), конец игры.


func before_each() -> void:
	TestKit.reset()


func test_new_death_deals_cards_and_point_buys_rank() -> void:
	Head.skill_points = 1  # очко из копилки (#120): смерть его тратит на карты
	TestKit.die("debug")
	assert_eq(Head.skill_points, 1)
	assert_gt(Head.skill_deal.size(), 0, "после новой смерти на столе карты")
	assert_lte(Head.skill_deal.size(), Development.CARDS)
	var s: String = str(Head.skill_deal[0]["skill"])
	assert_eq(Development.choose_card(0), s)
	assert_eq(Head.skill_rank(s), 1)
	assert_eq(Head.skill_points, 0)
	assert_eq(Head.skill_deal.size(), 0)


func test_deck_needs_the_teacher() -> void:
	assert_false(Development.deck().has("cooking"), "учитель не известен — ремесла нет в колоде")
	assert_false(Development.deck().has("herbs_wounds"))
	Faces.see("yon", "teaches:cooking")
	assert_true(Development.deck().has("cooking"), "видел учителя за работой (#120)")
	Head.relieved.append("closeness:hilda")
	assert_true(Development.deck().has("herbs_wounds"), "или был с ним близок")


func test_stages() -> void:
	assert_eq(Development.stage()["id"], "normal")
	Head.stress = 14
	assert_eq(Development.stage()["id"], "nightmares")


func test_memory_corrupts_on_high_stress() -> void:
	Knowledge.learn(str((ArcData.facts()[1] as Dictionary)["id"]))
	Head.stress = 20
	TestKit.die("debug")
	assert_eq(Head.corrupted.size(), 1, "одна запись журнала стала неуверенной")


## Тест 10. Срыв — сразу откат в выбранную точку, без прогона мира (#219): мир — снимок точки.
func test_breakdown_rolls_back_at_once() -> void:
	Head.stress = Development.limit - 1
	watch_signals(Development)
	TestKit.die("debug")
	assert_signal_emitted(Development, "broke_down")
	assert_eq(Head.current_point, str(Head.deaths[Head.deaths.size() - 1]["to"]))
	var snap: Dictionary = Snapshots.for_point(Head.current_point)
	assert_eq(WorldState.step, int(snap["step"]), "мир — снимок точки, вперёд не считался")
	assert_eq([WorldState.noah_x, WorldState.noah_y], [int((snap["noah"] as Array)[0]), int((snap["noah"] as Array)[1])])


func test_first_limit_is_breakdown_second_ends_arc() -> void:
	Head.stress = Development.limit - 1
	watch_signals(Development)
	TestKit.die("debug")
	assert_signal_emitted(Development, "broke_down")
	assert_true(Head.cracked)
	assert_eq(Head.stress, Development.after_breakdown)
	Head.stress = Development.limit - 1
	LoopManager.save()
	TestKit.die("debug")
	assert_eq(WorldState.arc_outcome, Outcomes.worst_outcome(), "второй предел — худший исход арки (#119)")
	assert_false(SaveFile.read(TestKit.SAVE_PATH).is_empty(), "сохранение цело")
