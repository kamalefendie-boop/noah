extends GutTest
## Три карты после смерти (тест 16): раздача от потока головы, связанные с причиной — первыми,
## стадия закрывает карты, после срыва одна под кляксой, загрузка показывает те же карты.


func before_each() -> void:
	TestKit.reset()


func _deal(seed_value: int, cause: String, stress: int, cracked: bool) -> Array[Dictionary]:
	TestKit.reset(seed_value)
	Head.stress = stress
	Head.cracked = cracked
	Head.skill_points = 1
	Development.deal(cause)
	return Head.skill_deal.duplicate(true)


func _count(deal: Array[Dictionary], key: String) -> int:
	var n: int = 0
	for c: Dictionary in deal:
		if bool(c[key]):
			n += 1
	return n


func test_same_seed_same_cards() -> void:
	assert_eq(_deal(7, "goblin_spear", 22, true), _deal(7, "goblin_spear", 22, true))
	var differs: bool = false
	for s: int in range(1, 30):
		if _deal(s, "goblin_spear", 0, false) != _deal(7, "goblin_spear", 0, false):
			differs = true
	assert_true(differs, "разные зёрна — разные раздачи")


func test_related_cards_come_first() -> void:
	for s: int in range(20):
		var deal: Array[Dictionary] = _deal(s, "goblin_blade", 0, false)
		assert_eq(deal.size(), 3)
		var first_two: Array = [deal[0]["skill"], deal[1]["skill"]]
		assert_true(first_two.has("throwing") and first_two.has("knife_close"), "смерть от ножа: метание и нож вблизи")
		assert_false(first_two.has(deal[2]["skill"]))


func test_stage_closes_cards() -> void:
	assert_eq(_count(_deal(3, "hanged", 0, false), "closed"), 0, "норма")
	assert_eq(_count(_deal(3, "hanged", 14, false), "closed"), 1, "кошмары")
	assert_eq(_count(_deal(3, "hanged", 22, false), "closed"), 2, "на грани")


func test_blot_only_after_breakdown() -> void:
	for s: int in range(10):
		assert_eq(_count(_deal(s, "hanged", 0, false), "blot"), 0)
		var deal: Array[Dictionary] = _deal(s, "hanged", 22, true)
		assert_eq(_count(deal, "blot"), 1)
		for c: Dictionary in deal:
			assert_false(bool(c["blot"]) and bool(c["closed"]), "под кляксой — не «закрыта»")


func test_blot_cannot_be_taken() -> void:
	var deal: Array[Dictionary] = _deal(5, "hanged", 0, true)
	for i: int in range(deal.size()):
		if bool(deal[i]["blot"]):
			assert_eq(Development.choose_card(i), "")
			assert_eq(Head.skill_points, 1)


func test_loading_mid_choice_shows_the_same_cards() -> void:
	var deal: Array[Dictionary] = _deal(9, "goblin_arrow", 14, false)
	LoopManager.save()
	Head.reset()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_eq(Head.skill_deal, deal)


func test_empty_deck_keeps_the_point() -> void:
	TestKit.reset()
	for sid: Variant in Development.skills:
		Head.skills[str(sid)] = Development.MAX_RANK
	Head.skill_points = 1
	Development.deal("hanged")
	assert_eq(Head.skill_deal.size(), 0)
	assert_eq(Head.skill_points, 1, "колода пуста — очко копится")


func test_leftover_points_deal_again() -> void:
	TestKit.reset()
	Head.skill_points = 2
	Development.deal("hanged")
	Development.choose_card(0)
	assert_eq(Head.skill_points, 1)
	assert_gt(Head.skill_deal.size(), 0, "очко осталось — новая раздача")


func test_scars_come_with_stages() -> void:
	TestKit.reset()
	TestKit.die("debug")  # +1
	assert_eq(Head.scars, [] as Array[String])
	Head.stress = 13
	TestKit.die("debug_heavy")
	var ids: Array[String] = []
	for sc: Dictionary in Development.scar_list():
		ids.append(str(sc["id"]))
	assert_eq(ids, ["shaking_hands", "nightmares"] as Array[String], "дрожь и кошмары — по шраму")
