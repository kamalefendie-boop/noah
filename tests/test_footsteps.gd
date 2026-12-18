extends GutTest
## Шаги по поверхностям (#391): файлы поверхности общие для походок; походка задаёт громкость и высоту;
## нет поверхности — земля; у каждой поверхности есть файлы и строка лицензии.


func before_each() -> void:
	TestKit.reset()
	Sfx.reload()
	Sfx.played.clear()
	Sfx._last_ms.clear()
	Sfx._next.clear()  # счётчики вариантов — общие на весь прогон


func after_each() -> void:
	Sfx.reload()


func _cell_with(fl: String) -> Vector2i:
	for y: int in range(120):
		for x: int in range(120):
			if Senses.floor_at(Vector2i(x, y)) == fl:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func test_floor_of_the_cell_picks_its_sound() -> void:
	for fl: String in ["grass", "gravel", "boards", "water"]:
		var cell: Vector2i = _cell_with(fl)
		assert_ne(cell, Vector2i(-1, -1), "в тестовой арке есть " + fl)
		assert_eq(Sfx.floor_sound(cell), "step_" + fl)
	assert_eq(Sfx.floor_sound(_cell_with("")), "step_earth", "без поверхности — земля")


func test_gait_sets_loudness_and_floor_sets_the_file() -> void:
	var cell: Vector2i = _cell_with("gravel")
	assert_true(Sfx.play_step("step_sneak", cell))
	assert_eq(Sfx.played, ["step_sneak"] as Array[String], "событие — походка")
	assert_eq(int(Sfx._next.get("step_gravel", 0)), 1, "файл — гравий")
	assert_false(Sfx.play_step("step_sneak", cell), "пауза походки")
	assert_true(Sfx.play_step("step_run", cell), "у бега своя пауза")
	var walk: Dictionary = Sfx.event_info("step_walk")
	var run: Dictionary = Sfx.event_info("step_run")
	var sneak: Dictionary = Sfx.event_info("step_sneak")
	assert_gt(float(run["volume_db"]), float(walk["volume_db"]), "бег громче шага")
	assert_lt(float(sneak["volume_db"]), float(walk["volume_db"]) - 6.0, "крадётся заметно тише")
	assert_lt(float(sneak.get("rate", 1.0)), 1.0, "и ниже")
	assert_gt(float(run.get("rate", 1.0)), 1.0)


func test_missing_floor_files_fall_back_to_earth() -> void:
	Sfx.files.erase("step_water")
	assert_true(Sfx.play_step("step_walk", _cell_with("water")))
	assert_eq(int(Sfx._next.get("step_earth", 0)), 1)


func test_every_floor_has_licensed_files_and_npc_steps_too() -> void:
	var licensed: Array[String] = Sfx.licensed_files()
	for fl: Variant in Sfx.data.get("floors", []):
		var list: Array = Sfx.files.get("step_" + str(fl), [])
		assert_gt(list.size(), 1, "у %s несколько вариантов" % fl)
		for path: Variant in list:
			assert_true(licensed.has(str(path).get_file()), "лицензия: " + str(path))
	var r: Dictionary = Sfx.report(Sfx.files, Sfx.data.get("events", {}), licensed)
	for e: String in ["step_walk", "step_run", "step_sneak", "step_npc"]:
		assert_true((r["ready"] as Array).has(e), e + " звучит")
	assert_eq(r["stray"], [] as Array[String])
	Perception.footstep.emit(_cell_with("boards"), 3)
	assert_eq(Sfx.played.back(), "step_npc")
	assert_eq(int(Sfx._next.get("step_boards", 0)), 1, "чужие шаги — по их поверхности")
