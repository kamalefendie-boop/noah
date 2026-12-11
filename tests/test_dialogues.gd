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
	if not World.is_walkable(WorldState.noah_cell()):
		WorldState.noah_x = yon.x - 1
	var no_entries: Array[Dictionary] = []
	Schedules.entries["yon"] = no_entries


func _ids(list: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for o: Dictionary in list:
		out.append(str(o["id"]))
	return out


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
	World.submit("say:yon_ask_dogs")
	World.step()
	assert_eq(WorldState.dialogue["node"], Dialogues.HOW, "«Откуда знаешь?»")
	World.submit("say:how.silent")
	World.step()
	assert_eq(WorldState.witchcraft, 1, "промолчал — колдовство")
	assert_false(Dialogues.is_open())


func test_lie_with_source_can_be_exposed() -> void:
	Knowledge.learn("dogs_bark_at_night")
	TestKit.die()
	TestKit.wait_unfrozen()
	_stand_by_yon()
	World.submit("talk:yon")
	World.step()
	World.submit("say:yon_ask_dogs")
	World.step()
	World.submit("say:how.lie.shchuka")
	World.step()
	assert_eq(WorldState.witchcraft, 0, "удачная ложь не трогает счётчик")
	assert_eq(WorldState.dialogue["node"], "dogs", "разговор пошёл дальше")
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
	assert_eq(WorldState.witchcraft, 1, "Йон поговорил со Щукой — ложь вскрылась")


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
	assert_not_null(Hud.portrait_texture("sivy", "angry"))
	assert_not_null(Hud.portrait_texture("sivy", "no_such_face"), "нет выражения — берём calm")
	assert_null(Hud.portrait_texture("patrol_1", "calm"), "нет портрета — буква-заглушка")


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
