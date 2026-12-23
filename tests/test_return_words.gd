extends GutTest
## Неполная фраза сохраняется, но сама по себе не меняет цену смерти.
const LINE: Dictionary = {"id": "return_words_test", "text": "раз|два|три|четыре|пять", "fact": ""}


func before_each() -> void:
	TestKit.reset()
	Thoughts.clear()
	Timeline.line_text[LINE.id] = LINE.text


func after_each() -> void:
	Timeline.line_text.erase(LINE.id)
	Clock.running = false
	LoopManager.booted = false
	Hud.debug = false
	Thoughts.clear()


func _camp() -> Node3D:
	assert_true(LoopManager.save())
	var camp: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(camp)
	Timeline.line_text[LINE.id] = LINE.text
	return camp


## point — бывшее «очко за смерть»: с копилки (#120) смерть очков не даёт, параметр остался для таблицы.
func _die(fresh: bool, stale: bool, _point: bool, cause: String = "debug") -> void:
	var stress: int = Head.stress
	var points: int = Head.skill_points
	TestKit.die(cause)
	var death: Dictionary = Head.last_death()
	assert_eq([death.fresh, death.stale, death.point], [fresh, stale, false])
	assert_eq(Head.stress - stress, 2 if stale or cause == "debug_heavy" else 1)
	assert_eq(Head.skill_points, points, "смерть очков не даёт")
	var before: Dictionary = Head.to_dict()
	var summary: String = LifeWords.return_summary(death)
	if summary != "":
		assert_string_contains(LifeWords.return_mark(), summary)
		assert_string_contains(LifeWords.death_line(death), summary)
	assert_eq(summary.contains("вдвойне тяжело"), stale or cause == "debug_heavy", "цена сказана, только когда она двойная")
	assert_false(summary.contains("стресс") or summary.contains("цена"), "без слов отчёта")
	assert_eq(Head.to_dict(), before)


func test_five_lives_only_completion_counts() -> void:
	for i: int in range(5):
		assert_false(Head.saw_new_this_life())
		Knowledge.hear_line(LINE, 10, 2)
		Knowledge.hear_line(LINE, 10, 2)
		assert_eq((Head.fragments[LINE.id] as Array).size(), i + 1)
		assert_eq(Head.saw_new_this_life(), i == 4)
		_die(i == 4, i > 0 and i < 4, i == 4)
		assert_eq(LifeWords.return_mark().contains("обрывок"), i < 4)
		assert_false(LifeWords.return_mark().contains("ничего нового"))
	assert_string_contains(LifeWords.return_mark(), "узнал новое")
	assert_false(LifeWords.death_line(Head.deaths[1]).contains("обрывок"))
	assert_true(Knowledge.unfinished_lines().is_empty())


func test_empty_then_fragment_without_cards_then_old_fragment() -> void:
	var camp: Node3D = _camp()
	var hud: Hud = camp.get("_hud")
	_die(false, false, false)
	assert_false(LifeWords.return_mark().contains("обрывок"))
	Knowledge.hear_line(LINE, 10, 2)
	hud._refresh_journal()
	assert_string_contains(hud.journal_text.text, "запомнил обрывок")
	assert_string_contains(hud.journal_text.text, "нужна вся фраза")
	_die(false, true, false)
	assert_true(Head.skill_deal.is_empty())
	var splash: Tween = camp.get("_splash")
	splash.custom_step(2.0)
	camp._process(0.1)
	var thought: Label = camp.get("_thought")
	assert_true(thought.visible)
	assert_string_contains(thought.text, "Запомнил обрывок")
	assert_string_contains(thought.text, "но опять так же — вдвойне тяжело")
	hud._refresh_journal()
	assert_false(hud.journal_text.text.get_slice("\n", 0).contains("обрывок"))
	_die(false, true, false)
	assert_false(LifeWords.return_mark().contains("обрывок"))
	assert_false(hud.return_line.contains("обрывок"))


func test_independent_discovery_with_cards_load_and_paid_cause() -> void:
	var camp: Node3D = _camp()
	var hud: Hud = camp.get("_hud")
	Knowledge.hear_line(LINE, 10, 2)
	Head.note_new()
	hud._refresh_journal()
	assert_string_contains(hud.journal_text.text, "запомнил обрывок и узнал новое")
	Head.skill_points = 1  # очко копилки (#120) — карты на смерти
	_die(true, false, true)
	assert_gt(Head.skill_deal.size(), 0)
	var words: String = hud.return_line
	assert_string_contains(words, "Узнал новое.")
	assert_string_contains(words, "\nУмер ")
	assert_string_contains(words, "Проснулся ")
	var save: Dictionary = LoopManager.save_data()
	assert_true(LoopManager.load_save_data(save))
	hud._refresh_skills()
	assert_true(hud.skill_panel.visible)
	assert_eq((hud.skill_box.get_child(0) as Label).text, words)
	Knowledge.hear_line(LINE, 10, 2)
	assert_false(LifeWords.return_mark().contains("обрывок"), "отметка уже относится к этой жизни")
	Head.note_new()
	_die(true, false, false)
	assert_string_contains(hud.return_line, "Узнал новое.")


func test_completed_up_close_and_missing_old_stamp() -> void:
	Knowledge.hear_line(LINE, 10, 2)
	Head.fragment_lives.clear()
	_die(false, false, false)
	assert_false(LifeWords.return_mark().contains("обрывок"))
	assert_false(LifeWords.return_mark().contains("ничего нового"))
	Knowledge.hear_line(LINE, 10, 2)
	Knowledge.hear_line(LINE, 1, 2)
	_die(true, false, true, "debug_heavy")
	assert_false(LifeWords.return_mark().contains("обрывок"))
	assert_string_contains(LifeWords.return_mark(), "такое вдвойне тяжело")
