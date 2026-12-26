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
	World.submit("cmove:7,48")
	TestKit.steps(5)
	assert_eq(WorldState.step, s, "в ход Ноя время стоит")
	assert_eq(WorldState.noah_cell(), Vector2i(5, 36))
	World.submit("cend")
	World.step()
	assert_gt(WorldState.step, s, "после хода мир живёт")


func test_move_limit_and_no_free_pickup() -> void:
	_start()
	World.submit("cmove:0,48")
	World.step()
	assert_eq(WorldState.noah_cell(), Vector2i(6, 36), "дальше NOAH_MOVES за ход нельзя")
	WorldState.combat["knives"] = [[7, 48]]
	World.submit("cmove:6,48")
	World.step()
	assert_eq(WorldState.items["knives"], 4, "на ходу нож не берётся (#548)")


func test_unarmored_target_always_hit() -> void:
	_start()
	_unit("g_cutter")["armor"] = "none"
	_unit("g_cutter")["wounds"] = 1
	World.submit("cthrow:g_cutter,body,auto")
	World.step()
	# Разведка сидит лицом в овраг: резчик Ноя не видит — открыт, такого бросок и добивает.
	assert_eq(_unit("g_cutter")["out"], "dead", "последняя рана — резчик выбыл")
	assert_eq(int(WorldState.items["knives"]), 3)
	assert_true(WorldState.combat.knives.is_empty())
	assert_eq(FallenState.of().bodies[0].knives.size(), 1, "нож остаётся в теле")


## У резчика лёгкая броня только спереди (крышка котла): в лицо нож не берёт, но точный бросок открывает.
func test_light_armor_stops_the_throw_until_opened() -> void:
	_start()
	assert_lt(Combat.throw_zone("g_cutter"), 0.0, "резчик спиной к Ною — ранит без полосы")
	var u: Dictionary = _unit("g_cutter")
	u["dir"] = Rules.dir_towards(Vector2i(int(u["x"]), int(u["y"])), CombatGrid.noah())
	assert_eq(CombatStrikes.throw_wounds(WorldState.combat, "g_cutter"), 0, "лицом — не возьмёт, только собьёт удар")
	assert_gt(Combat.throw_zone("g_cutter", "precise"), 0.0, "точный — полоса")
	World.submit("cthrow:g_cutter,precise,hit")
	World.step()
	assert_eq([int(u["wounds"]), str(u["open"])], [0, "aimed"], "попал — не ранен, но открыт")
	assert_gt(CombatStrikes.throw_wounds(WorldState.combat, "g_cutter"), 0, "открытого нож берёт")


## Ревью наград R10: игру закрыли или убили, пока полоса броска на экране, — после загрузки
## «мимо», как честный промах; перебросить нельзя.
func test_killed_on_open_strip_means_miss() -> void:
	_start()
	var u: Dictionary = _unit("g_cutter")
	u["dir"] = Rules.dir_towards(Vector2i(int(u["x"]), int(u["y"])), CombatGrid.noah())
	assert_gt(Combat.throw_zone("g_cutter", "precise"), 0.0, "лицом — нужна полоса")
	var before: Dictionary = WorldState.snapshot()
	World.submit("cthrow:g_cutter,precise,miss")
	World.step()
	var honest: String = WorldState.fingerprint()
	var honest_combat: String = Combat.fingerprint()
	# Полоса показана: сохранение с отметкой. Потом игрок попробовал бы ещё раз — и попал.
	WorldState.restore(before)
	Recorder.start_life()
	LoopManager.open_strip("cthrow:g_cutter,precise,miss")
	var data: Dictionary = SaveFile.read(TestKit.SAVE_PATH)
	assert_eq(str(data.get("strip_miss", "")), "cthrow:g_cutter,precise,miss", "отметка в сохранении")
	World.submit("cthrow:g_cutter,precise,hit")
	World.step()
	assert_eq(str(_unit("g_cutter").get("open", "")), "aimed")
	# Процесс убит — загрузка с отметкой.
	assert_true(LoopManager.load_save_data(data))
	assert_eq(str(_unit("g_cutter").get("open", "")), "", "мимо — не открыт")
	assert_eq(WorldState.fingerprint(), honest, "мир как после честного промаха")
	assert_eq(Combat.fingerprint(), honest_combat, "отпечаток боя тот же")
	assert_eq(LoopManager.strip_miss, "", "отметка снята")
	var last: Array = Recorder.commands[Recorder.commands.size() - 1]
	assert_eq(str(last[2]), "cthrow:g_cutter,precise,miss", "промах в записи жизни — повтор пути его повторит")


func test_closed_strip_leaves_no_mark() -> void:
	_start()
	LoopManager.open_strip("cthrow:g_cutter,precise,miss")
	LoopManager.close_strip()
	LoopManager.save()
	var data: Dictionary = SaveFile.read(TestKit.SAVE_PATH)
	assert_eq(str(data.get("strip_miss", "")), "", "полосу закрыли — отметки нет")


func test_a_thrown_wound_costs_the_strike() -> void:
	_start()
	World.submit("cthrow:g_cutter,body,auto")
	World.step()
	assert_eq([int(_unit("g_cutter")["wounds"]), int(_unit("g_cutter")["lost"])], [1, 1], "ранен и в свой ход не ударит")
	World.submit("cend")
	World.step()
	# Ходят по очереди (13.12.2026): резчик мог сходить ещё до Ноя — тогда теряет действие в
	# следующем раунде. К следующему ходу Ноя действие потеряно и потрачено.
	var n: int = 0
	while Combat.is_active() and not Combat.is_noah_turn() and n < 400:
		World.step()
		n += 1
	assert_eq(int(_unit("g_cutter")["lost"]), 0, "действие потеряно и потрачено")


func test_flee_ends_combat() -> void:
	_start()
	World.submit("cmove:12,48")
	World.step()
	assert_false(Combat.is_active())


func test_embedded_knives_survive_load_and_can_be_recovered_once_from_body() -> void:
	_start()
	var c: Dictionary = WorldState.combat
	var uid: String = "g_cutter"
	var first: Vector2i = Combat.pos(c, uid)
	c["units"][uid]["wounds_max"] = 4
	for i: int in 2:
		CombatStrikes.throw(c, uid, "body", "auto", "knife")
	assert_eq(c.knives.size(), 0)
	CombatNoah.pick_knife(c, Combat.NOAH, first)
	assert_eq(WorldState.items.knives, 2)
	var restored: Dictionary = CombatSchema.combat(JSON.parse_string(JSON.stringify(c)))
	WorldState.combat = restored
	assert_eq(restored.units[uid].embedded_knives, c.units[uid].embedded_knives)
	restored.units[uid].x = first.x + 1
	CombatStrikes._wound_unit(restored, uid, 2, Combat.NOAH, false)
	Combat.sync_all(restored)
	assert_false(restored.units[uid].has("embedded_knives"))
	assert_true(restored.knives.is_empty())
	CombatNoah.pick_knife(restored, Combat.NOAH, first + Vector2i.RIGHT)
	assert_eq(WorldState.items.knives, 2)
	assert_eq(FallenState.of().bodies.size(), 1)
	var cell := CombatGrid.world(first + Vector2i.RIGHT, restored)
	assert_eq(FallenState.of().bodies[0].x, cell.x)
	WorldState.combat = {}
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	WorldState.restore(JSON.parse_string(JSON.stringify(WorldState.snapshot())))
	assert_eq(FallenState.of().bodies[0].knives.size(), 2)
	assert_true(Actions.can_start("b:recover:0"))
	Actions.start("b:recover:0", WorldState.step)
	assert_false(Actions.can_start("b:recover:0"))
	Combat.recover_knives(0)
	assert_eq(WorldState.items.knives, 4)
	assert_true(FallenState.of().bodies[0].knives.is_empty())


## В бою забрать нож из павшего стоит шагов, а не действия: можно и после удара (#474, #585).
func test_recovering_knives_in_combat_costs_steps() -> void:
	Combat.start("goblin_ravine")
	var c: Dictionary = WorldState.combat
	WorldState.items["knives"] = 1
	var at: Vector2i = WorldState.noah_cell() + WorldState.DIRS[WorldState.noah_dir]
	var body: Dictionary = {"uid": "x", "battle": "goblin_ravine", "kind": "goblin", "ai": "melee", "armor": "none",
			"x": at.x, "y": at.y, "dir": 0, "impact": "knife", "impact_side": 0,
			"knives": [{"part": "body", "side": 0}, {"part": "arm", "side": 0}]}
	FallenState.of().bodies.append(body)
	assert_true(Combat.is_noah_turn())
	c["acted"] = true
	c["moves"] = Combat.PICK_STEPS - 1
	assert_false(Combat.can_recover(0), "шагов не хватает")
	World.submit("crecover:0")
	World.step()
	assert_eq(int(WorldState.items["knives"]), 1)
	c["moves"] = Combat.PICK_STEPS + 1
	assert_true(Combat.can_recover(0), "действие потрачено — не помеха")
	World.submit("crecover:0")
	World.step()
	assert_eq(int(WorldState.items["knives"]), 3, "оба ножа разом")
	assert_eq(int(c["moves"]), 1)


## Нож с земли — тоже за шаги (#548, #585): на ходу сам не берётся, с соседней клетки — все разом.
func test_picking_knives_from_ground_costs_steps() -> void:
	_start()
	var c: Dictionary = WorldState.combat
	WorldState.items["knives"] = 1
	var routes: Dictionary = preload("res://scenes/battle_forecast.gd").routes()
	var near: Vector2i = Vector2i(-1, -1)
	for cell: Vector2i in routes:
		if (routes[cell] as Array).size() == 1 and Combat.see(c, CombatGrid.noah(), WorldState.noah_dir, cell):
			near = cell
	assert_ne(near, Vector2i(-1, -1))
	c["knives"] = [[near.x, near.y], [near.x, near.y]]
	assert_true(Combat.can_pick(near))
	World.submit("cmove:%d,%d" % [near.x, near.y])
	World.step()
	assert_eq(int(WorldState.items["knives"]), 1, "прошёл по ножу — не поднял")
	assert_eq((c["knives"] as Array).size(), 2)
	assert_false(bool(c["acted"]))
	assert_true(Combat.can_pick(near), "под ногами — тоже")
	World.submit("cpick:%d,%d" % [near.x, near.y])
	World.step()
	assert_eq(int(WorldState.items["knives"]), 3)
	assert_true((c["knives"] as Array).is_empty())
	assert_false(bool(c["acted"]), "действие цело")
	assert_eq(int(c["moves"]), Combat.NOAH_MOVES - 1 - Combat.PICK_STEPS)
	c["knives"] = [[near.x, near.y]]
	World.submit("cpick:%d,%d" % [near.x, near.y])
	World.step()
	assert_eq(int(WorldState.items["knives"]), 3, "на второй раз шагов не хватило")


func test_unaware_enemies_wait_alerted_ones_kill() -> void:
	_start()
	World.submit("cend")
	World.step()
	assert_eq(Head.deaths.size(), 0, "разведка сидит лицом в овраг и не видит Ноя")
	while not Combat.is_noah_turn():
		World.step()
	# Ранить резчика издалека: жив, и Ной выдал себя.
	World.submit("cthrow:g_cutter,body,auto")
	World.step()
	for i: int in range(400):
		if not Combat.is_active() or Head.life != 3:
			break
		if CombatDodge.is_asking():
			World.submit("cdodge:no")
		elif Combat.is_noah_turn():
			World.submit("cend")
		World.step()
	assert_eq(Head.deaths.size(), 1, "растревожил резчика и стоит — смерть")
	assert_true(str(Head.deaths[0]["cause"]).begins_with("goblin"))


## Тест 6. Один и тот же бой с одним и тем же вводом — тот же исход и те же отпечатки;
## во второй жизни при том же отпечатке хода видны намерения.
func test_deterministic_and_intent_memory() -> void:
	var script: Array[String] = ["cthrow:g_cutter,body,auto", "cend", "cthrow:g_cutter,body,auto", "cend", "cend", "cend"]
	var fps: Array[String] = []
	_start()
	for cmd: String in script:
		if not Combat.is_active():
			break
		while Combat.is_active() and not Combat.is_noah_turn():
			if CombatDodge.is_asking():
				World.submit("cdodge:no")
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
			if CombatDodge.is_asking():
				World.submit("cdodge:no")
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


## Нож в живом раненом уходит вместе с ним (решение автора 21.12): после боя он не падает на землю.
func test_knife_in_living_enemy_stays_with_him_after_fight() -> void:
	_start()
	var c: Dictionary = WorldState.combat
	CombatStrikes.throw(c, "g_cutter", "body", "auto", "knife")
	assert_eq(_unit("g_cutter").get("embedded_knives", []).size(), 1)
	assert_ne(str(_unit("g_cutter").out), "dead")
	var before: int = WorldState.ground.size()
	Combat._end(c, "flee")
	assert_eq(WorldState.ground.size(), before, "нож из живого не выпал")
	assert_true(FallenState.of().bodies.is_empty())


## Павшие — своя часть мира (StatePart), не поле world_state.gd.
func test_fallen_is_a_state_part() -> void:
	assert_not_null(FallenState.of())
	assert_false(FileAccess.get_file_as_string("res://core/world_state.gd").contains("var fallen"))
	FallenState.of().bodies = [{"battle": "b", "uid": "u", "x": 1, "y": 2, "dir": 3, "knives": [{"part": "leg", "side": 4}]}]
	var snap: Dictionary = JSON.parse_string(JSON.stringify(WorldState.snapshot()))
	FallenState.of().bodies = []
	WorldState.restore(snap)
	assert_eq(FallenState.of().bodies.size(), 1)
	assert_true(FallenState.of().bodies[0].x is int)
	assert_true(FallenState.of().bodies[0].knives[0].side is int)
