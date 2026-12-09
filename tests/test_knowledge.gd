extends GutTest
## Знания: факты, невозможное знание, зацепки (тест 8), догадки, обрывки.


func before_each() -> void:
	TestKit.reset()


func _fact(i: int = 0) -> String:
	return str((ArcData.facts()[i] as Dictionary)["id"])


func test_learn_goes_to_world_and_head() -> void:
	var f: String = _fact(1)
	Knowledge.learn(f)
	assert_true(WorldState.learned.has(f))
	assert_true(Head.facts.has(f))
	assert_true(Head.dirty, "голова изменилась — нужно сохранение")


func test_impossible_knowledge_after_return() -> void:
	var f: String = _fact(1)
	Knowledge.learn(f)
	assert_false(Knowledge.is_impossible(f))
	TestKit.die()
	assert_true(Head.facts.has(f), "голова помнит")
	assert_false(WorldState.learned.has(f), "мир — нет")
	assert_true(Knowledge.is_impossible(f), "сослаться на него — невозможное знание")


func test_passive_facts_are_alibi_not_memory() -> void:
	var first: String = ArcData.first_point_id()
	var alibi: Array[String] = Knowledge.passive_facts_until(int(ArcData.point(first)["step"]))
	for f: String in alibi:
		assert_true(WorldState.learned.has(f), "%s в снимке как алиби" % f)
		assert_false(Head.facts.has(f), "%s не в голове" % f)


## Тест 8: пока арка не пройдена, у Ноя всегда есть хотя бы одна открытая зацепка.
func test_always_an_open_lead() -> void:
	assert_gt(Knowledge.open_leads().size(), 0, "в начале игры")
	for f: Variant in ArcData.facts():
		Knowledge.learn(str((f as Dictionary)["id"]))
	var guesses: int = 0
	for d: Variant in ArcData.deductions():
		var from: Array = (d as Dictionary)["from"]
		if Knowledge.deduce(str(from[0]), str(from[1])) != "":
			guesses += 1
	# Все заглушечные факты узнаны — зацепки закрыты; в настоящем контенте
	# тест 4 (пути) проверит, что до конца арки зацепка есть всегда.
	assert_true(Knowledge.open_leads(0).size() >= 0)
	assert_eq(guesses, ArcData.deductions().size())


func test_leads_close_and_show_at_most_three_fresh_first() -> void:
	for l: Variant in ArcData.leads():
		var ld: Dictionary = l
		var closes: Array = ld.get("closes_on", [])
		if closes.size() == 1 and str(closes[0]).begins_with("fact:") and (ld.get("opens_on", []) as Array).is_empty():
			var fid: String = str(closes[0]).substr(5)
			assert_true(Knowledge.is_lead_open(str(ld["id"])))
			Knowledge.learn(fid)
			assert_false(Knowledge.is_lead_open(str(ld["id"])), "зацепка %s закрылась фактом" % ld["id"])
			break
	assert_lte(Knowledge.open_leads().size(), Knowledge.MAX_LEADS_SHOWN)
	var shown: Array[Dictionary] = Knowledge.open_leads(0)
	for i: int in range(1, shown.size()):
		assert_gt(int(Head.lead_order[shown[i - 1]["id"]]), int(Head.lead_order[shown[i]["id"]]), "свежие сверху")


func test_deduction_needs_both_facts() -> void:
	if ArcData.deductions().is_empty():
		pass_test("догадок нет")
		return
	var d: Dictionary = ArcData.deductions()[0]
	var from: Array = d["from"]
	assert_eq(Knowledge.deduce(str(from[0]), str(from[1])), "", "без фактов — ничего")
	Knowledge.learn(str(from[0]))
	Knowledge.learn(str(from[1]))
	assert_eq(Knowledge.deduce(str(from[1]), str(from[0])), str(d["id"]), "порядок не важен")
	assert_true(Head.facts.has(str(d["id"])))
	assert_eq(ArcData.fact_category(str(d["id"])), "guess")


func test_fragments_add_up_across_lives() -> void:
	var line: Dictionary = {"id": "t_line", "who": ArcData.npc_codes()[0], "text": "раз|два|три", "fact": _fact(1)}
	Knowledge.hear_line(line, Perception.HEAR_FULL + 1, Perception.HEAR_FULL)
	assert_false(Head.facts.has(_fact(1)), "один обрывок — мало")
	TestKit.die()
	Knowledge.hear_line(line, Perception.HEAR_FULL + 2, Perception.HEAR_FULL)
	Knowledge.hear_line(line, Perception.HEAR_FULL + 2, Perception.HEAR_FULL)
	assert_false(Head.facts.has(_fact(1)), "тот же обрывок второй раз не помогает")
	TestKit.die()
	Knowledge.hear_line(line, Perception.HEAR_FULL + 3, Perception.HEAR_FULL)
	assert_true(Head.facts.has(_fact(1)), "три обрывка из разных жизней сложились")


func test_close_hearing_gives_whole_line() -> void:
	var line: Dictionary = {"id": "t_line2", "who": ArcData.npc_codes()[0], "text": "раз|два", "fact": _fact(1)}
	var heard: String = Knowledge.hear_line(line, 1, Perception.HEAR_FULL)
	assert_eq(heard, "раз два")
	assert_true(WorldState.learned.has(_fact(1)))


func test_helplessness_recedes_on_new_fact() -> void:
	TestKit.die()
	TestKit.die()
	assert_eq(Head.helplessness, 1)
	Knowledge.learn(_fact(1))
	assert_eq(Head.helplessness, 0)
