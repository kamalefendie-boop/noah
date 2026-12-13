extends GutTest
## Бой: старт в мире, ход Ноя без шага мира, ножи и броня, враги, память намерений (тест 6).

const COMBAT: String = "goblin_ravine"


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true  # бой с незамеченным Ноем проверяет другое — не затихает
	Head.life = 3
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	WorldState.items["knives"] = 4


func _start() -> void:
	Combat.start(COMBAT)
	assert_true(Combat.is_noah_turn())


func _unit(id: String) -> Dictionary:
	return WorldState.combat["units"][id]


func test_noah_turn_freezes_time() -> void:
	_start()
	var s: int = WorldState.step
	World.submit("cmove:5,36")
	TestKit.steps(5)
	assert_eq(WorldState.step, s, "в ход Ноя время стоит")
	assert_eq(WorldState.noah_cell(), Vector2i(5, 36))
	World.submit("cend")
	World.step()
	assert_gt(WorldState.step, s, "после хода мир живёт")


func test_move_limit_and_knife_pickup() -> void:
	_start()
	World.submit("cmove:0,36")
	World.step()
	assert_eq(WorldState.noah_cell(), Vector2i(6, 36), "дальше NOAH_MOVES за ход нельзя")
	WorldState.combat["knives"] = [[5, 36]]
	World.submit("cmove:4,36")
	World.step()
	assert_eq(WorldState.items["knives"], 5, "нож подобран на ходу")


func test_unarmored_target_always_hit() -> void:
	_start()
	World.submit("cthrow:g_spear,body,auto")
	World.step()
	# Разведка сидит лицом в овраг: копейщик Ноя не видит — удар по тому, кто не ждёт, две раны.
	assert_eq(_unit("g_spear")["out"], "dead", "две раны — копейщик выбыл")
	assert_eq(int(WorldState.items["knives"]), 3)
	assert_eq((WorldState.combat["knives"] as Array).size(), 1, "нож лежит на клетке цели")


## У резчика лёгкая броня только спереди (крышка котла): в лицо нужен тайминг, в спину — нет.
func test_light_armor_needs_timing() -> void:
	_start()
	assert_lt(Combat.throw_zone("g_cutter"), 0.0, "резчик спиной к Ною — крышка не закрывает, попадание всегда")
	var u: Dictionary = _unit("g_cutter")
	u["dir"] = Rules.dir_towards(Vector2i(int(u["x"]), int(u["y"])), WorldState.noah_cell())
	assert_gt(Combat.throw_zone("g_cutter"), 0.0, "лицом — у лёгкой брони зона есть всегда")
	World.submit("cthrow:g_cutter,body,miss")
	World.step()
	assert_eq(int(_unit("g_cutter")["wounds"]), 0, "промах по таймингу — броня держит")


## Ревью наград R10: игру закрыли или убили, пока полоса броска на экране, — после загрузки
## «мимо», как честный промах; перебросить нельзя.
func test_killed_on_open_strip_means_miss() -> void:
	_start()
	var u: Dictionary = _unit("g_cutter")
	u["dir"] = Rules.dir_towards(Vector2i(int(u["x"]), int(u["y"])), WorldState.noah_cell())
	assert_gt(Combat.throw_zone("g_cutter"), 0.0, "лицом — нужна полоса")
	var before: Dictionary = WorldState.snapshot()
	World.submit("cthrow:g_cutter,body,miss")
	World.step()
	var honest: String = WorldState.fingerprint()
	var honest_combat: String = Combat.fingerprint()
	# Полоса показана: сохранение с отметкой. Потом игрок попробовал бы ещё раз — и попал.
	WorldState.restore(before)
	Recorder.start_life()
	LoopManager.open_strip("cthrow:g_cutter,body,miss")
	var data: Dictionary = SaveFile.read(TestKit.SAVE_PATH)
	assert_eq(str(data.get("strip_miss", "")), "cthrow:g_cutter,body,miss", "отметка в сохранении")
	World.submit("cthrow:g_cutter,body,hit")
	World.step()
	assert_gt(int(_unit("g_cutter")["wounds"]), 0)
	# Процесс убит — загрузка с отметкой.
	assert_true(LoopManager.load_save_data(data))
	assert_eq(int(_unit("g_cutter")["wounds"]), 0, "мимо — броня держит")
	assert_eq(WorldState.fingerprint(), honest, "мир как после честного промаха")
	assert_eq(Combat.fingerprint(), honest_combat, "отпечаток боя тот же")
	assert_eq(LoopManager.strip_miss, "", "отметка снята")
	var last: Array = Recorder.commands[Recorder.commands.size() - 1]
	assert_eq(str(last[2]), "cthrow:g_cutter,body,miss", "промах в записи жизни — повтор пути его повторит")


func test_closed_strip_leaves_no_mark() -> void:
	_start()
	LoopManager.open_strip("cgrab:miss")
	LoopManager.close_strip()
	LoopManager.save()
	var data: Dictionary = SaveFile.read(TestKit.SAVE_PATH)
	assert_eq(str(data.get("strip_miss", "")), "", "полосу закрыли — отметки нет")


func test_pin_costs_an_action() -> void:
	_start()
	World.submit("cthrow:g_spear,leg,auto")
	World.submit("cend")
	World.step()
	assert_eq(int(_unit("g_spear")["wounds"]), 0, "пригвоздить — без раны")
	# Ходят по очереди (13.12.2026): копейщик мог сходить ещё до Ноя — тогда теряет действие в
	# следующем раунде. К следующему ходу Ноя действие потеряно и потрачено.
	var n: int = 0
	while Combat.is_active() and not Combat.is_noah_turn() and n < 400:
		World.step()
		n += 1
	assert_eq(int(_unit("g_spear")["lost"]), 0, "действие потеряно и потрачено")


func test_flee_ends_combat() -> void:
	_start()
	World.submit("cmove:9,36")
	World.step()
	assert_false(Combat.is_active())


func test_unaware_enemies_wait_alerted_ones_kill() -> void:
	_start()
	World.submit("cend")
	World.step()
	assert_eq(Head.deaths.size(), 0, "разведка сидит лицом в овраг и не видит Ноя")
	while not Combat.is_noah_turn():
		World.step()
	# Пригвоздить резчика: без раны, но Ной выдал себя.
	World.submit("cthrow:g_cutter,leg,auto")
	World.step()
	for i: int in range(400):
		if not Combat.is_active() or Head.life != 3:
			break
		if Combat.is_noah_turn():
			World.submit("cend")
		World.step()
	assert_eq(Head.deaths.size(), 1, "растревожил резчика и стоит — смерть")
	assert_true(str(Head.deaths[0]["cause"]).begins_with("goblin"))


## Тест 6. Один и тот же бой с одним и тем же вводом — тот же исход и те же отпечатки;
## во второй жизни при том же отпечатке хода видны намерения.
func test_deterministic_and_intent_memory() -> void:
	var script: Array[String] = ["cthrow:g_spear,body,auto", "cend", "cthrow:g_spear,body,auto", "cend", "cend", "cend"]
	var fps: Array[String] = []
	_start()
	for cmd: String in script:
		if not Combat.is_active():
			break
		while Combat.is_active() and not Combat.is_noah_turn():
			World.step()
		if Combat.is_noah_turn():
			fps.append(Combat.fingerprint())
			World.submit(cmd)
			World.step()
	var memory: Dictionary = Head.combat_memory.duplicate(true)
	assert_false(memory.is_empty(), "намерения записаны в голову")
	# Вторая попытка с того же места.
	before_each()
	Head.combat_memory = memory
	_start()
	assert_false(Combat.shown_icons().is_empty(), "виденные планы — со значками")
	var fps2: Array[String] = []
	for cmd: String in script:
		if not Combat.is_active():
			break
		while Combat.is_active() and not Combat.is_noah_turn():
			World.step()
		if Combat.is_noah_turn():
			fps2.append(Combat.fingerprint())
			World.submit(cmd)
			World.step()
	assert_eq(fps2, fps, "те же отпечатки боя")


## Драка без Ноя — тем же кодом боя, до первой раны: кто ранен, решают место, взгляд,
## броня и оружие (у Сивого топор — тяжёлое ранит и латника). Повтор — тот же исход.
func test_brawl_without_noah() -> void:
	Combat.brawl("sivy", "horst")
	var w: Array = [int(WorldState.npcs["sivy"]["wounds"]), int(WorldState.npcs["horst"]["wounds"])]
	assert_eq(w[0] + w[1] > 0 and (w[0] == 0 or w[1] == 0), true, "ранен ровно один")
	assert_eq(str(WorldState.npcs["sivy"]["out"]) + str(WorldState.npcs["horst"]["out"]), "", "драка не убивает")
	assert_eq(WorldState.npc_state("horst", "mood"), "angry")
	assert_eq(WorldState.npc_state("sivy", "mood"), "angry")
	before_each()
	Combat.brawl("sivy", "horst")
	assert_eq([int(WorldState.npcs["sivy"]["wounds"]), int(WorldState.npcs["horst"]["wounds"])], w, "тот же исход")
