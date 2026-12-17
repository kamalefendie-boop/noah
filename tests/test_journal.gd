extends GutTest
## Журнал и знания (решено 10 декабря 2026): Ной догадывается сам; проверенная догадка — обвёл или
## зачеркнул; факт из трёх жизней не портится, вторая и третья жизнь — «стало твёрже» (новое для
## цены застоя); «Откуда знаешь?» помнит прошлый ответ; цепочки журнала (раздел 11).


func before_each() -> void:
	TestKit.reset()


func test_memory_marks_facts_and_news_in_this_life() -> void:
	Knowledge.learn("dogs_bark_at_night")
	TestKit.die()
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	hud.show_journal_page("Память")
	assert_string_contains(hud.journal_text.text, "В этой жизни пока ничего нового")
	var old: RichTextLabel = hud.journal_facts.get_child(1).get_child(0)
	assert_string_contains(old.text, "в этой жизни не слышал")
	assert_false(old.text.contains("Новое"))
	Knowledge.learn("dogs_bark_at_night")
	assert_false(LifeWords.fact_line("dogs_bark_at_night").contains("в этой жизни не слышал"))
	hud.refresh()
	assert_string_contains(hud.journal_text.text, "В этой жизни я уже узнал новое", "повторное знание тоже крепнет")
	Knowledge.learn("woodpile_hideout")
	hud.refresh()
	var fresh: RichTextLabel = hud.journal_facts.get_child(-1).get_child(0)
	assert_string_contains(fresh.text, "Новое")
	assert_false(fresh.text.contains("в этой жизни не слышал"))


func test_memory_shows_only_the_heard_parts_and_removes_complete_lines() -> void:
	var line: Dictionary = Timeline.events["horst_temper_d2"]["lines"][0]
	Knowledge.hear_line(line, 5, 2)
	LoopManager.save()
	Head.reset()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	hud.show_journal_page("Память")
	var text: String = hud.journal_text.get_parsed_text()
	assert_string_contains(text, "Недослышанное")
	assert_string_contains(text, "Ещё раз увижу — шкуру спущу. … [не разобрал]")
	assert_false(text.contains("Пошёл прочь!"))
	TestKit.die()
	Knowledge.hear_line(line, 5, 2)
	hud.refresh()
	assert_false(hud.journal_text.text.contains("Недослышанное"))
	assert_true(Head.facts.has("horst_temper"))


func test_memory_can_expand_older_leads_below_the_three_freshest() -> void:
	Knowledge.learn("goblin_tracks_ford")
	var leads: Array[Dictionary] = Knowledge.open_leads(0)
	assert_gt(leads.size(), Knowledge.MAX_LEADS_SHOWN)
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	hud.show_journal_page("Память")
	var text: String = hud.journal_text.get_parsed_text()
	assert_string_contains(text, "и ещё %d — давние" % (leads.size() - 3))
	for i: int in range(leads.size()):
		assert_eq(text.contains(str(leads[i]["text"])), i < 3)
	hud.journal_text.meta_clicked.emit("old_leads")
	var last: int = -1
	for lead: Dictionary in leads:
		var pos: int = hud.journal_text.get_parsed_text().find(str(lead["text"]))
		assert_gt(pos, last, "свежие сверху, давние ниже")
		last = pos
	hud.journal_text.meta_clicked.emit("old_leads")
	assert_eq(hud.journal_text.get_parsed_text(), text)


# --- догадки ---------------------------------------------------------------

func _with_rule(rule: Dictionary) -> Array[Dictionary]:
	var saved: Array[Dictionary] = Knowledge.deductions.duplicate()
	var r: Dictionary = {"text": "", "true": true, "thought": "Погоди…", "confirms": [] as Array[String],
			"refutes": [] as Array[String], "confirmed_thought": "Так и есть.", "refuted_thought": "Нет."}
	r.merge(rule, true)
	Knowledge.deductions.append(r)
	return saved


func test_guess_appears_by_itself_with_a_thought() -> void:
	var saved: Array[Dictionary] = _with_rule({"id": "t_guess", "from": ["horst_temper", "barrel_in_kitchen"] as Array[String]})
	watch_signals(Knowledge)
	Knowledge.learn("barrel_in_kitchen")
	assert_false(Head.facts.has("t_guess"))
	Knowledge.learn("horst_temper")
	assert_true(Head.facts.has("t_guess"), "все факты правила — догадка в журнале")
	assert_signal_emitted(Knowledge, "guessed")
	assert_eq(ArcData.fact_category("t_guess"), "guess")
	Knowledge.deductions = saved


func test_checked_guess_is_circled_or_struck_and_is_new() -> void:
	var saved: Array[Dictionary] = _with_rule({"id": "t_yes", "from": ["horst_temper", "barrel_in_kitchen"] as Array[String],
			"confirms": ["woodpile_hideout"] as Array[String]})
	_with_rule({"id": "t_no", "from": ["horst_temper", "sivy_drinks_evenings"] as Array[String],
			"refutes": ["woodpile_hideout"] as Array[String]})
	Knowledge.learn("horst_temper")
	Knowledge.learn("barrel_in_kitchen")
	Knowledge.learn("sivy_drinks_evenings")
	assert_eq(Head.guess_marks, {}, "пока не проверены")
	var n: int = Head.news
	watch_signals(Knowledge)
	Knowledge.learn("woodpile_hideout")
	assert_eq(Head.guess_marks, {"t_yes": "confirmed", "t_no": "refuted"})
	assert_eq(Head.news, n + 2, "проверенная догадка — новое для цены застоя")
	assert_signal_emit_count(Knowledge, "guess_checked", 2)
	assert_string_contains(LifeWords.fact_line("t_yes"), "обвёл")
	assert_string_contains(LifeWords.fact_line("t_no"), "[s]")
	Knowledge.learn("woodpile_hideout")
	assert_eq(Head.news, n + 2, "второй раз не считается")
	Knowledge.deductions = saved


func test_guess_formed_after_the_proof_is_marked_at_once() -> void:
	var saved: Array[Dictionary] = _with_rule({"id": "t_late", "from": ["horst_temper", "barrel_in_kitchen"] as Array[String],
			"refutes": ["dogs_bark_at_night"] as Array[String]})
	Knowledge.learn("dogs_bark_at_night")
	Knowledge.learn("horst_temper")
	Knowledge.learn("barrel_in_kitchen")
	assert_eq(str(Head.guess_marks.get("t_late", "")), "refuted")
	Knowledge.deductions = saved


# --- жизни факта -------------------------------------------------------------

func test_second_and_third_life_harden_a_fact_fourth_is_stale() -> void:
	var gains: Array = []
	for i: int in range(4):
		var n: int = Head.news
		Knowledge.learn("horst_temper")
		Knowledge.learn("horst_temper")  # в одной жизни — один раз
		gains.append(Head.news - n)
		assert_eq(Head.fact_life_count("horst_temper"), i + 1)
		TestKit.die("debug")
	assert_eq(gains, [0, 1, 1, 0], "первый раз — новый факт; вторая и третья жизнь — твёрже; четвёртая — нет")


func test_fact_known_in_three_lives_is_not_corrupted() -> void:
	for i: int in range(3):
		Knowledge.learn("horst_temper")
		TestKit.die("debug")
	Head.stress = 16  # «на грани»: память портит записи (ревью избыточности B12)
	TestKit.die("debug")
	assert_false(Head.corrupted.has("horst_temper"), "трижды узнанное не портится")
	Knowledge.learn("barrel_in_kitchen")
	TestKit.die("debug")
	assert_true(Head.corrupted.has("barrel_in_kitchen"), "узнанное однажды — портится")


## B12: порча — только «на грани»; клякса закрывает часть записи, ложного текста нет.
func test_memory_blurs_only_on_the_edge_and_never_lies() -> void:
	Knowledge.learn("horst_temper")
	Head.stress = 14  # «кошмары»
	TestKit.die("debug")
	assert_true(Head.corrupted.is_empty(), "на «кошмарах» журнал не портится")
	Head.corrupted["sivy_drinks_evenings"] = true
	var line: String = LifeWords.fact_line("sivy_drinks_evenings")
	var text: String = ArcData.fact_text("sivy_drinks_evenings")
	var part: String = LifeWords.blot_part(text, ArcData.fact_blur("sivy_drinks_evenings"))
	assert_eq(part, "Хорсту", "без пометки в данных — первое имя не в начале строки")
	assert_true(line.contains("[bgcolor="), "клякса поверх куска")
	assert_true(line.contains("каждый вечер пьёт у костра"), "остальное читается")
	assert_eq(LifeWords.blot_part("Йон спит у котла после полуночи.", "после полуночи"), "после полуночи", "кусок из данных")


func test_third_life_clears_the_blot() -> void:
	Knowledge.learn("horst_temper")
	TestKit.die("debug")
	Head.corrupted["horst_temper"] = true
	Knowledge.learn("horst_temper")
	assert_true(Head.corrupted.has("horst_temper"), "вторая жизнь — клякса ещё есть")
	TestKit.die("debug")
	Knowledge.learn("horst_temper")
	assert_false(Head.corrupted.has("horst_temper"), "третья — запись твёрдая")


# --- «Откуда знаешь?» ------------------------------------------------------------

func _stand_by_yon() -> void:
	var yon: Vector2i = WorldState.person_cell("yon")
	WorldState.noah_x = yon.x + 1
	WorldState.noah_y = yon.y
	if not Grid.is_walkable(WorldState.noah_cell()):
		WorldState.noah_x = yon.x - 1
	var no_entries: Array[Dictionary] = []
	Schedules.entries["yon"] = no_entries


func _ask_dogs() -> void:
	TestKit.wait_unfrozen()  # после возврата Ной стоит застывший
	_stand_by_yon()
	World.submit("talk:yon")
	World.step()
	World.submit("say:yon_ask_dogs")
	World.step()
	assert_eq(WorldState.dialogue["node"], Dialogues.HOW)


func test_how_node_remembers_the_last_answer() -> void:
	Knowledge.learn("dogs_bark_at_night")
	TestKit.die()
	_ask_dogs()
	assert_eq(Dialogues.repeat_option(), "", "в первый раз прошлого ответа нет")
	World.submit("say:how.silent")
	World.step()
	assert_eq(Head.how_answers["yon"], {"answer": "how.silent", "result": "disbelieved"})
	TestKit.die()
	_ask_dogs()
	var first: Dictionary = Dialogues.options()[0]
	assert_eq(str(first["id"]), "how.silent", "прошлый ответ — первым")
	assert_eq(str(first["prev"]), "не поверил")
	assert_eq(Dialogues.repeat_option(), "how.silent", "пробел — тот же ответ")


func test_exposed_lie_is_remembered_as_disbelieved() -> void:
	Knowledge.learn("dogs_bark_at_night")
	TestKit.die()
	_ask_dogs()
	World.submit("say:how.lie.shchuka")
	World.step()
	assert_eq(str(Head.how_answers["yon"]["result"]), "believed")
	World.submit("say:yon_dogs_ok")
	World.step()
	var y: Vector2i = WorldState.person_cell("yon")
	var sh: Dictionary = WorldState.npcs["shchuka"]
	sh["x"] = y.x
	sh["y"] = y.y + 1
	sh["path"] = []
	var no_entries: Array[Dictionary] = []
	Schedules.entries["shchuka"] = no_entries
	TestKit.steps(Dialogues.LIE_EXPOSE_MINUTES * Clock.STEPS_PER_MINUTE + 1)
	assert_eq(str(Head.how_answers["yon"]["result"]), "disbelieved", "ложь вскрылась — «не поверил»")
	TestKit.die()
	_ask_dogs()
	assert_eq(str(Dialogues.options()[0]["prev"]), "не поверил")


# --- цепочки -----------------------------------------------------------------------

func _sivy_at(cell: Vector2i) -> void:
	var sv: Dictionary = WorldState.npcs["sivy"]
	sv["x"] = cell.x
	sv["y"] = cell.y
	sv["path"] = []
	var no_entries: Array[Dictionary] = []
	Schedules.entries["sivy"] = no_entries


func _drug_the_barrel() -> void:
	WorldState.objects["wine_barrel"] = "full"
	WorldState.give_item("sleep_herbs")
	WorldState.busy_arg = 60  # в мере Сивого «в самый раз» — свалится
	Actions._finish("spike_common_sleep@wine_barrel")
	WorldState.set_npc_state("sivy", "drunk", 1)


func test_action_and_the_event_it_caused_make_a_chain() -> void:
	_sivy_at(WorldState.noah_cell() + Vector2i(1, 0))
	_drug_the_barrel()
	var n: int = Head.news
	watch_signals(Knowledge)
	Timeline.on_step(WorldState.step)
	assert_eq(int(WorldState.npc_state("sivy", "awake")), 0, "реактивное событие сработало")
	assert_eq(Head.chains, [["a:spike_common_sleep@wine_barrel", "e:barrel_drugged_sleep"]])
	assert_eq(Head.news, n + 1, "новая цепочка — новое для цены застоя")
	assert_signal_emitted(Knowledge, "chain_found")
	assert_string_contains(Knowledge.chain_line(Head.chains[0]), " → ")


## Звено действия на класс («действие@цель») — его chain_text с именем цели, не пустое
## (аудит Fable 11 декабря 2026, очередь: «@цель» обрезалось, и первое звено было пустым).
func test_class_action_link_keeps_its_target_name() -> void:
	_sivy_at(WorldState.noah_cell() + Vector2i(1, 0))
	var hr: Dictionary = WorldState.npcs["horst"]
	hr["out"] = ""
	hr["x"] = WorldState.noah_x
	hr["y"] = WorldState.noah_y + 1
	hr["path"] = []
	WorldState.give_item("wine_jug")
	Actions._finish("pour_wine@sivy")
	WorldState.set_npc_state("sivy", "drunk", 2)
	WorldState.set_npc_state("horst", "mood", "angry")
	Timeline.fire("sivy_horst_brawl_d2")
	assert_eq(Head.chains, [["a:pour_wine@sivy", "e:sivy_horst_brawl_d2"]])
	var first: String = "Подлил вина — %s" % ArcData.npc_name("sivy")
	assert_eq(Knowledge.base_text("a:pour_wine@sivy"), first)
	assert_eq(Knowledge.chain_line(Head.chains[0]), "%s → %s" % [first,
			Timeline.events["sivy_horst_brawl_d2"]["chain_text"]])
	WorldState.combat = {}


func test_unseen_link_gives_no_chain() -> void:
	var far: Vector2i = WorldState.noah_cell()
	far.x = far.x + 20 if far.x < 20 else far.x - 20
	_sivy_at(far)
	WorldState.noah_dir = posmod(Rules.dir_towards(WorldState.noah_cell(), far) + 4, 8)  # спиной
	_drug_the_barrel()
	Timeline.on_step(WorldState.step)
	assert_eq(int(WorldState.npc_state("sivy", "awake")), 0)
	assert_eq(Head.chains, [], "второе звено Ной не видел и не слышал")


func test_chain_grows_and_is_not_written_twice() -> void:
	_sivy_at(WorldState.noah_cell() + Vector2i(1, 0))
	_drug_the_barrel()
	Timeline.on_step(WorldState.step)
	# Следующее звено — проверочное событие, которое читает состояние Сивого.
	var errors: Array[String] = []
	Timeline.events["t_next"] = {"id": "t_next", "label": "t", "at": -1, "when": [] as Array[Dictionary],
			"lines": [], "if": Rules.compile_conditions(["state:sivy.awake==0"], "t", errors),
			"then": Rules.compile_effects(["set:camp_warned"], "t", errors), "else_if": [],
			"else": [] as Array[Dictionary], "rescue": false, "once": true, "place": "",
			"people": ["sivy"] as Array[String], "chain_text": "Сивый захрапел"}
	assert_eq(errors, [] as Array[String])
	var n: int = Head.news
	Timeline.fire("t_next")
	assert_eq(Head.chains, [["a:spike_common_sleep@wine_barrel", "e:barrel_drugged_sleep", "e:t_next"]], "цепочка стала длиннее")
	assert_eq(Head.news, n + 1)
	TestKit.die("debug")
	_sivy_at(WorldState.noah_cell() + Vector2i(1, 0))
	_drug_the_barrel()
	Timeline.on_step(WorldState.step)
	assert_eq(Head.chains.size(), 1, "начало известной цепочки — не новое")
	Timeline.events.erase("t_next")


func test_world_remembers_links_and_rolls_them_back() -> void:
	_drug_the_barrel()
	assert_false(WorldState.chain_cause.is_empty())
	var snap: Dictionary = WorldState.snapshot()
	WorldState.restore(JSON.parse_string(JSON.stringify(snap)))
	assert_eq(WorldState.snapshot(), snap, "связи цепочек — часть мира, переживают сохранение")
	TestKit.die("debug")
	assert_false(WorldState.chain_prev.has("a:spike_common_sleep@wine_barrel@%d" % int(snap["step"])), "после смерти — мир точки возврата")


func test_memory_groups_by_category_with_new_entries_first() -> void:
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	Head.facts.assign(["dogs_bark_at_night", "woodpile_hideout", "sivy_wounds_from_behind", "goblin_tracks_ford"])
	Head.facts_at_life_start = 2
	var original: Array[String] = Head.facts.duplicate()
	hud.show_journal_page("Память")
	var rows: VBoxContainer = hud.journal_facts
	assert_eq(rows.get_child_count(), 6)
	assert_eq(rows.get_child(0).text, "Тайны")
	assert_eq(rows.get_child(4).text, "Слова")
	var row_ids: Array[int] = [2, 3, 0, 1]
	var indices: Array[int] = [1, 2, 3, 5]
	for i: int in range(indices.size()):
		var line: RichTextLabel = rows.get_child(indices[i]).get_child(0)
		assert_string_contains(line.text, LifeWords.fact_line(original[row_ids[i]]))
		assert_eq(line.text.contains("Новое"), row_ids[i] >= 2)
	assert_eq(Head.facts, original)


func test_breakdown_uses_the_time_of_each_memory() -> void:
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	hud.play_breakdown([{"at": Clock.time_to_step(1, 19, 0), "text": "Встреча"},
			{"at": Clock.time_to_step(2, 7, 30), "text": "Дорога"}])
	assert_eq(hud.overlay_text.text, "вечер первого дня\n\nВстреча")
	hud.overlay.next_moment()
	assert_eq(hud.overlay_text.text, "утро второго дня\n\nДорога")
	hud.overlay.next_moment()
	assert_false(hud.overlay.visible)
