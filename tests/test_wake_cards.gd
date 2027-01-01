extends GutTest
## Карты навыков на пробуждении, которое закрепило точку возврата (#695): осторожный игрок
## получает навыки, не умирая.


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	WorldState.combat = {}
	Combat.no_quiet = false


func _fight() -> void:
	Combat.no_quiet = true
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	Combat.start("goblin_ravine")
	assert_false(WorldState.combat.is_empty())


func _wake_after(minutes: int) -> void:
	TestKit.steps(minutes * Clock.STEPS_PER_MINUTE)
	LoopManager.note_wake()
	World.step()


func _skills() -> Array[String]:
	var out: Array[String] = []
	for c: Dictionary in Head.skill_deal:
		out.append(str(c["skill"]))
	return out


func test_only_the_wake_that_fixes_the_point_deals() -> void:
	Head.skill_points = 1
	_wake_after(30)
	assert_true(Head.skill_deal.is_empty(), "первое пробуждение точку не двигает — карт нет")
	_wake_after(30)
	assert_eq(Head.current_point, str(Head.wakes[0]["id"]))
	assert_eq(Head.skill_deal.size(), Development.CARDS, "точка закрепилась — карты")
	assert_true(Head.wake_deal)
	assert_eq(Head.skill_points, 1, "очко тратит выбор, а не раздача")


func test_no_points_no_cards() -> void:
	_wake_after(30)
	_wake_after(30)
	assert_true(Head.skill_deal.is_empty())
	assert_false(Head.wake_deal)


func test_nap_does_not_deal() -> void:
	Head.skill_points = 1
	_wake_after(30)
	Body.lie_down()
	TestKit.steps(30 * Clock.STEPS_PER_MINUTE)
	Body.wake()
	World.step()
	assert_true(Head.skill_deal.is_empty(), "дрёма точку не двигает")


func test_points_are_dealt_one_by_one_and_can_be_kept() -> void:
	Head.skill_points = 2
	_wake_after(30)
	_wake_after(30)
	assert_ne(Development.choose_card(0), "")
	assert_eq(Head.skill_points, 1)
	assert_false(Head.skill_deal.is_empty(), "второе очко — вторая раздача")
	assert_true(Head.wake_deal)
	Development.skip_cards()
	assert_eq(Head.skill_points, 1, "не взял — очко остаётся")
	_wake_after(30)
	assert_false(Head.skill_deal.is_empty(), "точка ушла дальше — карты снова")


func test_return_to_the_point_does_not_deal_twice() -> void:
	Head.skill_points = 1
	_wake_after(30)
	_wake_after(30)
	var point: String = Head.current_point
	assert_ne(Development.choose_card(0), "")
	TestKit.die()
	assert_eq(Head.current_point, point)
	assert_true(Head.skill_deal.is_empty(), "очко потрачено — после возврата карт нет")
	TestKit.wait_unfrozen()
	_wake_after(30)
	assert_eq(Head.current_point, point, "точка на месте")
	assert_true(Head.skill_deal.is_empty())


func test_unmade_choice_survives_death_and_is_not_doubled() -> void:
	Head.skill_points = 1
	_wake_after(30)
	_wake_after(30)
	var deal: Array[Dictionary] = Head.skill_deal.duplicate(true)
	TestKit.die()
	assert_eq(Head.skill_deal, deal, "умер, не выбрав, — на столе те же карты")
	assert_false(Head.wake_deal, "но в шапке уже смерть")
	assert_eq(Head.skill_points, 1)


func test_loading_mid_choice_shows_the_same_cards() -> void:
	Head.skill_points = 1
	Head.faced_life.append("blade")
	_wake_after(30)
	_wake_after(30)
	var deal: Array[Dictionary] = Head.skill_deal.duplicate(true)
	assert_true(LoopManager.save())
	Head.reset()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_eq(Head.skill_deal, deal)
	assert_true(Head.wake_deal)
	assert_eq(Head.faced_life, ["blade"] as Array[String])


func test_world_is_the_same_with_and_without_cards() -> void:
	_wake_after(30)
	_wake_after(30)
	TestKit.steps(600)
	var without: String = WorldState.fingerprint()
	TestKit.reset()
	Head.skill_points = 1
	_wake_after(30)
	_wake_after(30)
	assert_false(Head.skill_deal.is_empty())
	TestKit.steps(600)
	assert_eq(WorldState.fingerprint(), without, "раздача мир не трогает")


func test_new_foe_counts_as_the_threat() -> void:
	for s: int in range(12):
		TestKit.reset(s + 1)
		Growth.fought(["kind:cutter"] as Array[String], false, {"kind:cutter": "noose"})
		assert_eq(Head.faced_life, ["noose"] as Array[String])
		Growth.fought(["kind:cutter"] as Array[String], false, {"kind:cutter": "blade"})
		assert_eq(Head.faced_life, ["noose"] as Array[String], "знакомый противник — не новый")
		_wake_after(1)
		_wake_after(1)
		var first: Array[String] = _skills().slice(0, 2)
		assert_true(first.has("stealth") and first.has("sleight"), "две карты — от новой угрозы")


func test_faced_foes_do_not_change_death_cards_and_end_with_the_life() -> void:
	Head.skill_points = 1
	Development.deal("hanged")
	var plain: Array[Dictionary] = Head.skill_deal.duplicate(true)
	TestKit.reset()
	Head.skill_points = 1
	Head.faced_life.append("blade")
	Development.deal("hanged")
	assert_eq(Head.skill_deal, plain)
	TestKit.die()
	assert_true(Head.faced_life.is_empty(), "новая жизнь — с нуля")


func test_real_fight_tells_what_the_foe_threatened_with() -> void:
	WorldState.step = Clock.time_to_step(2, 12, 0)
	_fight()
	var ways: Array[String] = []
	for uid: String in Combat.unit_ids(WorldState.combat):
		var u: Dictionary = WorldState.combat["units"][uid]
		if str(u["side"]) != Combat.OURS and uid != Combat.NOAH:
			ways.append(ArcData.death_way(str(u["cause"])))
	Combat._end(WorldState.combat, "win")
	assert_gt(Head.faced_life.size(), 0)
	for w: String in Head.faced_life:
		assert_true(ways.has(w), w)


func test_cards_wait_for_a_quiet_minute_and_do_not_speak_of_death() -> void:
	var hud := Hud.new()
	add_child_autofree(hud)
	hud.return_line = "Слова о смерти"
	Head.skill_points = 1
	_wake_after(30)
	_wake_after(30)
	_fight()
	hud.refresh()
	assert_false(hud.skill_panel.visible, "не поверх боя")
	WorldState.combat = {}
	hud.refresh()
	assert_true(hud.skill_panel.visible, "бой кончился — карты")
	assert_true(hud.wants_pause(), "мир стоит, пока Ной выбирает")
	for l: Node in hud.skill_box.find_children("*", "Label", true, false):
		assert_ne((l as Label).text, "Слова о смерти")
