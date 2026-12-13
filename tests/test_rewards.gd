extends GutTest
## Ревью наград (10 декабря 2026): мысль Ноя на кнопке облегчения и реакция после (R2, R6; с ревью
## избыточности B6 — облегчение снимает целиком, стадия высшая достигнутая, мыслей три); у обещания вина срок, кредитор приходит сам, трепачу
## не верят, в бою бережёт только кредитор, пока срок не вышел (R5).


func before_each() -> void:
	TestKit.reset()


func _thoughts() -> Dictionary:
	return ArcData.stress_data()["relief_thoughts"]


# --- облегчение ---------------------------------------------------------------------

## B6: шрам остаётся, даже если стало легче — облегчение снимает целиком, стадия не откатывается.
func test_relief_is_whole_and_the_stage_stays() -> void:
	var full: int = int(Development.relief["closeness"])
	Head.stress = 10  # ровно начало «кошмаров»
	Development.note_stage()
	Development.closeness("shchuka")
	assert_eq(Head.stress, 10 - full, "ниже начала стадии — можно")
	assert_true(Head.relieved.has("closeness:shchuka"))
	assert_eq(str(Development.stage()["id"]), "nightmares", "кошмары уже не уйдут")
	Head.stress = 0
	Development.closeness("hilda")
	assert_false(Head.relieved.has("closeness:hilda"), "снимать нечего — отметка осталась")


func test_highest_stage_is_remembered_after_death_and_in_the_save() -> void:
	Head.stress = 9
	TestKit.die("debug")
	assert_gte(Head.stress, 10)
	assert_eq(str(Development.stage()["id"]), "nightmares")
	Development.closeness("shchuka")
	assert_lt(Head.stress, 10, "облегчение опустило стресс ниже начала стадии")
	assert_eq(str(Development.stage()["id"]), "nightmares", "а кошмары остались")
	LoopManager.save()
	Head.reset()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_eq(str(Development.stage()["id"]), "nightmares", "высшая стадия — в сохранении")


func test_thought_on_the_closeness_button() -> void:
	var t: Dictionary = _thoughts()
	Head.stress = 10
	assert_eq(Actions.thought("sit_with_shchuka"), str(t["need"]))
	Head.stress = 0
	assert_eq(Actions.thought("sit_with_shchuka"), "Сейчас и так ничего")
	watch_signals(Development)
	Development.closeness("shchuka")
	assert_signal_not_emitted(Development, "relieved_now", "нет ложной мысли об облегчении")
	assert_false(Head.relieved.has("closeness:shchuka"))
	Head.stress = 3
	Head.scars.append("numb")
	assert_eq(Actions.thought("sit_with_shchuka"), str(t["numb"]), "«Онемевший» — уже не так греет")
	Head.scars.erase("numb")
	Development.closeness("shchuka")
	assert_signal_emitted(Development, "relieved_now", "после — реакция Ноя")
	assert_eq(Head.stress, 3 - int(Development.relief["closeness"]), "отметкой можно воспользоваться позже")
	assert_eq(Actions.thought("sit_with_shchuka"), str(t["spent"]), "с этим человеком уже было")


func test_big_revenge_always_shows_its_price() -> void:
	assert_eq(Actions.thought("b:stab:sivy"), "", "без смертельной обиды — просто убийство, мысли нет")
	Development.add_grudge("sivy", "mortal")
	Head.stress = 0
	assert_eq(Actions.thought("b:stab:sivy"), str(_thoughts()["revenge"]), "даже когда снимать нечего")


func test_spite_needs_a_petty_grudge() -> void:
	assert_eq(Actions.thought("spite_yon_porridge"), "")
	Development.add_grudge("yon", "petty")
	assert_eq(Actions.thought("spite_yon_porridge"), "Сейчас и так ничего")
	Development.spite("yon")
	assert_false(Head.relieved.has("spite:yon"))
	Head.stress = 3
	assert_eq(Actions.thought("spite_yon_porridge"), str(_thoughts()["need"]))


# --- обещание вина -------------------------------------------------------------------

func _promise_to(code: String) -> void:
	WorldState.catch_offer = {"by": code, "what": "place"}
	Catches.answer("promise", WorldState.step)
	assert_eq(int(WorldState.npc_state(code, "debt")), 1)


func test_promise_lasts_to_the_end_of_the_next_part_of_day() -> void:
	WorldState.step = Clock.time_to_step(2, 13, 0)  # полдень
	_promise_to("yon")
	assert_eq(int(WorldState.npcs["yon"]["debt_until"]), Clock.time_to_step(2, 22, 0), "до конца вечера")
	assert_true(Catches.owed_in_time("yon"))
	assert_false(Catches.can_promise("yon"), "уже должен")


## «Долг виден»: мысль Ноя, когда пообещал, и пометка при наведении; значка над головой нет.
func test_debt_is_visible_as_a_thought_and_on_hover() -> void:
	var said: Array[String] = []
	var on_thought: Callable = func(kind: String, text: String) -> void:
		assert_eq(kind, "debt", "вид мысли — долг (состояние)")
		said.append(text)
	World.noah_thought.connect(on_thought)
	WorldState.step = Clock.time_to_step(2, 13, 0)
	assert_eq(Catches.debt_mark("yon"), "", "не должен — пометки нет")
	_promise_to("yon")
	World.noah_thought.disconnect(on_thought)
	assert_eq(said.size(), 1, "мысль — одна строка, когда долг появился")
	assert_true(said[0].contains(ArcData.npc_name("yon")), "мысль называет кредитора")
	assert_eq(Catches.debt_mark("yon"), "я должен вина")
	WorldState.npcs["yon"]["debt_until"] = -1
	assert_eq(Catches.debt_mark("yon"), "я должен вина — срок вышел")


func test_paid_in_time_can_promise_again() -> void:
	_promise_to("yon")
	WorldState.give_item("wine_jug")
	Catches.pay("yon")
	assert_eq(int(WorldState.npc_state("yon", "debt")), 0)
	assert_eq(int(WorldState.npcs["yon"]["debt_until"]), 0)
	assert_true(Catches.can_promise("yon"), "отдал в срок — можно снова")


func test_broken_promise_creditor_comes_and_nobody_believes_any_more() -> void:
	var no_entries: Array[Dictionary] = []
	Schedules.entries["yon"] = no_entries
	var noah: Vector2i = WorldState.noah_cell()
	var yon: Dictionary = WorldState.npcs["yon"]
	yon["x"] = noah.x + 4
	yon["y"] = noah.y
	yon["path"] = []
	yon["out"] = ""
	(yon["states"] as Dictionary)["awake"] = 1
	_promise_to("yon")
	yon["debt_until"] = WorldState.step + 1  # срок почти вышел
	var wounds: int = WorldState.noah_wounds
	var guard: int = 0
	while int(WorldState.npc_state("yon", "debt")) > 0 and guard < 400:
		World.step()
		guard += 1
	assert_lt(guard, 400, "кредитор дошёл до Ноя")
	assert_eq(WorldState.noah_wounds, wounds + 1, "бьёт на полраны")
	assert_true(bool(WorldState.flags.get("liar", false)), "при всех назвал треплом")
	assert_false(Catches.can_promise("laska"), "обещаниям Ноя не верит никто")
	assert_false(Catches.owed_in_time("yon"), "долг закрыт — и не бережёт")
	assert_true(Development.has_grudge("yon", "petty"))


func test_creditor_guards_only_while_the_promise_holds() -> void:
	_promise_to("laska")
	assert_true(Catches.owed_in_time("laska"))
	WorldState.step = int(WorldState.npcs["laska"]["debt_until"])
	assert_false(Catches.owed_in_time("laska"), "срок вышел — уже не бережёт")
