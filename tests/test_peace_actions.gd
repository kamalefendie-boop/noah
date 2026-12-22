extends GutTest
## Пачка «Действия мирной фазы» (10 декабря 2026): цель — класс и состояние, переносимость,
## доза (концепт, «Навыки» → «Доза»), «тихо или быстро», мысль Ноя о результате, два ремесла,
## «Ловкость рук» 2–3, «Метание» 3, обыск при поимке.


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true  # бой с незамеченным Ноем проверяет другое — не затихает
	WorldState.step = Clock.time_to_step(2, 13, 0)
	WorldState.items["hands"] = ""
	WorldState.errand = {}
	var none: Array[Dictionary] = []
	for code: String in ArcData.npc_codes():
		WorldState.npcs[code]["out"] = "gone"
		Schedules.entries[code] = none.duplicate()


## Человек рядом с Ноем, спиной к нему, занят своим делом.
func _put(code: String, activity: String = "drink") -> void:
	var n: Dictionary = WorldState.npcs[code]
	var here: Vector2i = WorldState.noah_cell()
	var cell: Vector2i = here + Vector2i(1, 0)
	if not Grid.is_walkable(cell):
		cell = here + Vector2i(-1, 0)
	n["out"] = ""
	n["x"] = cell.x
	n["y"] = cell.y
	n["path"] = []
	n["goto"] = []
	n["activity"] = activity
	n["dir"] = Rules.dir_towards(here, cell)  # смотрит от Ноя
	(n["states"] as Dictionary)["awake"] = 1


func _do(cmd: String) -> void:
	World.submit("action:" + cmd)
	World.step()
	TestKit.steps(Clock.STEPS_PER_MINUTE * 6)


func _ids() -> Array[String]:
	var out: Array[String] = []
	for b: Dictionary in Actions.available_all():
		out.append(str(b["id"]))
	return out


# --- цель — класс и состояние; переносимость вина ------------------------------------

func test_wine_goes_to_anyone_who_drinks() -> void:
	_put("sivy")
	WorldState.give_item("wine_jug")
	assert_true(_ids().has("pour_wine@sivy"), "Сивый пьёт — кнопка на него")
	WorldState.npcs["sivy"]["activity"] = "idle"
	assert_false(_ids().has("pour_wine@sivy"), "не пьёт — вина не подлить")
	WorldState.npcs["sivy"]["activity"] = "drink"
	_do("pour_wine@sivy")
	assert_eq(int(WorldState.npc_state("sivy", "drunk")), 1, "Сивому мало кружки")
	WorldState.give_item("wine_jug")
	_do("pour_wine@sivy")
	assert_eq(int(WorldState.npc_state("sivy", "drunk")), 2, "вторая — в стельку")


func test_yon_gets_drunk_from_one_cup() -> void:
	_put("yon")
	WorldState.give_item("wine_jug")
	_do("pour_wine@yon")
	assert_eq(int(WorldState.npc_state("yon", "drunk")), 2, "у каждого своя мера: Йону хватит одной")


# --- доза ----------------------------------------------------------------------------

func _spike(code: String, amount: int) -> void:
	_put(code)
	WorldState.give_item("sleep_herbs")
	_do("spike_drink_sleep@%s#%d" % [code, amount])


func test_dose_scale_little_right_much_too_much() -> void:
	Head.skills["cooking"] = 1  # подмешать незаметно: вкус не выдаёт
	_spike("yon", 10)
	assert_eq(int(WorldState.npc_state("yon", "awake")), 1, "мало — не подействовало")
	assert_false(WorldState.has_item("sleep_herbs"), "трава ушла")
	TestKit.reset()
	Combat.no_quiet = true  # бой с незамеченным Ноем проверяет другое — не затихает
	before_each()
	Head.skills["cooking"] = 1
	_spike("yon", 30)
	assert_eq(int(WorldState.npc_state("yon", "awake")), 0, "в самый раз — уснул")
	assert_gt(int(WorldState.npcs["yon"]["knocked_until"]), WorldState.step)
	TestKit.steps(Clock.STEPS_PER_MINUTE * 10)
	assert_eq(int(WorldState.npc_state("yon", "awake")), 0, "шум и распорядок не будят")
	TestKit.reset()
	Combat.no_quiet = true  # бой с незамеченным Ноем проверяет другое — не затихает
	before_each()
	Head.skills["cooking"] = 1
	_spike("yon", 50)
	assert_eq(str(WorldState.npc_state("yon", "mood")), "angry", "много — рвёт, злой")
	assert_eq(int(WorldState.npcs["yon"]["catches"]), 1, "понял, что питьё испорчено, — поймал")
	TestKit.reset()
	Combat.no_quiet = true  # бой с незамеченным Ноем проверяет другое — не затихает
	before_each()
	Head.skills["cooking"] = 1
	_spike("yon", 80)
	assert_eq(str(WorldState.npcs["yon"]["out"]), "dead", "слишком много — убил")
	assert_eq(Head.cruelty, 1, "убийство — жестокость")


func test_measure_is_personal_and_doses_add_up() -> void:
	Head.skills["cooking"] = 1
	_spike("sivy", 30)
	assert_eq(int(WorldState.npc_state("sivy", "awake")), 1, "щепоть, которая усыпит Йона, Сивому ничто")
	WorldState.give_item("sleep_herbs")
	_do("spike_drink_sleep@sivy#25")
	assert_eq(int(WorldState.npc_state("sivy", "awake")), 0, "две щепоти — как одна большая")


func test_taste_gives_it_away_without_cooking() -> void:
	_spike("yon", 10)
	assert_eq(int(WorldState.npcs["yon"]["catches"]), 1, "без «Кухни» вкус выдаёт: поймал")
	assert_eq(str(WorldState.npc_state("yon", "mood")), "angry")


func test_marks_only_with_herbs_and_only_for_one_person() -> void:
	_put("yon")
	WorldState.give_item("sleep_herbs")
	assert_eq(Actions.dose_of("spike_drink_sleep@yon"), "sleep_herbs")
	assert_eq(Actions.dose_marks("spike_drink_sleep@yon"), [], "без «Трав и ран» 2 делений нет")
	Head.skills["herbs_wounds"] = 2
	assert_eq(Actions.dose_marks("spike_drink_sleep@yon"), [20, 45, 70], "мера Йона")
	Head.skills["cooking"] = 2
	assert_eq(Actions.dose_marks("spike_common_sleep@wine_barrel"), [], "в общий котёл — меры нет")
	assert_eq(Actions.hint("spike_drink_sleep@yon"), "Знаю меру. Главное — не пересыпать.")
	Head.skills["herbs_wounds"] = 0
	assert_eq(Actions.hint("spike_drink_sleep@yon"), "Не знаю, сколько сыпать.")


func test_common_pot_hits_everyone_by_their_measure() -> void:
	WorldState.give_item("sleep_herbs")
	var c: Vector2i = Actions.object_cells["wine_barrel"]
	WorldState.noah_x = c.x
	WorldState.noah_y = c.y + 1
	assert_false(_ids().has("spike_common_sleep@wine_barrel"), "без «Кухни» 2 в общее не подсыпать")
	Head.skills["cooking"] = 2
	assert_true(_ids().has("spike_common_sleep@wine_barrel"))
	_do("spike_common_sleep@wine_barrel#40")
	assert_eq(str(WorldState.objects["wine_barrel"]), "drugged")
	for code: String in ["yon", "sivy", "laska"]:
		WorldState.npcs[code]["out"] = ""
		World.apply(World.compile_effects(["drink_from:%s,wine_barrel" % code], "тест"))
	assert_eq(int(WorldState.npc_state("yon", "awake")), 0, "Йона свалило")
	assert_eq(int(WorldState.npc_state("sivy", "awake")), 1, "Сивому ничего")
	assert_eq(str(WorldState.npc_state("laska", "mood")), "angry", "Ласку рвёт")


func test_serving_bowls_with_cooking_three() -> void:
	var e: Dictionary = {}
	for er: Dictionary in Errands.errands:
		if not (er["serves"] as Array).is_empty():
			e = er
			break
	assert_false(e.is_empty(), "в данных есть раздача")
	WorldState.step = int(e["from"])
	World.step()
	var pot: Vector2i = Actions.object_cells[str(e["pot"])]
	WorldState.noah_x = pot.x + 1
	WorldState.noah_y = pot.y
	WorldState.give_item("sleep_herbs")
	for code: String in e["serves"]:
		WorldState.npcs[code]["out"] = ""
	# Как в прежней первой точке, Йон смотрит на юг. После пролога он может обернуться на шум.
	WorldState.npcs["yon"]["dir"] = WorldState.DIRS.find(Vector2i.DOWN)
	assert_false(Perception.can_see("yon", "noah"), "Йон не видит, что Ной кладёт в миску")
	assert_false(_ids().has("serve_bowl_sleep@sivy"), "раздача — «Кухня» 3")
	Head.skills["cooking"] = 3
	assert_true(_ids().has("serve_bowl_sleep@sivy"))
	_do("serve_bowl_sleep@sivy#60")
	assert_eq(int(WorldState.bowls["sivy"]["sleep_herbs"]), 60, "миска ждёт раздачи")
	Actions.serve(e)
	assert_eq(int(WorldState.npc_state("sivy", "awake")), 0, "миску Сивому — свалился")
	assert_eq(int(WorldState.npc_state("yon", "awake")), 1, "остальным — обычный ужин")
	assert_true(WorldState.bowls.is_empty())


func test_closed_on_the_pour_strip_means_too_little() -> void:
	_put("yon")
	WorldState.give_item("sleep_herbs")
	LoopManager.open_strip("action:spike_drink_sleep@yon#0")
	var data: Dictionary = SaveFile.read(TestKit.SAVE_PATH)
	WorldState.take_item("sleep_herbs")
	assert_true(LoopManager.load_save_data(data))
	assert_eq(WorldState.busy_action, "spike_drink_sleep@yon", "рука дрогнула — недосыпал, но сыпал")
	assert_eq(WorldState.busy_arg, 0)


# --- тихо или быстро; мысль о результате -------------------------------------------

func test_sneaking_doubles_time_and_makes_no_noise() -> void:
	var c: Vector2i = Actions.object_cells["wine_barrel"]
	WorldState.noah_x = c.x
	WorldState.noah_y = c.y + 1
	var heard: Array[int] = []
	var on_noise: Callable = func(_cell: Vector2i, r: int) -> void: heard.append(r)
	Perception.noise_made.connect(on_noise)
	World.submit("action:take_wine")
	World.step()
	var fast: int = WorldState.busy_until - WorldState.step
	assert_true(heard.has(1), "быстро — шумит")
	Actions.interrupt()
	heard.clear()
	WorldState.sneak = true
	World.submit("action:take_wine")
	World.step()
	Perception.noise_made.disconnect(on_noise)
	assert_eq(WorldState.busy_until - WorldState.step, fast * 2 + 1, "тихо — вдвое дольше")
	assert_false(heard.has(1), "тихо — не шумит")


func test_hint_on_the_button() -> void:
	_put("sivy")
	WorldState.give_item("wine_jug")
	# Рычаг (подмешать) всегда говорит, что будет вообще (решение автора 21.12.2026, «Пять действий»);
	# увиденное раньше уточняет подсказку.
	var general: String = Actions.hint("pour_wine@sivy")
	assert_ne(general, Actions.NO_HINT, "ничего не видел — общая подсказка рычага")
	WorldState.set_npc_state("sivy", "drunk", 1)
	assert_eq(Actions.hint("pour_wine@sivy"), "Ещё кружка — и свалится.", "видел — точнее")
	assert_ne(general, "Ещё кружка — и свалится.")


# --- «Ловкость рук», «Метание», «Травы и раны» 3 ------------------------------------

func test_plant_on_the_move() -> void:
	var z: Array = Schedules.spots["sivy_tent"]
	var cell: Vector2i = z[0]
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	WorldState.give_item("coins")
	WorldState.path = [cell + Vector2i(0, 1)] as Array[Vector2i]
	Head.skills["sleight"] = 2
	World.submit("action:plant_coins")
	World.step()
	assert_true(bool(WorldState.flags.get("coins_planted", false)), "подбросил сразу")
	assert_eq(WorldState.busy_action, "", "не встал")


## Радиусы шума, которые сделало действие, если начать его командой сейчас.
func _noise_of(cmd: String) -> Array[int]:
	var heard: Array[int] = []
	var on_noise: Callable = func(_cell: Vector2i, r: int) -> void: heard.append(r)
	Perception.noise_made.connect(on_noise)
	World.submit("action:" + cmd)
	World.step()
	Perception.noise_made.disconnect(on_noise)
	Actions.interrupt()
	return heard


func _at_zone(zone: String) -> void:
	var cell: Vector2i = Schedules.spots[zone][0]
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	WorldState.sneak = false


func _at_spear() -> void:
	var c: Vector2i = Actions.object_cells["guard_spear"]
	WorldState.noah_x = c.x
	WorldState.noah_y = c.y + 1
	WorldState.sneak = false
	WorldState.give_item("file")


func test_sleight_1_makes_steal_plant_and_sabotage_quiet() -> void:
	Actions.actions["plant_coins"]["noise"] = 3  # в заглушках подбросить не шумит — для проверки шумим
	var cases: Dictionary = {"steal": "steal_herbs", "sabotage": "saw_polearm@guard_spear", "plant": "plant_coins"}
	for rank: int in [0, 1]:
		Head.skills["sleight"] = rank
		for verb: String in cases:
			var id: String = str(cases[verb])
			WorldState.items["hands"] = ""
			WorldState.items["pockets"] = []
			WorldState.flags.erase("coins_planted")
			WorldState.objects["guard_spear"] = "ok"
			if verb == "steal":
				_at_zone("healer_tent")
			elif verb == "sabotage":
				_at_spear()
			else:
				_at_zone("sivy_tent")
				WorldState.give_item("coins")
			assert_true(_ids().has(id), "%s: кнопка «%s» есть" % [verb, id])
			var heard: Array[int] = _noise_of(id)
			if rank == 0:
				assert_false(heard.is_empty(), "%s без навыка шумит" % verb)
			else:
				assert_true(heard.is_empty(), "%s с «Тихими руками» — без звука" % verb)


func test_sleight_2_steals_on_the_move_without_dropping_the_path() -> void:
	_at_zone("healer_tent")
	var here: Vector2i = WorldState.noah_cell()
	var way: Array[Vector2i] = [here + Vector2i(1, 0), here + Vector2i(2, 0), here + Vector2i(3, 0)]
	WorldState.path = way.duplicate()
	Head.skills["sleight"] = 1
	World.submit("action:steal_herbs")
	World.step()
	assert_true(WorldState.path.is_empty(), "на первой ступени кража — остановка")
	assert_ne(WorldState.busy_action, "", "и занят делом")
	Actions.interrupt()
	WorldState.items["pockets"] = []
	_at_zone("healer_tent")
	WorldState.path = way.duplicate()
	Head.skills["sleight"] = 2
	World.submit("action:steal_herbs")
	World.step()
	assert_true(WorldState.has_item("sleep_herbs"), "украл сразу")
	assert_eq(WorldState.busy_action, "", "не встал")
	assert_false(WorldState.path.is_empty(), "путь не сброшен — Ной идёт дальше")


func test_search_on_catch() -> void:
	WorldState.npcs["shchuka"]["out"] = ""
	WorldState.give_item("coins")
	WorldState.items["knives"] = 1
	Catches.punish("shchuka")
	assert_false(WorldState.has_item("coins"), "монеты отобрали")
	assert_eq(int(WorldState.npcs["shchuka"]["catches"]), 2, "кража — ступень дальше")
	var tent: Vector2i = Schedules.spots["mercs_tent"][0]
	var there: bool = false
	for g: Variant in WorldState.ground:
		there = there or (Vector2i(int((g as Array)[0]), int((g as Array)[1])) == tent and str((g as Array)[2]) == "coins")
	assert_true(there, "отобранное лежит там, куда унёс отобравший")
	Catches.punish("shchuka")
	assert_eq(int(WorldState.items["knives"]), 0, "без «Ловкости рук» 3 нож отобрали")


func _punished_with(items: Array[String], knives: int, catches: int, sleight: int = 3) -> void:
	WorldState.npcs["shchuka"]["out"] = ""
	WorldState.npcs["shchuka"]["catches"] = catches
	WorldState.items["hands"] = ""
	WorldState.items["pockets"] = []
	for it: String in items:
		WorldState.give_item(it)
	WorldState.items["knives"] = knives
	Head.skills["sleight"] = sleight
	Catches.punish("shchuka")


func test_sleight_3_hides_the_most_dangerous_thing_theft_before_the_knife() -> void:
	# Одна вещь за обыск: краденое важнее ножа — прячется оно, нож отберут (лесенка до порки).
	_punished_with(["coins"] as Array[String], 1, 2)
	assert_true(WorldState.has_item("coins"), "краденое спрятано")
	assert_eq(int(WorldState.items["knives"]), 0, "а нож — нет: прячется одна вещь")
	assert_eq(int(WorldState.npcs["shchuka"]["catches"]), 3, "спрятанное не считается найденным: ступени за кражу нет")


func test_sleight_3_hides_the_last_knife_when_nothing_else_is_found() -> void:
	_punished_with([] as Array[String], 1, 2)
	assert_eq(int(WorldState.items["knives"]), 1, "нечего прятать другого — прячется последний нож")


func test_sleight_3_takes_all_but_the_last_knife() -> void:
	_punished_with([] as Array[String], 2, 2)
	assert_eq(int(WorldState.items["knives"]), 1, "из двух ножей один отобрали, последний — нет")


func test_sleight_3_hides_grave_before_theft() -> void:
	_punished_with(["coins", "sleep_herbs"] as Array[String], 0, 0)
	assert_true(WorldState.has_item("sleep_herbs"), "яд спрятан")
	assert_false(WorldState.has_item("coins"), "краденое отобрали")
	assert_false(Catches.is_outcast(), "яда не нашли — без порки")
	assert_eq(int(WorldState.npcs["shchuka"]["catches"]), 2, "а за кражу — ступень дальше")


func test_sleight_3_hides_only_one_of_two_grave_things() -> void:
	_punished_with(["sleep_herbs", "note"] as Array[String], 0, 0)
	assert_true(WorldState.has_item("sleep_herbs") != WorldState.has_item("note"), "одну спрятал, другую нашли")
	assert_true(Catches.is_outcast(), "вторая — яд или письмо: сразу порка")


func test_sleight_below_3_hides_nothing_at_search() -> void:
	_punished_with(["coins", "sleep_herbs"] as Array[String], 1, 0, 2)
	assert_false(WorldState.has_item("coins"))
	assert_false(WorldState.has_item("sleep_herbs"))
	assert_true(Catches.is_outcast())


func test_poison_on_search_means_flogging() -> void:
	WorldState.npcs["yon"]["out"] = ""
	WorldState.give_item("sleep_herbs")
	Catches.punish("yon")
	assert_true(Catches.is_outcast(), "яд при обыске — сразу порка")


func test_two_knives_per_action() -> void:
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	WorldState.items["knives"] = 4
	Combat.start("goblin_ravine")
	World.submit("cthrow:g_archer,body,auto")
	World.step()
	assert_false(Combat.can_throw("g_cutter"), "без «Метания» 3 — одно действие")
	WorldState.combat = {}
	TestKit.reset()
	Combat.no_quiet = true  # бой с незамеченным Ноем проверяет другое — не затихает
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	WorldState.items["knives"] = 4
	Head.skills["throwing"] = 3
	Combat.start("goblin_ravine")
	Combat.place_unit(WorldState.combat, "g_archer", CombatGrid.noah() + Vector2i(-7, 2))  # оба — перед Ноем
	World.submit("cthrow:g_archer,body,auto")
	World.step()
	assert_true(Combat.can_throw("g_cutter"), "«Метание» 3 — второй нож тем же действием")
	World.submit("cthrow:g_cutter,body,auto")
	World.step()
	assert_eq(int(WorldState.items["knives"]), 2)
	assert_false(Combat.can_throw("g_cutter"), "третьего нет")


func test_reading_wounds() -> void:
	_put("sivy")
	WorldState.npcs["sivy"]["out"] = "dead"
	assert_false(_ids().has("b:wounds:sivy"), "без «Трав и ран» 3 раны ничего не говорят")
	Head.skills["herbs_wounds"] = 3
	assert_true(_ids().has("b:wounds:sivy"))
	World.submit("action:b:wounds:sivy")
	World.step()
	assert_true(Head.facts.has("sivy_wounds_from_behind"))
	assert_false(_ids().has("b:wounds:sivy"), "всё понял — кнопки больше нет")
