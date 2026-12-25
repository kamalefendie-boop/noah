extends GutTest
## Бой рассказывает, что произошло (#4, U13): строки боя игроку — сразу или по ходу показа хода
## остальных; слово над бойцом; лента CombatHud; строки о конце боя и целях.

const FIGHT: String = "test_fight_tell"

var _told: Array[Array] = []


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.items["knives"] = 4
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"
	_told.clear()
	Combat.told.connect(_on_told)


func after_each() -> void:
	Combat.told.disconnect(_on_told)
	Combat.combats.erase(FIGHT)
	WorldState.combat = {}


func _on_told(text: String, who: String, word: String) -> void:
	_told.append([text, who, word])


func _fight(units: Array, noah: Vector2i, noah_dir: int, extra: Dictionary = {}) -> Dictionary:
	WorldState.noah_x = noah.x
	WorldState.noah_y = noah.y
	WorldState.noah_dir = noah_dir
	WorldState.noah_heading = noah_dir
	var cd: Dictionary = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "units": units,
			"ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	cd.merge(extra, true)
	Combat.combats[FIGHT] = cd
	Combat.start(FIGHT)
	return WorldState.combat


func _goblin(id: String, cell: Array, dir: int) -> Dictionary:
	return {"id": id, "name": id, "kind": "goblin", "cell": cell, "dir": dir, "armor": "none",
			"wounds_max": 6, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1}


func test_tell_outside_the_show_goes_to_the_player_at_once() -> void:
	Combat.tell("Ной затаился", Combat.NOAH, "затаился")
	assert_eq(_told, [["Ной затаился", "noah", "затаился"]] as Array[Array])


func test_lines_of_the_others_turn_wait_for_the_show() -> void:
	_fight([_goblin("g", [11, 18], 4)], Vector2i(10, 18), 0)
	WorldState.combat.units.g.x = CombatGrid.noah().x + 1
	_told.clear()
	for command: String in ["cend", "cdodge:no"]:
		World.submit(command)
		World.step()
	var says: Array[Dictionary] = []
	for e: Dictionary in Combat.show_events:
		if str(e["k"]) == "say":
			says.append(e)
	var hurt: bool = false
	for e: Dictionary in says:
		hurt = hurt or (str(e["who"]) == Combat.NOAH and str(e["word"]) == "ранен")
	assert_true(hurt, "удар гоблина по Ною — строка со словом «ранен» над Ноем — в показе: %s" % str(says))
	for t: Array in _told:
		assert_ne(str(t[1]), Combat.NOAH, "пока показ не дошёл, строка о ране Ноя игроку не ушла")


func test_hud_keeps_three_lines_in_fight_and_fades_after() -> void:
	var hud: CombatHud = CombatHud.new()
	add_child_autofree(hud)
	for t: String in ["раз", "два", "два", "три", "четыре"]:
		hud.push(t)
	assert_eq(hud.lines(), ["два", "три", "четыре"] as Array[String], "три последних, повтор подряд не берётся")
	hud.tick(CombatHud.LINE_SECONDS * 2.0, true)
	assert_eq(hud.lines().size(), 3, "в бою строки не гаснут")
	hud.tick(CombatHud.LINE_SECONDS + 0.1, false)
	assert_eq(hud.lines().size(), 0, "после боя гаснут")


func test_end_and_goal_lines() -> void:
	assert_eq(Combat.end_line("flee"), "", "уход — своя строка, без второй")
	assert_ne(Combat.end_line("win"), "")
	Combat.combats[FIGHT] = {"goals": [{"id": "hold_on", "thought": "Продержаться бы."}]}
	assert_eq(CombatGoals.goal_line(FIGHT, "hold_on", "done"), "Цель выполнена: Продержаться бы.")
	assert_eq(CombatGoals.goal_line(FIGHT, "other", "failed"), "Цель провалена")


func test_queue_view_marks_done_now_next() -> void:
	_fight([_goblin("g", [14, 10], 4)], Vector2i(10, 10), 0)
	var v: Array[Dictionary] = Combat.queue_view()
	assert_eq(v.size(), 2)
	assert_eq(str(v[0]["uid"]), Combat.NOAH, "напал Ной — он первый")
	assert_eq(str(v[0]["state"]), "now")
	assert_eq(str(v[1]["state"]), "next")
	assert_string_contains(CombatHud.queue_bbcode(v), "▸ Ной")
	WorldState.combat = {}
	assert_eq(Combat.queue_view().size(), 0, "вне боя очереди нет")


func test_turn_spent_and_tired_thought() -> void:
	_fight([_goblin("g", [16, 10], 4)], Vector2i(10, 10), 0)
	assert_false(Combat.noah_turn_spent(), "в начале хода есть и шаги, и действие")
	WorldState.combat["acted"] = true
	WorldState.combat["moves"] = 0
	WorldState.combat["noah_force"] = 0
	assert_true(Combat.noah_turn_spent())
	assert_ne(CombatFatigue.tier_thought(Combat.SPENT), "", "у «выдохся» есть мысль")
	assert_eq(CombatFatigue.tier_thought(Combat.FRESH), "")


func test_blow_preview_by_side_and_words() -> void:
	_fight([_goblin("g", [14, 10], 4)], Vector2i(10, 10), 0)
	var pv: Dictionary = Combat.blow_preview("g")
	assert_eq(int(pv["front"]), 1, "спереди и видит — рана")
	assert_eq(int(pv["side"]), 2, "сбоку и не знает о Ное — открыт")
	assert_eq(int(pv["back"]), 2, "сзади — две")
	WorldState.combat["units"]["g"]["seen"][Combat.NOAH] = [CombatGrid.noah().x, CombatGrid.noah().y]
	assert_eq(int(Combat.blow_preview("g")["side"]), 1, "сбоку, но знает — рана")
	WorldState.combat["units"]["g"]["armor"] = "plate"
	assert_eq(int(Combat.blow_preview("g")["front"]), 0, "латы спереди — не возьмёт")
	assert_string_contains(CombatHud.blow_words({"front": 0, "side": 1, "back": 2}), "спереди — не возьмёт")
	assert_eq(CombatHud.throw_words(0.0, false), "Бросок: нож не возьмёт")
	assert_eq(CombatHud.throw_words(-1.0, false), "Бросок: наверняка")


func test_target_at_only_what_noah_sees() -> void:
	_fight([_goblin("g", [14, 18], 4)], Vector2i(10, 18), 0)
	assert_eq(Combat.target_at(CombatGrid.from_world(Vector2i(14, 18))), "g", "впереди и видно")
	assert_eq(Combat.target_at(CombatGrid.from_world(Vector2i(13, 18))), "", "пустая клетка")
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	assert_eq(Combat.target_at(CombatGrid.from_world(Vector2i(14, 18))), "", "за спиной Ноя — не видно, не подсвечивается")


func test_minigame_windup_ignores_early_press_and_slow_hint_after_misses() -> void:
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	var commands: Array[String] = []
	var notes: Array[String] = []
	hud.command.connect(func(cmd: String) -> void: commands.append(cmd))
	hud.service.connect(func(t: String) -> void: notes.append(t))  # подсказка про F8 — служебная (#337)
	hud.minigame.target = "x"
	hud.minigame.show_band(0.2)
	assert_lt(hud.minigame.t, 0.0, "замах: стрелка ещё стоит")
	hud.stop_minigame()
	assert_eq(commands.size(), 0, "нажатие в замахе не считается")
	for i: int in range(MinigameBand.MISSES_FOR_SLOW_HINT):
		hud.minigame.show_band(0.2)
		hud.minigame.t = 0.001  # у края — мимо
		hud.stop_minigame()
	assert_eq(commands.size(), MinigameBand.MISSES_FOR_SLOW_HINT)
	assert_eq(notes.size(), 1, "после трёх промахов подряд — одна подсказка про медленную стрелку")
	LoopManager.close_strip()


func test_noah_reach_within_moves_and_cursor_words() -> void:
	_fight([_goblin("g", [16, 18], 4)], Vector2i(10, 18), 0)
	var reach: Dictionary = CombatNoah.noah_reach()
	var left: int = Combat.noah_cells_left()
	assert_gt(reach.size(), 0, "в свой ход Ной куда-то дойдёт")
	for cell: Variant in reach:
		assert_lte(int(reach[cell]), left, "не дальше, чем шагов осталось")
		assert_eq(CombatNoah.path_for_noah(cell).size(), int(reach[cell]))
	assert_false(reach.has(Vector2i(32, 36)), "на клетку врага не встать")
	assert_eq(CombatHud.cursor_words(3, false), "шагов 3 · действие есть")
	WorldState.combat["phase"] = "others"
	assert_eq(CombatNoah.noah_reach().size(), 0, "не его ход — пусто")
