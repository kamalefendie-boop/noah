extends GutTest
## Исправления по аудиту Fable 5.2 от 11 декабря 2026 (claude/review-fable-2026-12-11.md), пачки 1 и 4.
## Номера — как в отчёте (М — механика, К — код, Д — детерминизм, О — проверки данных и тексты,
## Т — тесты). Всё — на заглушках data/arc1/.

const COMBAT: String = "goblin_ravine"
const LOG_DIR: String = "user://test_logs_12_11/"


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true  # бой с незамеченным Ноем проверяет другое — не затихает


func after_each() -> void:
	SessionLog.stop()
	_clean_logs()
	WorldState.combat = {}
	Clock.running = false
	LoopManager.booted = false
	Hud.debug = false
	Development.async_breakdown = false


func _clean_logs() -> void:
	var d: DirAccess = DirAccess.open(LOG_DIR)
	if d == null:
		return
	for f: String in d.get_files():
		d.remove(f)


func _put(code: String, cell: Vector2i) -> Dictionary:
	var n: Dictionary = WorldState.npcs[code]
	n["out"] = ""
	n["x"] = cell.x
	n["y"] = cell.y
	n["path"] = []
	n["goto"] = []
	(n["states"] as Dictionary)["awake"] = 1
	var none: Array[Dictionary] = []
	Schedules.entries[code] = none  # стоит, где поставили
	n["entry"] = -1
	return n


## Жизнь с rp1: ход, ещё ход, смерть до второй точки — снова rp1, у точки запись с решениями.
func _record_life() -> void:
	TestKit.start_at("rp1")
	var a: Vector2i = TestKit.free_run_right(3)
	assert_ne(a, Vector2i(-1, -1))
	World.submit("move:%d,%d" % [a.x, a.y])
	TestKit.steps(40)
	World.submit("move:%d,%d" % [a.x - 2, a.y])
	TestKit.steps(20)
	TestKit.die("debug")
	assert_eq(Head.current_point, "rp1")


# --- М1: невидимая ходьба ------------------------------------------------------------

func test_m1_following_out_of_cover_unhides_noah() -> void:
	var far: Vector2i = TestKit.free_run_right(6)
	assert_ne(far, Vector2i(-1, -1))
	_put("yon", far)
	WorldState.hidden = true  # b:hide
	WorldState.follow = "yon"  # b:follow
	World.step()
	assert_false(WorldState.path.is_empty(), "пошёл за Йоном")
	assert_false(WorldState.hidden, "пошёл — вышел из укрытия, как по команде move")


func test_m1_follow_without_moving_keeps_cover() -> void:
	_put("yon", WorldState.noah_cell() + Vector2i(2, 0))
	WorldState.hidden = true
	WorldState.follow = "yon"
	World.step()
	assert_true(WorldState.path.is_empty(), "Йон и так рядом — идти некуда")
	assert_true(WorldState.hidden, "стоит в укрытии — остаётся спрятанным")


# --- М2, U1: «Повторить путь» — окно из данных, от шага возврата ----------------------

func test_m2_replay_only_within_the_window_from_the_point() -> void:
	_record_life()
	var p0: int = Snapshots.point_step(Head.current_point)
	assert_eq(p0, int(ArcData.point("rp1")["step"]))
	assert_eq(WorldState.step, p0, "жизнь начинается на шаге точки")
	assert_true(Replay.can_start())
	assert_eq(ArcData.replay_window_minutes(), 20)
	World.submit("look:2")
	TestKit.steps(20 * Clock.STEPS_PER_MINUTE)
	assert_eq(WorldState.step, p0 + 20 * Clock.STEPS_PER_MINUTE)
	assert_true(Replay.can_start(), "ровно двадцать минут и только взгляд — ещё можно")
	TestKit.steps(1)
	assert_false(Replay.can_start(), "простоял на шаг дольше — повторять поздно")
	assert_false(Replay.start(0))


func test_replay_window_can_be_overridden_by_the_arc() -> void:
	_record_life()
	var data: Dictionary = ArcData.load_json("return_points.json")
	data.erase("replay_window_minutes")
	ArcData.overlay["return_points.json"] = data
	assert_eq(ArcData.replay_window_minutes(), 20, "без своего окна берём общее")
	data["replay_window_minutes"] = 1
	TestKit.steps(Clock.STEPS_PER_MINUTE)
	assert_true(Replay.can_start())
	TestKit.steps(1)
	assert_false(Replay.can_start())


func test_m2_portrait_hint_hides_when_replay_is_too_late() -> void:
	assert_true(LoopManager.save(), "повтор доступен только с точки возврата")
	var scene: Node3D = (load("res://scenes/camp.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	Clock.running = false
	var p0: int = Snapshots.point_step(Head.current_point)
	assert_eq(WorldState.step, p0)
	Head.recordings[Head.current_point] = [{"commands": [[p0 + 3, 0, "move:1,1"], [p0 + 9, 1, "move:2,2"]],
			"fingerprints": []}]
	var hint: Label = scene.get("_replay_hint")
	scene._update_player_view()
	assert_true(hint.visible, "сразу после возврата — подсказка R")
	WorldState.step = p0 + ArcData.replay_window_minutes() * Clock.STEPS_PER_MINUTE + 1
	scene._update_player_view()
	assert_false(Replay.can_start())
	assert_false(hint.visible, "окно закрылось — подсказки нет")


# --- М3: срыв не тратит новизну причины ------------------------------------------------

func test_m3_breakdown_keeps_the_real_cause_new() -> void:
	var real: String = str(Development.simulate_breakdown()["cause"])
	assert_ne(real, Head.BREAKDOWN, "сидящий Ной погиб в мире")
	Head.stress = Development.limit - 1
	TestKit.die("debug")
	assert_true(Head.cracked)
	var b: Dictionary = Head.deaths[Head.deaths.size() - 1]
	assert_true(Head.is_breakdown(b))
	assert_eq(str(b["cause"]), Head.BREAKDOWN)
	assert_eq(str(b["real_cause"]), real)
	assert_false(bool(b["new"]))
	for k: Variant in Head.deaths[0]:
		assert_true(b.has(k), "у записи срыва есть поле %s" % k)
	assert_false(Head.has_died_of(real), "срыв — не своя смерть")
	assert_false(Head.has_died_of(Head.BREAKDOWN))
	assert_eq(Head.last_death(), Head.deaths[0], "последняя настоящая смерть — до срыва")
	Head.from_dict(JSON.parse_string(JSON.stringify(Head.to_dict())))
	assert_eq(str(Head.deaths[Head.deaths.size() - 1]["real_cause"]), real, "переживает сохранение")
	# Первая настоящая смерть от этой причины — новая: очко и карты.
	Knowledge.learn("horst_temper")
	var points: int = Head.skill_points
	TestKit.die(real)
	var d: Dictionary = Head.deaths[Head.deaths.size() - 1]
	assert_eq(str(d["cause"]), real)
	assert_true(bool(d["new"]), "новая причина")
	assert_true(bool(d["point"]), "с новым фактом — очко")
	assert_eq(Head.skill_points, points + 1)
	assert_gt(Head.skill_deal.size(), 0, "после новой смерти — карты")


# --- К1: после боя людей лагеря снова ведёт распорядок ---------------------------------

func test_k1_camp_people_return_to_their_schedule_after_combat() -> void:
	Head.life = 3
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	Combat.start(COMBAT)
	var c: Dictionary = WorldState.combat
	var p: Dictionary = WorldState.npcs["patrol_1"]
	p["out"] = ""
	p["x"] = 7
	p["y"] = 36
	Combat._join(c, "patrol_1")
	p["entry"] = 0  # будто до боя шёл по записи распорядка
	var u: Dictionary = c["units"]["patrol_1"]
	u["x"] = 8  # бой занёс его в сторону
	Combat._end(c, "win")
	assert_eq(int(p["x"]), 8, "клетка из боя — в мир")
	assert_eq(int(p["entry"]), -3, "распорядок выберет запись заново")
	assert_true(WorldState.combat.is_empty())
	Schedules.on_step(WorldState.step + 1)  # шаг распорядков (в овраге в этот час — снова засада)
	assert_ne(int(p["entry"]), -3, "на следующем шаге распорядок снова ведёт его")
	assert_eq(int(p["entry"]), Schedules.active_entry("patrol_1", WorldState.step + 1))


# --- К2: действие перед завершением проверяется заново --------------------------------

func _sivy_drinking_next_to_noah() -> Dictionary:
	var sv: Dictionary = _put("sivy", WorldState.noah_cell() + Vector2i(1, 0))
	sv["activity"] = "drink"
	WorldState.give_item("wine_jug")
	return sv


func _wine(sv: Dictionary) -> int:
	return int((sv["doses"] as Dictionary).get("wine", 0))


func test_k2_action_finishes_when_still_possible() -> void:
	var sv: Dictionary = _sivy_drinking_next_to_noah()
	assert_true(Actions.start("pour_wine@sivy", WorldState.step))
	assert_eq(WorldState.busy_action, "pour_wine@sivy")
	Actions.on_step(WorldState.busy_until)
	assert_eq(WorldState.busy_action, "")
	assert_false(WorldState.has_item("wine_jug"), "подлил — кувшина нет")
	assert_eq(_wine(sv), 1)


func test_k2_target_walked_away_interrupts_without_consequences() -> void:
	var sv: Dictionary = _sivy_drinking_next_to_noah()
	assert_true(Actions.start("pour_wine@sivy", WorldState.step))
	sv["x"] = int(sv["x"]) + 3
	watch_signals(Actions)
	Actions.on_step(WorldState.busy_until)
	assert_eq(WorldState.busy_action, "", "действие сорвалось")
	assert_true(WorldState.has_item("wine_jug"), "последствий нет — кувшин в руках")
	assert_eq(_wine(sv), 0)
	assert_signal_not_emitted(Actions, "finished")


func test_k2_requirements_are_checked_again() -> void:
	var sv: Dictionary = _sivy_drinking_next_to_noah()
	assert_true(Actions.start("pour_wine@sivy", WorldState.step))
	WorldState.take_item("wine_jug")  # вещи в руках больше нет
	Actions.on_step(WorldState.busy_until)
	assert_eq(WorldState.busy_action, "")
	assert_eq(_wine(sv), 0)
	_sivy_drinking_next_to_noah()
	assert_true(Actions.start("pour_wine@sivy", WorldState.step))
	sv["activity"] = "idle"  # перестал пить — условие цели не выполнено
	Actions.on_step(WorldState.busy_until)
	assert_eq(WorldState.busy_action, "")
	assert_eq(_wine(sv), 0)
	assert_true(WorldState.has_item("wine_jug"))


# --- К3: лог сессии на срыве ------------------------------------------------------------

func _log_lines() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l: String in FileAccess.get_file_as_string(SessionLog.session_path()).split("\n", false):
		out.append(JSON.parse_string(l))
	return out


func _log_of(kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l: Dictionary in _log_lines():
		if str(l["kind"]) == kind:
			out.append(l)
	return out


func _kinds() -> Array[String]:
	var out: Array[String] = []
	for l: Dictionary in _log_lines():
		out.append(str(l["kind"]))
	return out


func test_k3_session_log_writes_death_then_breakdown() -> void:
	_clean_logs()
	SessionLog.start(LOG_DIR)
	Head.stress = Development.limit - 1
	TestKit.die("debug")
	assert_true(Head.cracked)
	var kinds: Array[String] = _kinds()
	assert_true(kinds.has("death") and kinds.has("breakdown"))
	assert_lt(kinds.find("death"), kinds.find("breakdown"), "срыв — после своей смерти")
	var deaths: Array[Dictionary] = _log_of("death")
	assert_eq(deaths.size(), 1)
	assert_eq(str(deaths[0]["cause"]), "debug", "в событии смерти — настоящая смерть")
	var b: Array[Dictionary] = _log_of("breakdown")
	assert_eq(b.size(), 1)
	assert_eq(str(b[0]["real_cause"]), str(Head.deaths[Head.deaths.size() - 1]["real_cause"]))
	assert_eq(int(SessionLog.summary()["breakdowns"]), 1)
	assert_eq(int(SessionLog.summary()["deaths"]), 1)


func test_k3_session_log_breakdown_counted_over_frames() -> void:
	_clean_logs()
	SessionLog.start(LOG_DIR)
	Development.async_breakdown = true
	Head.stress = Development.limit - 1
	TestKit.die("debug")
	assert_true(Head.breakdown_pending)
	assert_eq(_log_of("death").size(), 1)
	assert_eq(_log_of("breakdown").size(), 0, "срыв ещё считается")
	assert_true(Development.breakdown_tick(-1))
	var kinds: Array[String] = _kinds()
	assert_eq(kinds[kinds.size() - 1], "breakdown")
	assert_eq(_log_of("death").size(), 1, "смерть не записана второй раз")
	assert_eq(int(SessionLog.summary()["breakdowns"]), 1)


# --- Д1: «Повторить путь» на жизни с догадкой -------------------------------------------

## Догадка заглушек sivy_fears_horst — из двух фактов; действие «вспомнить» на месте учит оба.
const GUESS: String = "sivy_fears_horst"


func _guess_from_an_action() -> void:
	var a: Dictionary = (ArcData.load_json("actions.json") as Dictionary).duplicate(true)
	(a["actions"] as Array).append({"id": "test_recall", "verb": "", "label": "Вспомнить (тест)",
			"target": "self", "requires": [], "effects": ["learn:horst_temper", "learn:sivy_drinks_evenings"],
			"duration": 1, "noise": 0, "suspicious_to": []})
	ArcData.overlay = {"actions.json": a}
	World.load_arc()
	assert_eq(World.data_errors, [] as Array[String])
	var from: Array = []
	for r: Dictionary in Knowledge.deductions:
		if r["id"] == GUESS:
			from = r["from"]
	assert_true(from.size() == 2 and from.has("horst_temper") and from.has("sivy_drinks_evenings"),
			"заглушка догадки та же")


func test_d1_replay_of_a_life_with_a_guess_reaches_the_end() -> void:
	_guess_from_an_action()
	TestKit.start_at("rp1")
	World.submit("action:test_recall")
	TestKit.steps(3 * Clock.STEPS_PER_MINUTE)
	assert_true(Head.facts.has(GUESS), "догадался в этой жизни")
	assert_false(WorldState.learned.has(GUESS), "догадка — только в голове")
	assert_true(WorldState.learned.has("horst_temper") and WorldState.learned.has("sivy_drinks_evenings"))
	var c: Vector2i = TestKit.free_run_right(2)
	assert_ne(c, Vector2i(-1, -1))
	World.submit("move:%d,%d" % [c.x, c.y])
	TestKit.steps(Clock.STEPS_PER_MINUTE)
	World.submit("move:%d,%d" % [c.x - 1, c.y])
	TestKit.steps(10)
	TestKit.die("debug")
	assert_eq(Head.current_point, "rp1")
	assert_true(Replay.start(0))
	var guard: int = 0
	while Replay.active and guard < 5000:
		World.step()
		guard += 1
	assert_eq(Replay.stopped_reason, "end", "догадка уже в голове — мир тот же")


func test_d1_guess_is_impossible_knowledge_only_without_its_facts() -> void:
	Knowledge.learn("horst_temper")
	Knowledge.learn("sivy_drinks_evenings")
	assert_true(Head.facts.has(GUESS))
	assert_false(Knowledge.is_impossible(GUESS), "догадался из того, что узнал в этой жизни")
	TestKit.die("debug")
	assert_true(Knowledge.is_impossible(GUESS), "новая жизнь: фактов в ней не было — «Откуда знаешь?»")
	Knowledge.learn("horst_temper")
	assert_true(Knowledge.is_impossible(GUESS), "одного факта мало")
	Knowledge.learn("sivy_drinks_evenings")
	assert_false(Knowledge.is_impossible(GUESS), "узнал оба снова — догадка снова своя")


# === Пачка 4: проверки данных, тексты, тесты =============================================

## Ошибки данных арки, если подменить файл: change меняет копию разобранного JSON.
func _errors_with(file: String, change: Callable) -> Array[String]:
	var d: Dictionary = ArcData.load_json(file)
	change.call(d)
	ArcData.overlay = {file: d}
	return World.read_arc()  # без ошибок в консоль: GUT считает push_error провалом


func _has_error(errors: Array[String], part: String) -> bool:
	for e: String in errors:
		if e.contains(part):
			return true
	return false


func test_stub_arc_data_has_no_errors() -> void:
	assert_eq(World.data_errors, [] as Array[String], "заглушки проходят все новые проверки")


# --- О1: коды, которые знает код, — есть в данных -----------------------------------------

func test_o1_codes_known_to_code_are_checked_at_load() -> void:
	var e: Array[String] = _errors_with("items.json", func(d: Dictionary) -> void: (d["items"] as Dictionary).erase(Actions.STONE_ITEM))
	assert_true(_has_error(e, "нет вещи «stone»"), "камень: %s" % [e])
	e = _errors_with("deaths.json", func(d: Dictionary) -> void: (d["causes"] as Dictionary).erase(Actions.WAKE_KILLS_DEFAULT))
	assert_true(_has_error(e, "нет причины «woke_and_killed»"), "проснувшийся: %s" % [e])
	e = _errors_with("deaths.json", func(d: Dictionary) -> void: (d["causes"] as Dictionary).erase(Combat.FALLBACK_CAUSE))
	assert_true(_has_error(e, "Combat.FALLBACK_CAUSE"), "запасная смерть в бою: %s" % [e])
	e = _errors_with("deaths.json", func(d: Dictionary) -> void: (d["causes"] as Dictionary).erase(Head.BREAKDOWN))
	assert_true(_has_error(e, "нет причины «breakdown»"), "срыв: %s" % [e])
	e = _errors_with("skills.json", func(d: Dictionary) -> void: (d["skills"] as Dictionary).erase("stealth"))
	assert_true(_has_error(e, "нет навыка «stealth»"), "навык: %s" % [e])
	e = _errors_with("stress.json", func(d: Dictionary) -> void:
		for stg: Variant in d["stages"]:
			var scar: Dictionary = (stg as Dictionary).get("scar", {})
			if str(scar.get("id", "")) == "jumpy":
				scar["id"] = "jumpy_renamed")
	assert_true(_has_error(e, "нет шрама «jumpy»"), "шрам: %s" % [e])
	e = _errors_with("catches.json", func(d: Dictionary) -> void: (d["bribe_items"] as Dictionary).erase(Catches.SNITCH_BRIBE))
	assert_true(_has_error(e, "Catches.SNITCH_BRIBE"), "откуп доносчицы: %s" % [e])


## Список навыков и шрамов, которые проверяются при загрузке, — все, что код читает по имени.
func test_o1_code_skill_and_scar_lists_match_the_code() -> void:
	var skill: RegEx = RegEx.create_from_string("skill_rank\\(\"([a-z_]+)\"")
	var scar: RegEx = RegEx.create_from_string("has_scar\\(\"([a-z_]+)\"")
	var seen: Dictionary = {}
	for dir: String in ["res://core/", "res://scenes/"]:
		for f: String in DirAccess.get_files_at(dir):
			if not f.ends_with(".gd"):
				continue
			var text: String = FileAccess.get_file_as_string(dir + f)
			for m: RegExMatch in skill.search_all(text):
				seen["skill:" + m.get_string(1)] = true
				assert_true(Development.CODE_SKILLS.has(m.get_string(1)), "%s: навык %s — в Development.CODE_SKILLS" % [f, m.get_string(1)])
			for m: RegExMatch in scar.search_all(text):
				seen["scar:" + m.get_string(1)] = true
				assert_true(Development.CODE_SCARS.has(m.get_string(1)), "%s: шрам %s — в Development.CODE_SCARS" % [f, m.get_string(1)])
	assert_gt(seen.size(), 5, "код читает навыки и шрамы по имени")


# --- О2: реплики — из данных, прежние — по умолчанию ---------------------------------------

func test_o2_catch_offer_texts_come_from_data() -> void:
	assert_eq(Catches.offer_text("promise"), "Пообещать вино")
	var e: Array[String] = _errors_with("catches.json", func(d: Dictionary) -> void:
		d["offer"] = {"line": "Ну что, попался?", "refuse": "Бей уж.", "promise": "", "bogus": "x"})
	assert_true(_has_error(e, "offer — неизвестный текст «bogus»"))
	WorldState.catch_offer = {"by": "laska"}
	WorldState.give_item("wine_jug")
	var texts: Dictionary = {}
	for o: Dictionary in Catches.options():
		texts[o["id"]] = o["text"]
	assert_eq(str(texts.get("give", "")), "Отдать: " + ArcData.item_name("wine_jug"), "нет в данных — прежний текст")
	assert_eq(str(texts.get("promise", "")), Catches.OFFER_TEXTS["promise"], "пустой текст — прежний")
	assert_eq(str(texts.get("refuse", "")), "Бей уж.")
	assert_eq(Catches.offer_line("laska"), "Ну что, попался?")
	WorldState.set_npc_state("laska", "debt", 1)
	assert_eq(Catches.offer_line("laska"), Catches.OFFER_TEXTS["line_debt"])
	WorldState.catch_offer = {}


func test_o2_how_do_you_know_line_comes_from_the_dialogue_file() -> void:
	assert_eq(str(Dialogues.dialogues["sivy"]["how"]), "А тебе кто сказал, щенок?", "# how: в файле разговора")
	assert_eq(str(Dialogues.dialogues["yon"]["how"]), Dialogues.HOW_LINE, "нет # how: — прежняя реплика")
	# «Откуда знаешь?» у Сивого: Ной ссылается на факт, которого в этой жизни не было.
	Head.facts.append("horst_temper")
	WorldState.dialogue = {"id": "sivy", "node": "start", "back": "", "fact": "", "option": ""}
	Dialogues._say("sivy_horst")
	assert_eq(str(WorldState.dialogue["node"]), Dialogues.HOW)
	assert_eq(str((Dialogues.current_node()["lines"] as Array)[0]["text"]), "А тебе кто сказал, щенок?")
	WorldState.dialogue = {}


# --- О3: проверки данных -------------------------------------------------------------------

func _compile_dialogue(text: String) -> Array[String]:
	var errors: Array[String] = []
	var parsed: Dictionary = DialogueScript.parse(text, "test.dialogue", errors)
	Dialogues._compile("test_o3", parsed, "test.dialogue", errors)
	return errors


func test_o3_node_where_every_answer_has_a_condition_is_an_error() -> void:
	var e: Array[String] = _compile_dialogue("# who: sivy\n~ start\nСивый: Ну?\n" +
			"- Вот вино. [if check(\"item:wine_jug\") /] [ID:t_o3_a] => END\n" +
			"- Хорст злой. [if check(\"fact:horst_temper\") /] [#uses=horst_temper] [ID:t_o3_b] => END\n")
	assert_true(_has_error(e, "у всех ответов есть условие"), "%s" % [e])
	e = _compile_dialogue("# who: sivy\n~ start\nСивый: Ну?\n" +
			"- Вот вино. [if check(\"item:wine_jug\") /] [ID:t_o3_c] => END\n- Пока. [ID:t_o3_d] => END\n")
	assert_eq(e, [] as Array[String], "есть ответ без условия — выход есть")


func test_o3_uses_without_fact_condition_is_an_error() -> void:
	var e: Array[String] = _compile_dialogue("# who: sivy\n~ start\nСивый: Ну?\n" +
			"- Хорст злой. [#uses=horst_temper] [ID:t_o3_e] => END\n- Пока. [ID:t_o3_f] => END\n")
	assert_true(_has_error(e, "#uses=horst_temper без условия"), "%s" % [e])
	e = _compile_dialogue("# who: sivy\n~ start\nСивый: Ну?\n" +
			"- Хорст злой. [if check(\"!fact:horst_temper\") /] [#uses=horst_temper] [ID:t_o3_g] => END\n- Пока. [ID:t_o3_h] => END\n")
	assert_true(_has_error(e, "#uses=horst_temper без условия"), "«!fact:» — не то условие")


func test_o3_second_start_combat_is_not_lost_silently() -> void:
	# П12 (ревью боя 11.12) заменило ошибку данных: второй бой откладывается до конца текущего,
	# а тот же бой, что уже идёт, второй раз не ставится.
	Head.life = 3
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	Combat.start(COMBAT)
	assert_false(WorldState.combat.is_empty())
	var turn: int = int(WorldState.combat["turn"])
	var errors: Array[String] = []
	var fx: Array[Dictionary] = Rules.compile_effects(["start_combat:" + COMBAT], "тест", errors)
	Rules.apply(fx)
	assert_eq(str(WorldState.combat["id"]), COMBAT, "идёт прежний бой")
	assert_eq(int(WorldState.combat["turn"]), turn, "бой не начат заново")
	assert_eq((WorldState.combat["pending"] as Array).size(), 0, "тот же бой не откладывается второй раз")
	assert_eq(World.data_errors.size(), 0, "это не ошибка данных")


func test_o3_killing_the_dead_again_gives_nothing() -> void:
	var errors: Array[String] = []
	var fx: Array[Dictionary] = Rules.compile_effects(["kill:yon"], "тест", errors)
	assert_eq(errors, [] as Array[String])
	var cruelty: int = Head.cruelty
	Rules.apply(fx)
	assert_eq(str(WorldState.npcs["yon"]["out"]), "dead")
	assert_eq(Head.cruelty, cruelty + 1)
	Rules.apply(fx)
	assert_eq(Head.cruelty, cruelty + 1, "мёртвого второй раз не убить — жестокость одна")


func test_o3_unknown_npc_fields_are_errors_and_power_is_one_field() -> void:
	var e: Array[String] = _errors_with("npcs.json", func(d: Dictionary) -> void:
		(d["sivy"] as Dictionary)["wonds_max"] = 3
		(d["horst"] as Dictionary)["strength"] = 2
		(d["yon"] as Dictionary)["_note"] = "пояснение можно")
	assert_true(_has_error(e, "sivy — неизвестное поле «wonds_max»"), "%s" % [e])
	assert_true(_has_error(e, "horst — поле «strength» теперь «power»"), "%s" % [e])
	assert_false(_has_error(e, "_note"))
	# Сила человека в бою — то же поле power, что у бойцов из файла боя.
	var d: Dictionary = ArcData.load_json("npcs.json")
	var fighter: String = ""
	for code: String in ArcData.npc_codes():
		if (d[code] as Dictionary).has("power") and bool((d[code] as Dictionary).get("fighter", false)):
			fighter = code
	assert_ne(fighter, "", "у бойца лагеря есть power")
	ArcData.overlay = {}
	World.load_arc()
	Head.life = 3
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	Combat.start(COMBAT)
	var c: Dictionary = WorldState.combat
	_put(fighter, Vector2i(7, 36))
	Combat._join(c, fighter)
	assert_eq(int(c["units"][fighter]["power"]), int(d[fighter]["power"]))


# --- Т2: факт кто-то реально даёт ------------------------------------------------------------

const FACTS_DIR: String = "user://test_fact_sources/"


func test_t2_fact_sources_are_real_givers_not_notes() -> void:
	DirAccess.make_dir_recursive_absolute(FACTS_DIR + "dialogues")
	var files: Dictionary = {
		"facts.json": "{\"facts\": [{\"id\": \"only_noted\", \"sources\": [{\"at\": \"d1 10:00\"}]}]}",
		"events.json": "{\"events\": [{\"id\": \"e\", \"lines\": [{\"who\": \"sivy\", \"text\": \"…\", \"fact\": \"by_line\"}], \"then\": [\"learn:by_event\"]}]}",
		"dialogues/x.dialogue": "~ start\n- А [ID:x_a]\n\tdo apply(\"learn:by_dialogue\")\n\t=> END\n",
	}
	for f: String in files:
		var w: FileAccess = FileAccess.open(FACTS_DIR + f, FileAccess.WRITE)
		w.store_string(str(files[f]))
		w.close()
	var given: Dictionary = TestKit.facts_given_in_data(FACTS_DIR)
	assert_true(given.has("by_line") and given.has("by_event") and given.has("by_dialogue"), "%s" % [given])
	assert_false(given.has("only_noted"), "пометка sources — не источник")
	for f: String in files:
		DirAccess.remove_absolute(FACTS_DIR + f)
	DirAccess.remove_absolute(FACTS_DIR + "dialogues")
	DirAccess.remove_absolute(FACTS_DIR)


func test_t2_every_stub_fact_has_a_real_source() -> void:
	var given: Dictionary = TestKit.facts_given_in_data(ArcData.dir())
	for f: Variant in ArcData.facts():
		var fd: Dictionary = f
		var passive: bool = false
		for s: Variant in fd.get("sources", []):
			passive = passive or bool((s as Dictionary).get("passive", false))
		assert_true(passive or given.has(str(fd["id"])) or str(fd.get("wounds_of", "")) != "", "факт %s" % fd["id"])


# --- Т3: недостающие тесты ---------------------------------------------------------------------

func test_t3_restart_life_returns_to_the_point_and_keeps_the_head() -> void:
	TestKit.start_at("rp1")
	var fp0: String = WorldState.fingerprint()
	var life: int = Head.life
	var a: Vector2i = TestKit.free_run_right(3)
	assert_ne(a, Vector2i(-1, -1))
	World.submit("move:%d,%d" % [a.x, a.y])
	TestKit.steps(30)
	Knowledge.learn("horst_temper")
	assert_ne(WorldState.fingerprint(), fp0)
	watch_signals(LoopManager)
	LoopManager.restart_life("replay")
	assert_eq(WorldState.fingerprint(), fp0, "мир — снимок точки")
	assert_eq(WorldState.step, Snapshots.point_step(Head.current_point))
	assert_true(Recorder.commands.is_empty(), "запись жизни — с начала")
	assert_true(Head.facts.has("horst_temper"), "голова не трогается")
	assert_eq(Head.life, life, "это не смерть")
	assert_signal_emitted_with_parameters(LoopManager, "world_restored", [{"reason": "replay", "point": "rp1"}])


func test_t3_replay_after_idle_time_starts_again_from_the_point() -> void:
	_record_life()
	var p0: int = Snapshots.point_step(Head.current_point)
	World.submit("look:2")  # только смотрел
	TestKit.steps(Clock.STEPS_PER_MINUTE - 2)
	assert_true(Replay.can_start(), "меньше минуты и только взгляд — можно")
	assert_true(Replay.start(0))
	assert_eq(WorldState.step, p0, "повтор идёт снова от точки: простой в него не входит")
	var guard: int = 0
	while Replay.active and guard < 5000:
		World.step()
		guard += 1
	assert_eq(Replay.stopped_reason, "end")


func _walk_and_wait() -> void:
	TestKit.start_at("rp1")
	var a: Vector2i = TestKit.free_run_right(4)
	assert_ne(a, Vector2i(-1, -1))
	World.submit("move:%d,%d" % [a.x, a.y])
	TestKit.steps(3 * World.AUTOSAVE_EVERY_STEPS)


func test_t3_skipping_runs_the_same_world_without_showing_or_saving() -> void:
	_walk_and_wait()
	var fp_shown: String = WorldState.fingerprint()
	LoopManager.booted = true
	var ticks: Array[int] = [0]
	var count: Callable = func() -> void: ticks[0] += 1
	World.ticked.connect(count)
	TestKit.start_at("rp1")
	LoopManager.last_autosave_step = -1
	World.skipping = true
	var a: Vector2i = TestKit.free_run_right(4)
	World.submit("move:%d,%d" % [a.x, a.y])
	TestKit.steps(3 * World.AUTOSAVE_EVERY_STEPS)
	var fp_skipped: String = WorldState.fingerprint()
	var ticks_skipped: int = ticks[0]
	var saved_at: int = LoopManager.last_autosave_step
	World.skipping = false
	TestKit.steps(1)
	World.ticked.disconnect(count)
	assert_eq(fp_skipped, fp_shown, "молча — тот же мир")
	assert_eq(ticks_skipped, 0, "шаги не показываются")
	assert_eq(saved_at, -1, "и не сохраняются на каждом шаге")
	assert_eq(ticks[0], 1, "ожидание кончилось — снова показ")


func test_t3_camp_saves_as_soon_as_wait_ends() -> void:
	var scene: Node3D = (load("res://scenes/camp.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	Clock.running = false
	# Остался один шаг ожидания. Читаем файл сразу, до первого обычного шага мира.
	var finish: int = WorldState.step + 1
	WorldState.wait_until = finish
	scene._skip_wait()
	assert_false(World.skipping)
	var saved: Dictionary = SaveFile.read(TestKit.SAVE_PATH).get("world", {})
	assert_eq(int(saved.get("step", -1)), finish, "сохранён последний шаг ожидания")
	assert_eq(int(saved.get("wait_until", 0)), -1, "после загрузки ожидание не возобновится")


func test_t3_save_and_load_mid_life_then_go_on_the_same() -> void:
	_walk_and_wait()
	World.submit("sneak:on")
	TestKit.steps(50)
	LoopManager.save()
	var a: Vector2i = WorldState.noah_cell() - Vector2i(3, 0)
	var go_on: Callable = func() -> void:
		World.submit("sneak:off")
		World.submit("move:%d,%d" % [a.x, a.y])
		TestKit.steps(2 * Clock.STEPS_PER_HOUR)
	go_on.call()
	var fp: String = WorldState.fingerprint()
	var head: Dictionary = Head.to_dict()
	var rec: Dictionary = Recorder.to_dict()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	go_on.call()
	assert_eq(WorldState.fingerprint(), fp, "после загрузки мир идёт так же")
	assert_eq_deep(Head.to_dict(), head)
	assert_eq_deep(Recorder.to_dict(), rec)
