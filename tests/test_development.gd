extends GutTest
## Развитие: навыки за новые смерти, стадии стресса, порча памяти, срыв (тест 10), конец игры.


func before_each() -> void:
	TestKit.reset()


func test_new_death_offers_skills_and_point_buys_rank() -> void:
	TestKit.die("debug")
	assert_eq(Head.skill_points, 1)
	assert_gt(Head.skill_offer.size(), 0, "после новой смерти предлагают навыки")
	assert_lte(Head.skill_offer.size(), Development.OFFER_SIZE)
	var s: String = Head.skill_offer[0]
	World.submit("skill:" + s)
	World.step()
	assert_eq(Head.skill_rank(s), 1)
	assert_eq(Head.skill_points, 0)
	assert_eq(Head.skill_offer.size(), 0)


func test_offer_follows_cause_and_teacher() -> void:
	var offer: Array[String] = Development.offer_for("goblin_spear")
	assert_true(offer.has("throwing"), "смерть от копья — метание")
	for s: String in offer:
		var req: Array = (ArcData.skills()[s] as Dictionary).get("requires", [])
		assert_true(req.is_empty() or Head.facts.has(str(req[0]).trim_prefix("fact:")), "%s: учитель известен" % s)


func test_stages() -> void:
	assert_eq(Development.stage()["id"], "normal")
	Head.stress = 14
	assert_eq(Development.stage()["id"], "nightmares")


func test_memory_corrupts_on_high_stress() -> void:
	Knowledge.learn(str((ArcData.facts()[1] as Dictionary)["id"]))
	Head.stress = 20
	TestKit.die("debug")
	assert_eq(Head.corrupted.size(), 1, "одна запись журнала стала неуверенной")


## Тест 10. «Ной сидит» детерминирован и кончается смертью Ноя.
func test_breakdown_is_deterministic_and_ends_in_death() -> void:
	var before: String = WorldState.fingerprint()
	var head_before: Dictionary = Head.to_dict()
	var a: Dictionary = Development.simulate_breakdown()
	var b: Dictionary = Development.simulate_breakdown()
	assert_eq(WorldState.fingerprint(), before, "мир вернулся как был")
	assert_eq_deep(Head.to_dict(), head_before)
	assert_eq(a["cause"], b["cause"])
	assert_eq(a["step"], b["step"])
	assert_ne(str(a["cause"]), "breakdown", "Ной погиб в мире, а не просто кончилось время")
	assert_eq((a["moments"] as Array).size(), (ArcData.breakdown_data()["moments"] as Array).size())


func test_first_limit_is_breakdown_second_is_game_over() -> void:
	Head.stress = Development.limit - 1
	watch_signals(Development)
	TestKit.die("debug")
	assert_signal_emitted(Development, "breakdown_ready")
	assert_true(Head.cracked)
	assert_eq(Head.stress, Development.after_breakdown)
	Head.stress = Development.limit - 1
	LoopManager.save()
	TestKit.die("debug")
	assert_signal_emitted(Development, "game_over")
	assert_true(SaveFile.read(TestKit.SAVE_PATH).is_empty(), "сохранение удалено")
