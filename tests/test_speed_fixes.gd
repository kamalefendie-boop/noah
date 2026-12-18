extends GutTest
## Скорость по аудиту Fable 11 декабря 2026, пачка 2 (П1–П7): ускорения не меняют мир.
## Мир, снимки и пути те же — это проверяют все остальные тесты; здесь — то, что добавили сами ускорения.


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	LoopManager.booted = false


# --- П3: данные арки без копии --------------------------------------------------

func test_hot_arc_data_is_cached_and_read_only() -> void:
	assert_true(is_same(ArcData.npcs(), ArcData.npcs()), "один и тот же словарь, без копии")
	assert_true(ArcData.npcs().is_read_only())
	assert_true((ArcData.npcs()["sivy"] as Dictionary).is_read_only(), "и вглубь")
	var codes: Array[String] = ArcData.npc_codes()
	codes.append("x")  # копия — менять можно
	assert_false(ArcData.npc_codes().has("x"))
	var copy: Dictionary = ArcData.npcs().duplicate(true)
	copy["sivy"]["name"] = "другой"
	assert_ne(str(ArcData.npcs()["sivy"]["name"]), "другой", "своя копия не трогает кэш")


func test_overlay_is_read_fresh() -> void:
	var e: Dictionary = ArcData.load_json("events.json")
	var n: int = (e["events"] as Array).size()
	(e["events"] as Array).append({"id": "test_overlay_event", "at": "d1 20:00", "then": []})
	ArcData.overlay["events.json"] = e
	assert_eq(ArcData.events().size(), n + 1, "подмена в тестах видна сразу")
	ArcData.overlay = {}
	ArcData.clear_cache()
	assert_eq(ArcData.events().size(), n)


# --- П2: сохранение не растёт -------------------------------------------------

func test_save_does_not_grow_with_lives() -> void:
	LoopManager.booted = true
	var sizes: Array[int] = []
	for i: int in range(6):
		var c: Vector2i = TestKit.free_run_right(1)
		World.submit("move:%d,%d" % [c.x, c.y])
		TestKit.steps(40)
		World.submit("look:2")
		TestKit.steps(40)
		TestKit.die("debug")
		LoopManager.save()
		sizes.append(FileAccess.get_file_as_string(TestKit.SAVE_PATH).length())
	var total: int = 0
	for p: Variant in Head.recordings:
		total += (Head.recordings[p] as Array).size()
	assert_lte(total, ArcData.return_points().size(), "у точки — одна запись")
	assert_lt(sizes[5], sizes[2] * 3 / 2, "шесть жизней весят не больше трёх (%s)" % [sizes])
	assert_false(FileAccess.get_file_as_string(TestKit.SAVE_PATH).contains("\n\t"), "без отступов")
