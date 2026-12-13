extends GutTest
## Тест 17. Цена смерти (раздел 5, «Смерть», пп. 4–5; раздел 16): «новое» одно для всего; очко —
## за причину, которая ещё не давала очка, если в жизни было новое (причина не сгорает); без нового —
## +1 без очка; повторная без нового — +2; тяжёлая — +2;
## тяжёлая повторная без нового — тоже +2: не перемножаются (ревью наград R1); важный факт и спасение
## снимают стресс один раз за арку.


func before_each() -> void:
	TestKit.reset()


func _state() -> Array:
	return [Head.skill_points, Head.stress]


func test_death_cost_table() -> void:
	TestKit.die("debug")
	assert_eq(_state(), [0, 1], "новая, ничего не узнал: +1, без очка")
	assert_eq(Head.skill_deal.size(), 0, "без очка карт нет")
	TestKit.die("debug")
	assert_eq(_state(), [0, 3], "повтор без нового: вдвое")
	Knowledge.learn("horst_temper")
	TestKit.die("debug")
	assert_eq(_state(), [1, 4], "повтор, но узнал новое: +1 и очко — причина ещё не платила")
	Knowledge.learn("sivy_drinks_evenings")
	TestKit.die("debug_heavy")
	assert_eq(_state(), [2, 6], "новая тяжёлая с новым знанием: +2 и очко")
	assert_gt(Head.skill_deal.size(), 0, "очко — карты на столе")
	TestKit.die("debug_heavy")
	assert_eq(_state(), [2, 8], "повтор тяжёлой без нового: +2, не +4 — берётся большее")
	Head.note_new()
	TestKit.die("debug")
	assert_eq(_state(), [2, 9], "причина уже платила — второго очка не даст")
	var points: Array = []
	for d: Dictionary in Head.deaths:
		points.append(d["point"])
	assert_eq(points, [false, false, true, true, false, false])


func test_important_fact_relieves_once_per_arc() -> void:
	assert_true(ArcData.fact_important("dogs_bark_at_night"), "заглушка: важный факт")
	var r: int = int(ArcData.stress_data()["relief"]["important_fact"])
	Head.stress = 8
	Knowledge.learn("dogs_bark_at_night")
	assert_eq(Head.stress, 8 - r)
	assert_true(Head.relieved.has("fact:dogs_bark_at_night"))
	Knowledge.learn("horst_temper")
	assert_eq(Head.stress, 8 - r, "обычный факт стресс не снимает")
	# Второй раз за арку — нет: даже если факт каким-то путём узнан снова.
	Head.facts.erase("dogs_bark_at_night")
	Knowledge.learn("dogs_bark_at_night")
	assert_eq(Head.stress, 8 - r)


func test_rescue_event_relieves_once_per_arc() -> void:
	var id: String = ""
	for e: Variant in Timeline.events:
		if (Timeline.events[e]["if"] as Array).is_empty() and not (Timeline.events[e]["then"] as Array).is_empty():
			id = str(e)
			break
	assert_ne(id, "")
	Timeline.events[id]["rescue"] = true
	var r: int = int(ArcData.stress_data()["relief"]["rescue"])
	Head.stress = 8
	Timeline.fire(id)
	assert_eq(Head.stress, 8 - r)
	Timeline.fire(id)
	assert_eq(Head.stress, 8 - r, "одно и то же спасение — один раз за арку")
	Timeline.events[id]["rescue"] = false


func test_relief_never_goes_below_zero_and_skips_passive_runs() -> void:
	Head.stress = 0
	Development.relieve("event:x", "rescue")
	assert_eq(Head.stress, 0)
	Head.stress = 5
	SnapshotBuilder.building = true
	Development.relieve("event:y", "rescue")
	SnapshotBuilder.building = false
	assert_eq(Head.stress, 5, "пассивный прогон голову не трогает")
	assert_false(Head.relieved.has("event:y"))


func test_relief_marks_survive_save() -> void:
	Head.stress = 3
	Knowledge.learn("dogs_bark_at_night")
	LoopManager.save()
	Head.reset()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_eq(Head.relieved, ["fact:dogs_bark_at_night"] as Array[String])
