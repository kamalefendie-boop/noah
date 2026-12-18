extends GutTest
## Остаток ревью UX 17.12 (#337): служебная строка, предсказание у кнопки, свой знак зацепки, связь
## «Памяти» и «Людей», копилка словами, не больше двух меток в разговоре, вкладка «Настройки». Только показ.

var _window: SubViewport
var _hud: Hud


func before_each() -> void:
	TestKit.reset()
	_window = SubViewport.new()
	_window.size = Vector2i(1152, 648)
	add_child_autofree(_window)
	_hud = Hud.new()
	_window.add_child(_hud)


func after_each() -> void:
	await get_tree().process_frame
	ArcData.overlay = {}
	ArcData.clear_cache()


func _frames(n: int = 3) -> void:
	for i: int in range(n):
		await get_tree().process_frame


## Зацепка «почему пьёт» связана с человеком (leads.json → who).
func _lead_about(who: String) -> void:
	var data: Dictionary = (ArcData.load_json("leads.json") as Dictionary).duplicate(true)
	for l: Dictionary in data["leads"]:
		if l["id"] == "why_sivy_drinks":
			l["who"] = who
	ArcData.overlay["leads.json"] = data
	ArcData.clear_cache()
	var errors: Array[String] = []
	Knowledge.load_arc(errors)
	assert_eq(errors, [] as Array[String])


func test_service_line_replaces_without_queue() -> void:
	var line: MessageLine = MessageLine.new()
	line.replace_only = true
	add_child_autofree(line)
	line.push("Ходьба на WASD: вкл")
	line.push("Ходьба на WASD: выкл")
	assert_eq(line.text, "Ходьба на WASD: выкл")
	assert_eq(line.waiting(), [] as Array[String])
	var queued: MessageLine = MessageLine.new()
	add_child_autofree(queued)
	queued.push("раз")
	queued.push("два")
	assert_eq(queued.text, "раз", "строка Ноя по-прежнему ждёт очереди")


func test_prediction_shows_at_once_above_the_button() -> void:
	WorldState.give_item(Actions.STONE_ITEM)
	_hud._refresh_buttons()
	await _frames()
	var stone: Button = null
	for b: Node in _hud.buttons_box.get_children():
		if (b as Button).text.contains("Бросить камень"):
			stone = b
	assert_not_null(stone)
	if stone == null:
		return
	assert_eq(stone.tooltip_text, "", "не стандартная подсказка Godot")
	stone.mouse_entered.emit()
	assert_true(_hud.hover_line.visible)
	assert_string_contains(_hud.hover_line.text, "летит, куда смотрю")
	await _frames()
	assert_false(_hud.hover_line.get_global_rect().intersects(stone.get_global_rect()), "рядом с кнопкой, не поверх")
	stone.mouse_exited.emit()
	assert_false(_hud.hover_line.visible)


func test_lead_mark_is_its_own() -> void:
	assert_ne(Hud.LEAD_MARK, "✦", "«✦» — только «слово действует»")
	_hud.show_journal_page("Память")
	await _frames()
	assert_string_contains(_hud._journal_memory.notes.get_parsed_text(), Hud.LEAD_MARK + " Зацепки")


func test_lead_who_is_checked() -> void:
	var data: Dictionary = (ArcData.load_json("leads.json") as Dictionary).duplicate(true)
	(data["leads"][0] as Dictionary)["who"] = "nobody_here"
	(data["leads"][0] as Dictionary)["place"] = "nowhere_here"
	ArcData.overlay["leads.json"] = data
	ArcData.clear_cache()
	var errors: Array[String] = []
	Knowledge.load_arc(errors)
	assert_eq(errors.size(), 2)
	assert_string_contains(errors[0], "nobody_here")
	assert_string_contains(errors[1], "nowhere_here")


func test_people_card_shows_routine_and_leads_and_memory_links_to_it() -> void:
	_lead_about("sivy")
	Head.faces["sivy"] = {}
	Knowledge.learn("sivy_drinks_evenings")  # распорядок Сивого; он же открывает зацепку
	assert_true(Knowledge.is_lead_open("why_sivy_drinks"))
	assert_eq(PeoplePage.routine_lines("sivy"), [ArcData.fact_text("sivy_drinks_evenings")] as Array[String])
	assert_eq(PeoplePage.lead_lines("sivy").size(), 1)
	_hud.show_journal_page("Люди")
	await _frames()
	var card: Node = _hud.people_page.find_child("card_sivy", true, false)
	assert_not_null(card)
	if card != null:
		assert_not_null(card.find_child("notes_routine", true, false))
		assert_not_null(card.find_child("notes_leads", true, false))
	_hud.show_journal_page("Память")
	await _frames()
	var page: MemoryPage = _hud._journal_memory
	var link: String = MemoryPage.PERSON_LINK + "sivy"
	assert_string_contains(page.notes.text, "[url=%s]" % link, "зацепка о нём — ссылкой")
	var linked: bool = false
	for row: Node in page.facts.get_children():
		if row is HBoxContainer and (row.get_child(0) as RichTextLabel).text.contains("[url=%s]" % link):
			linked = true
			(row.get_child(0) as RichTextLabel).meta_clicked.emit(link)
	assert_true(linked, "имя в записи распорядка — ссылкой")
	assert_true(_hud.people_page.visible, "щелчок открыл «Людей»")
	assert_eq(_hud.people_page.revealed, "sivy")


func test_blotted_record_gives_no_link() -> void:
	Head.faces["sivy"] = {}
	Knowledge.learn("sivy_drinks_evenings")
	Head.corrupted["sivy_drinks_evenings"] = true
	_hud.show_journal_page("Память")
	await _frames()
	for row: Node in _hud._journal_memory.facts.get_children():
		if row is HBoxContainer:
			assert_false((row.get_child(0) as RichTextLabel).text.contains(MemoryPage.PERSON_LINK))
	assert_eq(PeoplePage.routine_lines("sivy"), [] as Array[String], "испорченное — не на карточке")


func test_bank_in_words_follows_the_cap() -> void:
	Head.skill_points = 2
	Head.arc_points = 3
	var words: String = NoahPage.bank_words()
	assert_string_contains(words, LifeWords.bank_marks(2))
	assert_string_contains(words, "бой с тем, с кем ещё не дрался")
	assert_string_contains(words, "ещё %d" % (Growth.points_cap() - 3))
	Head.skill_points = 0
	Head.arc_points = Growth.points_cap()
	assert_string_contains(NoahPage.bank_words(), "пуста")
	assert_string_contains(NoahPage.bank_words(), "больше не соберу")
	_hud.show_journal_page("Ной")
	await _frames()
	assert_not_null(_hud.noah_page.find_child("bank", true, false))


func test_reply_shows_two_marks_and_last_time_apart() -> void:
	var panel: DialogueView.DialoguePanel = _hud.dialogue.body
	panel.replace_options([])
	var option: Dictionary = {"text": "Ответ", "heard": true, "risky": true, "prev": "поверил"}
	panel.add_reply(0, option, [DialogueView.CRUEL_MARK, DialogueView.LEVER_NAMES["leverage"]], func() -> void: pass)
	var b: Button = _hud.dialogue_options.get_child(0)
	var caption: Label = b.get_child(0)
	assert_eq(caption.text.split("  ·  ").size(), 2, "не больше двух меток")
	assert_true(caption.text.begins_with("РИСКОВАННО"))
	assert_false(caption.text.contains("УЖЕ СЛЫШАЛ"), "«уже слышал» — цветом")
	assert_eq(b.text, "Ответ", "«в прошлый раз» — не в тексте ответа")
	var last: bool = false
	for l: Node in b.get_children():
		if l is Label and (l as Label).text.begins_with("в прошлый раз: поверил"):
			last = true
	assert_true(last)
	for mark: String in ["РИСКОВАННО", "УЖЕ СЛЫШАЛ", "поверил"]:
		assert_string_contains(b.accessibility_name, mark)


func test_settings_tab_is_named_settings() -> void:
	var names: Array[String] = []
	for tab: BaseButton in _hud._journal_tabs.get_buttons():
		names.append((tab as Button).text)
	assert_true(names.has("Настройки"))
	assert_false(names.has("Управление"))
	_hud.show_journal_page(Hud.SETTINGS_TAB)
	assert_true(_hud.pause_page.visible)
