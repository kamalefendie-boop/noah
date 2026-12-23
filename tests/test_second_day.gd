extends GutTest
## Второй день глазами новичка (#537): ожидание не проматывает дела и не роняет Ноя с ног, приказ слышно
## сразу, во внутренних словах нет кодов.


func before_each() -> void:
	TestKit.reset()
	Thoughts.clear()


func after_each() -> void:
	Thoughts.clear()


func _reasons() -> Array[String]:
	var out: Array[String] = []
	Errands.auto_stopped.connect(func(r: String) -> void: out.append(r))
	return out


func test_new_errand_ends_the_wait() -> void:
	var e: Dictionary = {}
	for row: Dictionary in Errands.errands:
		if int(row["from"]) > WorldState.step + Clock.STEPS_PER_HOUR:
			e = row
			break
	assert_false(e.is_empty(), "в арке есть поручение позже")
	WorldState.step = int(e["from"]) - 5
	WorldState.wait_until = int(e["to"])
	var why: Array[String] = _reasons()
	for i: int in 8:
		Errands.on_step(WorldState.step)
		WorldState.step += 1
	assert_eq(WorldState.wait_until, -1)
	assert_eq(why, ["errand"] as Array[String])
	assert_string_contains(DayTasks.stop_words("errand", WorldState.step), "Зовут")


func test_wait_stops_before_noah_drops() -> void:
	WorldState.errand = {}
	var edge: int = int(Growth.stage()["collapse_hours"]) * Clock.STEPS_PER_HOUR
	WorldState.noah_woke_at = WorldState.step - edge + 3
	WorldState.noah_still_since = WorldState.step
	WorldState.wait_until = WorldState.step + 10 * Clock.STEPS_PER_HOUR
	var why: Array[String] = _reasons()
	for i: int in 6:
		Body.on_step(WorldState.step)
		WorldState.step += 1
	assert_eq(why, ["tired"] as Array[String])
	assert_false(Body.asleep(), "ещё на ногах: лечь можно самому")
	WorldState.wait_until = WorldState.step + 100
	Body.on_step(WorldState.step)
	assert_gt(WorldState.wait_until, 0, "предупредили один раз — дальше решает игрок")


func test_order_is_heard_at_once_and_stale_warning_is_dropped() -> void:
	Thoughts.push("lead_open", "Кто это?")
	Thoughts.tick(0.0)
	assert_eq(Thoughts.text(), "Кто это?")
	Thoughts.tick(20.0)
	assert_eq(Thoughts.text(), "")
	Thoughts.push("lead_open", "И зачем?")
	Thoughts.push("event", "Зовут к котлу.")
	Thoughts.tick(0.1)
	assert_eq(Thoughts.text(), "Зовут к котлу.", "приказ не ждёт шага Ноя")
	Thoughts.tick(20.0)
	assert_eq(Thoughts.text(), "", "остальные ждут")
	Thoughts.push("collapsing", "Сейчас упаду.")
	Thoughts.drop("collapsing")
	Thoughts.tick(0.1)
	assert_eq(Thoughts.text(), "")
	Thoughts.step_taken()
	Thoughts.tick(0.1)
	assert_eq(Thoughts.text(), "И зачем?")


func test_people_page_has_no_codes() -> void:
	var labels: Dictionary = ArcData.load_json("res://data/traits.json")["facets"]
	for facet: String in StateSchema.FACETS:
		assert_true(labels.has(facet), "у грани %s есть подпись" % facet)


func test_player_knows_what_the_next_catch_costs() -> void:
	var who: String = "yon"
	var quiet: QuietThoughts = QuietThoughts.new()
	WorldState.give_item(Actions.STONE_ITEM)
	quiet.reset()
	var ladder: int = (Catches._ladders[who] as Array).size()
	WorldState.npcs[who]["catches"] = ladder
	assert_eq(str(Catches.standing_with(who)["next"]), "flog")
	quiet.update()
	Thoughts.tick(0.1)
	assert_string_contains(Thoughts.text(), "выпорют при всех")
	WorldState.catch_offer = {"by": who, "what": ""}
	assert_string_contains(str(Catches.options()[-1]["text"]), "выпорют")
	WorldState.catch_offer = {}
	Thoughts.clear()
	WorldState.take_item(Actions.STONE_ITEM)
	Catches.punish(who)
	assert_true(Catches.is_outcast())
	quiet.update()
	Thoughts.tick(0.1)
	assert_string_contains(Thoughts.text(), "повесят")
	assert_string_contains(Thoughts.text(), "Забрали: " + ArcData.item_name(Actions.STONE_ITEM).to_lower())
	WorldState.catch_offer = {"by": who, "what": ""}
	assert_string_contains(str(Catches.options()[-1]["text"]), "повесят")


func test_thought_already_read_does_not_come_back() -> void:
	Thoughts.push("face", "Запомню его.")
	Thoughts.tick(0.1)
	Thoughts.tick(2.0)
	Thoughts.push("warned", "Сюда нельзя.")
	assert_eq(Thoughts.text(), "Сюда нельзя.")
	Thoughts.step_taken()
	Thoughts.tick(20.0)
	assert_eq(Thoughts.text(), "", "прочитанное второй раз не показываем")
	Thoughts.push("face", "Запомню и этого.")
	Thoughts.step_taken()
	Thoughts.tick(0.1)
	Thoughts.push("warned", "Назад!")
	Thoughts.step_taken()
	Thoughts.tick(20.0)
	assert_eq(Thoughts.text(), "Запомню и этого.", "прерванное сразу — покажем")


func test_far_line_of_one_piece_sounds_whole() -> void:
	assert_eq(Knowledge.hear_line({"id": "t_one", "who": "yon", "text": "Вчерашнее."}, 4, 2), "Вчерашнее.")
	assert_eq(Knowledge.hear_line({"id": "t_two", "who": "yon", "text": "Живой.|Соли мало."}, 4, 2), "…Живой…")
