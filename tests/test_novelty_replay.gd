extends GutTest
## Смерть и возврат (решено 10 декабря 2026 по ревью): что считать новым для цены застоя,
## последнее предупреждение, цена смерти в списке, «Повторить путь» по всем жизням с точки,
## автопоручение встаёт только на новой реплике.


func before_each() -> void:
	TestKit.reset()


# --- новое для цены застоя ----------------------------------------------------

func test_new_in_combat_memory_keeps_a_repeat_at_normal_price() -> void:
	TestKit.die("debug")
	assert_eq(Head.stress, 1)
	Head.note_new()  # например, новый план бойца
	TestKit.die("debug")
	assert_eq(Head.stress, 2, "повтор, но увидел новое — обычная цена")
	var d: Dictionary = Head.deaths[1]
	assert_true(bool(d["fresh"]))
	assert_false(bool(d["stale"]))
	TestKit.die("debug")
	assert_eq(Head.stress, 4, "повтор без нового — вдвое")
	assert_true(bool(Head.deaths[2]["stale"]))
	assert_eq(Head.skill_points, 1, "новое в памяти боя — тоже новое: причина, ещё не плативши, даёт очко (13.12)")


func test_heavy_and_stale_are_written_into_the_death() -> void:
	TestKit.die("debug_heavy")
	TestKit.die("debug_heavy")
	var d: Dictionary = Head.deaths[1]
	assert_true(bool(d["heavy"]))
	assert_true(bool(d["stale"]))
	assert_eq(Head.stress, 2 + 2, "тяжёлая и повторная не перемножаются")


func test_a_phrase_folded_from_fragments_is_new() -> void:
	var line: Dictionary = {"id": "test_line", "who": "yon", "text": "раз|два", "fact": ""}
	var n: int = Head.news
	Knowledge.hear_line(line, 10, 2)
	assert_true(Knowledge.last_heard_new, "первый обрывок — новое в памяти")
	assert_eq(Head.news, n, "обрывок — ещё не фраза")
	Knowledge.hear_line(line, 10, 2)
	assert_false(Knowledge.last_heard_new, "тот же обрывок — не новое")
	Knowledge.hear_line(line, 11, 2)
	assert_false(Knowledge.last_heard_new, "в той же жизни другая клетка не даёт следующую часть")
	assert_eq(Head.news, n)
	TestKit.die()
	Knowledge.hear_line(line, 10, 2)
	assert_true(Knowledge.last_heard_new)
	assert_eq(Head.news, n + 1, "фраза сложилась — новое для цены застоя")
	Knowledge.hear_line(line, 1, 2)
	assert_false(Knowledge.last_heard_new, "целиком уже слышал")
	assert_eq(Head.news, n + 1)


func test_fragment_from_another_life_completes_only_the_memory() -> void:
	var fact: String = str(ArcData.facts()[1]["id"])
	var line: Dictionary = {"id": "test_parts", "text": "один|два", "fact": fact}
	var start: Dictionary = WorldState.snapshot()
	Knowledge.hear_line(line, 5, 2)
	var fp: String = WorldState.fingerprint()
	TestKit.die()
	WorldState.restore(start)
	Knowledge.hear_line(line, 5, 2)
	assert_true(Head.facts.has(fact))
	assert_eq(WorldState.fingerprint(), fp, "тот же обрывок по дальности — тот же мир")
	Knowledge.hear_line(line, 1, 2)
	assert_true(WorldState.learned.has(fact))


func test_heard_fragment_survives_save_and_full_line_still_stops_once() -> void:
	var yon: Dictionary = WorldState.npcs["yon"]
	yon["x"] = WorldState.noah_x + Perception.HEAR_FRAGMENT
	yon["y"] = WorldState.noah_y
	yon["out"] = ""
	var lines: Array = [{"id": "test_far", "who": "yon", "text": "один|два", "fact": ""}]
	WorldState.auto_errand = true
	Perception.overhear(lines)
	assert_false(WorldState.auto_errand)
	assert_true(LoopManager.save())
	WorldState.reset()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	WorldState.auto_errand = true
	Perception.overhear(lines)
	assert_true(WorldState.auto_errand)
	WorldState.npcs["yon"]["x"] = WorldState.noah_x + 1
	Perception.overhear(lines)
	assert_false(WorldState.auto_errand)
	WorldState.auto_errand = true
	Perception.overhear(lines)
	assert_true(WorldState.auto_errand)


func test_auto_errand_stops_only_on_a_new_line() -> void:
	var yon: Dictionary = WorldState.npcs["yon"]
	yon["x"] = WorldState.noah_x + 1
	yon["y"] = WorldState.noah_y
	yon["out"] = ""
	var lines: Array = [{"id": "test_line2", "who": "yon", "text": "одна фраза", "fact": ""}]
	WorldState.auto_errand = true
	Perception.overhear(lines)
	assert_false(WorldState.auto_errand, "новая реплика — встал")
	WorldState.auto_errand = true
	Perception.overhear(lines)
	assert_true(WorldState.auto_errand, "уже слышанная — идёт дальше")
	WorldState.auto_errand = false


func _fight() -> void:
	WorldState.noah_x = 9
	WorldState.noah_y = 18
	WorldState.noah_dir = 0
	WorldState.noah_heading = 0
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"
	Combat.combats["test_fight"] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "camp": [] as Array[String],
			"on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary],
			"units": [{"id": "g", "name": "g", "kind": "goblin", "cell": [12, 18], "dir": 4, "armor": "none",
			"wounds_max": 3, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1}]}
	Combat.start("test_fight")


func test_combat_plans_and_new_turns_are_new() -> void:
	WorldState.step = Clock.time_to_step(2, 12, 0)
	var n: int = Head.news
	_fight()
	assert_eq(Head.news, n + 1, "до первого хода этого боя Ной ещё не доживал")
	World.submit("cend")
	World.step()
	var after: int = Head.news
	assert_gt(after, n + 1, "план бойца, виденный впервые, и второй ход — новое")
	WorldState.combat = {}
	_fight()
	assert_eq(Head.news, after, "тот же первый ход — уже не новое")
	# «Стало твёрже» (ревью наград R1): тот же план во второй и третий раз — новое, в четвёртый — застой.
	var gains: Array = []
	for i: int in range(3):
		if i > 0:
			WorldState.combat = {}
			_fight()
		var before: int = Head.news
		World.submit("cend")
		World.step()
		gains.append(Head.news > before)
	assert_eq(gains, [true, true, false], "второй и третий раз — новое, четвёртый — нет")
	WorldState.combat = {}
	Combat.combats.erase("test_fight")


# --- последнее предупреждение ------------------------------------------------

func test_last_warning_when_the_next_death_can_reach_the_limit() -> void:
	Head.stress = Development.limit - 3
	assert_false(Development.on_edge())
	Head.stress = Development.limit - 2
	assert_true(Development.on_edge(), "самая дорогая смерть (+2) доведёт до предела")
	assert_ne(Development.edge_thought(), "")
	var before: String = Development.edge_thought()
	Head.cracked = true
	assert_ne(Development.edge_thought(), before, "после срыва — мысль о конце")
	Head.stress = Development.limit
	assert_false(Development.on_edge())


func test_journal_mark_after_return() -> void:
	assert_eq(Hud.return_mark(), "")
	TestKit.die("debug")
	TestKit.die("debug")
	assert_string_contains(Hud.return_mark(), "вдвое")
	Head.note_new()
	TestKit.die("debug")
	assert_string_contains(Hud.return_mark(), "новое")


# --- «Повторить путь» ---------------------------------------------------------

## Жизнь с rp1: три хода, смерть. Возвращает [шаг последнего решения, клетка Ноя перед ним].
func _record_life() -> Array:
	TestKit.start_at("rp1")
	var a: Vector2i = TestKit.free_run_right(3)
	assert_ne(a, Vector2i(-1, -1))
	World.submit("move:%d,%d" % [a.x, a.y])
	TestKit.steps(40)
	World.submit("look:2")
	TestKit.steps(30)
	World.submit("move:%d,%d" % [a.x - 2, a.y])
	TestKit.steps(50)
	var last_step: int = WorldState.step
	var cell: Vector2i = WorldState.noah_cell()
	World.submit("move:%d,%d" % [a.x, a.y])
	TestKit.steps(20)
	TestKit.die("debug")
	assert_eq(Head.current_point, "rp1", "смерть до второй точки — снова rp1")
	return [last_step, cell]


func test_replay_wait_stops_on_the_same_line_even_if_head_remembers_it() -> void:
	var at: int = WorldState.step + 1
	var empty: Array[Dictionary] = []
	var line: Dictionary = {"id": "test_wait", "who": "noah", "text": "фраза", "fact": ""}
	Timeline.events["test_wait"] = {"id": "test_wait", "label": "", "when": empty,
			"if": empty, "then": empty, "lines": [line]}
	Timeline.by_step[at] = ["test_wait"]
	World.submit("wait")
	World.step()
	assert_gte(WorldState.wait_until, 0)
	World.step()
	assert_eq(WorldState.wait_until, -1)
	assert_true(Head.fragments.has("test_wait"))
	# До следующей команды повтор сверит отпечаток с уже прерванным ожиданием.
	TestKit.steps(Clock.STEPS_PER_MINUTE)
	World.submit("sneak:on")
	World.step()
	TestKit.die()
	assert_true(Replay.start(0))
	TestKit.steps(2)
	assert_eq(WorldState.wait_until, -1)
	TestKit.steps(Clock.STEPS_PER_MINUTE + 1)
	assert_eq(Replay.stopped_reason, "end")


func test_replay_runs_to_the_last_decision() -> void:
	var r: Array = _record_life()
	assert_eq(Head.records_for("rp1").size(), 1)
	assert_eq(int(Head.deaths[0]["rec"]), 0)
	assert_eq(Replay.lives_here(), [0] as Array[int])
	assert_true(Replay.can_start())
	assert_true(Replay.start(0))
	var guard: int = 0
	while Replay.active and guard < 5000:
		World.step()
		guard += 1
	assert_eq(Replay.stopped_reason, "end")
	assert_eq(WorldState.step, int(r[0]) + 1, "встал на шаге последнего решения")
	assert_eq(WorldState.noah_cell(), r[1], "мир тот же, что в той жизни")
	assert_eq(Recorder.commands.size(), 3, "поданное пишется в запись новой жизни")


func test_all_lives_from_a_point_are_kept_when_asked() -> void:
	Replay.keep_all_lives = true
	_record_life()
	_record_life()
	Replay.keep_all_lives = false
	assert_eq(Head.records_for("rp1").size(), 2)
	assert_eq(Replay.lives_here(), [1, 0] as Array[int], "последняя — первой")
	assert_eq(int(Head.deaths[1]["rec"]), 1)
	var d: Dictionary = Head.to_dict()
	Head.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_eq(Head.records_for("rp1").size(), 2, "переживает сохранение")


## В демо выбора старой жизни нет (ревью избыточности B10): у точки — одна запись, последняя,
## которую есть что повторить; сохранение не растёт с числом жизней (аудит Fable 11 декабря 2026, П2).
func test_only_the_last_replayable_life_is_kept() -> void:
	_record_life()
	_record_life()
	assert_eq(Head.records_for("rp1").size(), 1)
	assert_eq(Replay.lives_here(), [0] as Array[int])
	assert_eq(int(Head.deaths[0]["rec"]), -1, "запись первой жизни выброшена")
	assert_eq(int(Head.deaths[1]["rec"]), 0)
	# Жизнь без решений (только смерть) не вытесняет ту, что есть повторить.
	TestKit.die("debug")
	assert_eq(Head.current_point, "rp1")
	assert_eq(Head.records_for("rp1").size(), 1)
	assert_eq(int(Head.deaths[1]["rec"]), 0)
	assert_eq(int(Head.deaths[2]["rec"]), -1)
	assert_true(Replay.start(0), "R повторяет последнюю жизнь с решениями")


func test_old_single_recording_format_loads() -> void:
	var d: Dictionary = Head.to_dict()
	d["recordings"] = {"rp1": {"commands": [[1, 0, "move:1,1"]], "fingerprints": []}}
	Head.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_eq(Head.records_for("rp1").size(), 1)


func test_replay_only_right_after_return() -> void:
	_record_life()
	TestKit.wait_unfrozen()  # после возврата Ной стоит застывший — команды не принимаются
	World.submit("look:3")
	World.step()
	assert_true(Replay.can_start(), "посмотреть по сторонам можно")
	var c: Vector2i = TestKit.free_run_right(1)
	World.submit("move:%d,%d" % [c.x, c.y])
	World.step()
	assert_false(Replay.can_start(), "сделал шаг — повторять поздно")
	assert_false(Replay.start(0))


func test_replay_stops_when_the_world_diverges() -> void:
	_record_life()
	var rec: Dictionary = Head.records_for("rp1")[0]
	var fps: Array = rec["fingerprints"]
	(fps[1] as Array)[1] = "не тот мир"
	assert_true(Replay.start(0))
	var guard: int = 0
	while Replay.active and guard < 5000:
		World.step()
		guard += 1
	assert_eq(Replay.stopped_reason, "diverged")


func test_replay_stops_on_an_unavailable_action() -> void:
	_record_life()
	var rec: Dictionary = Head.records_for("rp1")[0]
	var cmds: Array = rec["commands"]
	cmds.insert(1, [int((cmds[0] as Array)[0]) + 5, 0, "action:no_such_action"])
	assert_true(Replay.start(0))
	var guard: int = 0
	while Replay.active and guard < 5000:
		World.step()
		guard += 1
	assert_eq(Replay.stopped_reason, "unavailable")
