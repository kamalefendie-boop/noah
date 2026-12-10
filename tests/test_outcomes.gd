extends GutTest
## Исходы (тест 13): каталог, эпилог по условиям, летопись и наследие, память дара, экран итога.


func before_each() -> void:
	TestKit.reset()


func _e(list: Array) -> Array[Dictionary]:
	var errors: Array[String] = []
	var out: Array[Dictionary] = Rules.compile_effects(list, "тест", errors)
	assert_eq(errors, [] as Array[String])
	return out


func test_catalog_is_checked_at_load() -> void:
	assert_true(Outcomes.catalog.has("averted"))
	assert_true(Outcomes.catalog.has("ambush"))
	var errors: Array[String] = []
	Rules.compile_effects(["arc_end:no_such"], "тест", errors)
	assert_false(errors.is_empty(), "исход не из каталога — ошибка загрузки")


func test_epilogue_follows_the_world_and_noah() -> void:
	World.apply(_e(["object:wine_barrel=drugged"]))
	Head.stress = 0
	var calm: Dictionary = Outcomes.compose("averted")
	assert_has(calm["epilogue"], "Йон долго ругался из-за испорченного вина. Ной молчал.")
	assert_has(calm["epilogue"], "Ной прожил эти дни почти без следа. Почти.")
	Head.stress = 20
	var dark: Dictionary = Outcomes.compose("averted")
	assert_does_not_have(dark["epilogue"], "Ной прожил эти дни почти без следа. Почти.")
	assert_has(dark["epilogue"], "Ной больше не плачет, когда просыпается. Это пугает его сильнее, чем кошмары.")
	var other: Dictionary = Outcomes.compose("ambush")
	assert_does_not_have(other["epilogue"], "Йон долго ругался из-за испорченного вина. Ной молчал.",
			"строка только для своего исхода")


func test_arc_end_writes_chronicle_legacy_and_gift() -> void:
	World.apply(_e(["set:camp_warned", "out:sivy=dead"]))
	World.apply(_e(["arc_end:ambush"]))
	assert_eq(WorldState.arc_outcome, "ambush")
	assert_eq(Head.chronicle.size(), 1)
	var rec: Dictionary = Head.chronicle[0]
	assert_eq(rec["outcome"], "ambush")
	assert_eq(rec["title"], str(Outcomes.catalog["ambush"]["title"]))
	assert_has(Head.legacy, "arc1:outcome=ambush")
	assert_has(Head.legacy, "arc1:out:sivy=dead")
	assert_has(Head.legacy, "arc1:flag:camp_warned")
	assert_eq(Outcomes.found_outcomes("arc1"), ["ambush"] as Array[String])
	assert_eq(LoopManager.last_record()["outcome"], "ambush")


func test_gift_survives_new_game_and_is_copied_into_head() -> void:
	World.apply(_e(["arc_end:averted"]))
	LoopManager.new_game(777)
	assert_eq(WorldState.arc_outcome, "", "новое прохождение — новая арка")
	assert_eq(Head.chronicle.size(), 0)
	assert_eq(Head.gift, ["arc1:outcome=averted"] as Array[String])
	assert_eq(int(Outcomes.read_gift()["playthroughs"]), 1)
	# Строка эпилога про «однажды эта ночь кончилась иначе» видит память дара.
	var rec: Dictionary = Outcomes.compose("ambush")
	assert_has(rec["epilogue"], "Ему кажется, что однажды эта ночь прошла тихо. Только не в этот раз.")


func test_board_shows_found_and_silhouettes() -> void:
	World.apply(_e(["arc_end:averted"]))
	var board: Array[Dictionary] = Outcomes.board("averted")
	assert_eq(board.size(), Outcomes.catalog.size())
	for o: Dictionary in board:
		assert_eq(bool(o["found"]), o["id"] == "averted")


func test_chronicle_survives_save_and_load() -> void:
	World.apply(_e(["arc_end:averted"]))
	LoopManager.save()
	var head_before: Dictionary = Head.to_dict()
	Head.reset()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_eq(Head.to_dict(), head_before)
	assert_eq(LoopManager.last_record()["outcome"], "averted")


func test_passive_run_does_not_fix_outcomes() -> void:
	SnapshotBuilder.building = true
	World.apply(_e(["arc_end:averted"]))
	SnapshotBuilder.building = false
	assert_eq(Head.chronicle.size(), 0)
	assert_eq(Outcomes.found_outcomes("arc1"), [] as Array[String])
