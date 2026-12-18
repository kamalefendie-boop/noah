extends GutTest
## Разговоры: открытие рядом с собеседником, время стоит, выбор say:id, «Откуда знаешь?»,
## witchcraft за молчание, вскрытая ложь, положение в разговоре сохраняется.


func before_each() -> void:
	TestKit.reset()
	_stand_by_yon()


func _stand_by_yon() -> void:
	var yon: Vector2i = WorldState.person_cell("yon")
	WorldState.noah_x = yon.x + 1
	WorldState.noah_y = yon.y
	if not Grid.is_walkable(WorldState.noah_cell()):
		WorldState.noah_x = yon.x - 1
	var no_entries: Array[Dictionary] = []
	Schedules.entries["yon"] = no_entries


func _ids(list: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for o: Dictionary in list:
		out.append(str(o["id"]))
	return out


func _option(id: String) -> Dictionary:
	for answer: Dictionary in Dialogues.options():
		if answer["id"] == id:
			return answer
	fail_test("Нет ответа %s" % id)
	return {}


func test_open_freezes_time_and_say_moves_on() -> void:
	assert_true(_ids(Dialogues.available()).has("talk:yon"))
	World.submit("talk:yon")
	World.step()
	assert_true(Dialogues.is_open())
	var s: int = WorldState.step
	TestKit.steps(5)
	assert_eq(WorldState.step, s, "в разговоре время стоит")
	World.submit("say:yon_bye")
	World.step()
	assert_false(Dialogues.is_open())


func test_option_needs_fact_and_known_fact_works() -> void:
	World.submit("talk:yon")
	World.step()
	assert_false(_ids(Dialogues.options()).has("yon_ask_sivy"), "без факта реплики нет")
	Knowledge.learn("sivy_drinks_evenings")
	assert_true(_ids(Dialogues.options()).has("yon_ask_sivy"))
	assert_false(_option("yon_ask_sivy")["impossible"])
	World.submit("say:yon_ask_sivy")
	World.step()
	assert_eq(WorldState.dialogue["node"], "sivy", "факт узнан в этой жизни — без вопросов")


func test_impossible_knowledge_and_silence() -> void:
	Knowledge.learn("dogs_bark_at_night")
	TestKit.die()
	TestKit.wait_unfrozen()  # после возврата Ной стоит застывший
	_stand_by_yon()
	World.submit("talk:yon")
	World.step()
	assert_true(_option("yon_ask_dogs")["impossible"])
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	hud.refresh()
	var button: Button = hud.dialogue_options.get_child(_ids(Dialogues.options()).find("yon_ask_dogs"))
	assert_string_contains(button.text, "спросит, откуда знаю")
	World.submit("say:yon_ask_dogs")
	World.step()
	assert_eq(WorldState.dialogue["node"], Dialogues.HOW, "«Откуда знаешь?»")
	assert_false(_option("how.silent")["risky"])
	watch_signals(Head)
	World.submit("say:how.silent")
	World.step()
	assert_eq(WorldState.witchcraft, 1, "промолчал — колдовство")
	assert_false(Dialogues.is_open())
	assert_signal_emitted_with_parameters(Head, "noah_thought", ["disbelieved", "Не поверил. Запомнит."])
	assert_eq(Thoughts.rank_of("disbelieved"), Thoughts.rank_of("border"))


func test_lie_with_source_can_be_exposed() -> void:
	Knowledge.learn("dogs_bark_at_night")
	TestKit.die()
	TestKit.wait_unfrozen()
	_stand_by_yon()
	World.submit("talk:yon")
	World.step()
	World.submit("say:yon_ask_dogs")
	World.step()
	var y: Vector2i = WorldState.person_cell("yon")
	var sh: Dictionary = WorldState.npcs["shchuka"]
	sh["x"] = y.x + Rules.NEAR_CELLS + 1
	sh["y"] = y.y
	assert_false(_option("how.lie.shchuka")["risky"])
	sh["x"] = y.x
	sh["y"] = y.y + 1
	# Щука стоит рядом с Йоном и никуда не уходит по распорядку (иначе на границе записи он уйдёт).
	sh["path"] = []
	var no_entries: Array[Dictionary] = []
	Schedules.entries["shchuka"] = no_entries
	assert_true(_option("how.lie.shchuka")["risky"], "могут поговорить прямо сейчас")
	World.submit("say:how.lie.shchuka")
	World.step()
	assert_eq(WorldState.witchcraft, 0, "удачная ложь не трогает счётчик")
	assert_eq(WorldState.dialogue["node"], "dogs", "разговор пошёл дальше")
	World.submit("say:yon_dogs_ok")
	World.step()
	watch_signals(Head)
	TestKit.steps(Dialogues.LIE_EXPOSE_MINUTES * Clock.STEPS_PER_MINUTE + 1)
	assert_eq(WorldState.witchcraft, 1, "Йон поговорил со Щукой — ложь вскрылась")
	assert_signal_emitted_with_parameters(Head, "noah_thought", ["lie_exposed", "Они поговорили. Теперь он знает, что я соврал."])
	assert_eq(Thoughts.rank_of("lie_exposed"), Thoughts.rank_of("border"))


func test_only_a_fully_heard_destination_makes_the_answer_grey() -> void:
	Knowledge.learn("goblin_tracks_ford")
	World.submit("talk:yon")
	World.step()
	Head.heard["yon:warned:0"] = true
	assert_false(_option("yon_warn")["heard"], "первой реплики мало")
	Head.heard["yon:warned:1"] = true
	assert_true(_option("yon_warn")["heard"])
	assert_false(_option("yon_bye")["heard"], "END не содержит реплик")
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	hud.refresh()
	var button: Button = hud.dialogue_options.get_child(_ids(Dialogues.options()).find("yon_warn"))
	assert_eq(button.get_theme_color("font_color"), Color(DialogueView.COLOR_HEARD))
	assert_eq(DialogueView.LEVER_NAMES["leverage"], "СЛАБОСТЬ")


func test_dialogue_history_stays_until_the_end_of_the_life() -> void:
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	hud.command.connect(World.submit)
	World.submit("talk:yon")
	World.step()
	hud.refresh()
	# После ответа цвет меняется, а имя из шапки возвращается в историю.
	var first: String = hud.dialogue_text.get_parsed_text()
	assert_ne(first, "")
	var reply: String = str(_option("yon_bye")["text"])
	hud.say_option(_ids(Dialogues.options()).find("yon_bye"))
	World.step()
	hud.refresh()
	assert_false(Dialogues.is_open())
	World.submit("talk:yon")
	World.step()
	hud.refresh()
	var history: String = hud.dialogue_text.get_parsed_text()
	assert_string_contains(history, first)
	assert_string_contains(history, reply)
	assert_eq(history.count(first), 2)
	assert_true(history.begins_with(hud.dialogue_name.text.to_upper() + " — " + first))
	World.submit("say:yon_bye")
	World.step()
	TestKit.die()
	assert_true(hud.dialogue.history.is_empty())


func test_position_in_dialogue_survives_save() -> void:
	World.submit("talk:yon")
	World.step()
	LoopManager.save()
	WorldState.reset()
	assert_false(Dialogues.is_open())
	LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH))
	assert_true(Dialogues.is_open(), "выходом из игры из разговора не сбежать")


## Файлы разговоров — настоящий формат Dialogue Manager: его компилятор их принимает,
## значит редактор плагина их подсвечивает без ошибок.
func test_dialogue_files_compile_in_dialogue_manager() -> void:
	var dir: DirAccess = DirAccess.open(Dialogues.dir_path())
	var compiler: GDScript = load("res://addons/dialogue_manager/compiler/compiler.gd")
	for f: String in dir.get_files():
		if not f.ends_with(".dialogue"):
			continue
		var result: RefCounted = compiler.call("compile_string", FileAccess.get_file_as_string(Dialogues.dir_path() + f), Dialogues.dir_path() + f)
		var errs: Array = result.get("errors")
		var text: Array[String] = []
		for e: Variant in errs:
			text.append("строка %d: ошибка %d" % [int((e as Object).get("line_number")) + 1, int((e as Object).get("error"))])
		assert_eq(text, [] as Array[String], f)


## Теги жестоких реплик (#cruel, #cruel_of=ID) — обычные теги Dialogue Manager: компилятор плагина их
## принимает, наш разбор — понимает.
func test_cruel_tags_pass_dialogue_manager() -> void:
	var text: String = "~ start\nЩука: Ну?\n- Злое. [#cruel] [ID:c_a] => END\n- Ничего. [ID:c_b] => END\n- Отстань. [#cruel_of=c_b] [ID:c_c] => END\n"
	var compiler: GDScript = load("res://addons/dialogue_manager/compiler/compiler.gd")
	var result: RefCounted = compiler.call("compile_string", text, "res://cruel_test.dialogue")
	assert_eq((result.get("errors") as Array).size(), 0, "плагин принимает теги")
	var errors: Array[String] = []
	var parsed: Dictionary = DialogueScript.parse(text, "t", errors)
	assert_eq(errors, [] as Array[String])
	var opts: Array = parsed["nodes"]["start"]["options"]
	assert_true(bool((opts[0] as Dictionary)["cruel"]))
	assert_eq(str((opts[2] as Dictionary)["cruel_of"]), "c_b")
	var file: String = FileAccess.get_file_as_string(Dialogues.dir_path() + "shchuka.dialogue")
	assert_true(file.contains("#cruel]") and file.contains("#cruel_of="), "заглушки с тегами есть в файлах арки")


func test_parsed_like_dialogue_manager() -> void:
	assert_true(Dialogues.dialogues.has("yon"))
	assert_true(Dialogues.dialogues.has("sivy"))
	assert_eq(World.data_errors, [] as Array[String])
	var n: Dictionary = Dialogues.dialogues["sivy"]["nodes"]["angry"]
	assert_eq((n["options"] as Array).size(), 1, "узел без ответов — кнопка «дальше»")
	assert_eq((n["effects"] as Array).size(), 1, "do на уровне узла")


func test_mood_tag_sets_portrait_expression() -> void:
	var line: Dictionary = (Dialogues.dialogues["sivy"]["nodes"]["angry"]["lines"] as Array)[0]
	assert_eq(line["mood"], "angry")
	assert_eq(line["text"], "Пусть только сунется…")
	assert_not_null(Portraits.texture("sivy", "angry"))
	assert_not_null(Portraits.texture("sivy", "no_such_face"), "нет выражения — берём calm")
	assert_null(Portraits.texture("patrol_1", "calm"), "нет портрета — буква-заглушка")


func test_gift_memory_keeps_heard_lines_grey_after_new_game() -> void:
	World.submit("talk:yon")
	World.step()
	assert_false(Dialogues.fresh_keys.is_empty(), "в первый раз реплики свежие")
	var keys: Array = Dialogues.fresh_keys.keys()
	# Новая игра: голова пустая, файл памяти дара остаётся.
	Outcomes.reset(TestKit.GIFT_PATH)
	LoopManager.new_game(777)
	_stand_by_yon()
	assert_true(Head.heard.is_empty())
	World.submit("talk:yon")
	World.step()
	assert_true(Dialogues.is_open())
	for k: Variant in keys:
		assert_false(Dialogues.fresh_keys.has(k), "слышал в прошлом прохождении — серая: %s" % k)
	assert_true(Outcomes.gift_heard(str(keys[0])))
