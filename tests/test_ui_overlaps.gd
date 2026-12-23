extends GutTest
## Наложения интерфейса (#514): реплика над строками, карточка без повторов нижнего ряда, буква в
## рамке портрета, описание карты целиком, один шрифт.

const Marks = preload("res://scenes/interactions/marks.gd")
const Ink = preload("res://scenes/exploration/ink.gd")
const FRAME: Rect2 = Rect2(8, 8, 1136, 500)


func before_each() -> void:
	TestKit.reset()


func _lines(text: String) -> VBoxContainer:
	var block: VBoxContainer = VBoxContainer.new()
	block.position = Vector2(300, 460)
	var row: Label = Label.new()
	row.text = text
	row.custom_minimum_size = Vector2(500, 50)
	block.add_child(row)
	add_child_autofree(block)
	return block


func test_speech_stands_above_the_lines() -> void:
	var block: VBoxContainer = _lines("Запомнил: что-то")
	await wait_process_frames(2)
	var box: Rect2 = Rect2(350, 455, 300, 48)
	var y: float = Wayfinding.above_lines(box, block, FRAME)
	assert_lte(y + box.size.y, block.get_global_rect().position.y, "реплика кончается выше строки")
	assert_eq(Wayfinding.above_lines(Rect2(350, 200, 300, 48), block, FRAME), 200.0, "не мешает — не сдвигается")
	assert_eq(Wayfinding.above_lines(box, null, FRAME), 455.0)
	(block.get_child(0) as Label).text = ""
	assert_eq(Wayfinding.above_lines(box, block, FRAME), 455.0, "строка пуста — место свободно")


func test_card_drops_what_the_row_already_says() -> void:
	var take: Dictionary = {"role": "", "title": "Взять", "detail": "", "ready": true}
	var far: Dictionary = {"role": "mix", "title": "Подмешать", "detail": "Нужно взять — травы", "ready": false}
	var zone: Dictionary = {"title": "", "rows": [take], "tip": "Взять"}
	var titles: Array[String] = ["Взять"]
	assert_eq(str(Marks.without_row(zone, titles).tip), "", "всё есть на кнопках — карточки нет")
	var thing: Dictionary = {"title": "Бочка · полна", "rows": [take, far], "tip": ""}
	var left: Dictionary = Marks.without_row(thing, titles)
	assert_eq(left.rows, [far], "чего сделать нельзя и почему — остаётся")
	assert_string_contains(str(left.tip), "Бочка · полна")
	assert_eq(thing.rows.size(), 2, "исходное описание не тронуто")
	assert_eq(Marks.without_row(zone, [] as Array[String]), zone)


func test_letter_stays_inside_the_portrait_frame() -> void:
	var page: PeoplePage = PeoplePage.new(Ink.font())
	page.size = Vector2(900, 500)
	add_child_autofree(page)
	var row: Control = page._card({"subject": "x", "name": "Дозорный", "portrait": "no_such_portrait", "facets": []})
	page._box.add_child(row)
	await wait_process_frames(3)
	var letter: Label = row.find_child("stub", true, false) as Label
	assert_not_null(letter)
	var frame: Rect2 = (letter.get_parent() as Control).get_global_rect()
	assert_true(frame.encloses(letter.get_global_rect()), "буква не выходит на текст")
	assert_eq(frame.size, Vector2(96, 120))


func test_skill_text_is_shown_whole() -> void:
	var row: SkillCards = SkillCards.new()
	row.setup(Ink.font(), func(_s: String, _d: bool, _c: bool, _w: float) -> Control: return Control.new())
	add_child_autofree(row)
	var ids: Array = Development.skills.keys()
	ids.sort()
	var deal: Array[Dictionary] = []
	for id: Variant in ids:
		deal.append({"skill": str(id), "closed": false, "blot": false})
	row.start_deal(deal.size())
	row.reveal(deal, deal.size())
	await wait_process_frames(4)
	for i: int in range(deal.size()):
		var column: SkillCards.Column = row.get_child(i) as SkillCards.Column
		assert_gte(column.description.size.y + 0.5, minf(column._text.get_combined_minimum_size().y, SkillCards.Column.TEXT_HIGH),
				"описание целиком: %s" % deal[i]["skill"])
		assert_lte(column._text.get_combined_minimum_size().y, SkillCards.Column.TEXT_HIGH, "влезает без прокрутки: %s" % deal[i]["skill"])


func test_one_font_and_its_missing_signs() -> void:
	assert_eq(ThemeDB.fallback_font, Ink.font())
	var plain: Label = Label.new()
	add_child_autofree(plain)
	assert_eq(plain.get_theme_font("font"), Ink.font(), "обычная надпись — тем же шрифтом")
	assert_true((Ink.font() as FontFile).allow_system_fallback, "знаки ✦ → ● — из шрифтов системы, как раньше")
	assert_false(Ink.font().fallbacks.is_empty())


func test_wake_words_answer_when() -> void:
	assert_eq(DayTasks.wake_words(Clock.time_to_step(2, 9, 0)), "утром второго дня")
	assert_eq(DayTasks.moment_words(Clock.time_to_step(2, 9, 0)), "утро второго дня")
