extends GutTest
## Разворот «Память» на заглушках. Сравниваем видимые строки и геометрию, а не пиксели шрифта.

var _window: SubViewport
var _hud: Hud
var _page: MemoryPage


func before_each() -> void:
	TestKit.reset()
	_window = SubViewport.new()
	_window.size = Vector2i(1152, 648)
	add_child_autofree(_window)
	_hud = Hud.new()
	_window.add_child(_hud)
	_page = _hud._journal_memory


func after_each() -> void:
	# Дать удалиться старым строкам после перестроения страницы.
	await get_tree().process_frame
	ArcData.overlay = {}
	ArcData.clear_cache()


func _layout() -> void:
	# Сначала контейнеры задают ширину, затем RichTextLabel пересчитывает переносы.
	for frame: int in range(4):
		await get_tree().process_frame


func _line(id: String) -> RichTextLabel:
	for row: Node in _page.facts.get_children():
		if row is HBoxContainer:
			var line: RichTextLabel = row.get_child(0)
			if line.get_parsed_text().contains(ArcData.fact_text(id)):
				return line
	fail_test("Нет записи " + id)
	return null


func test_notes_use_whole_page_until_first_record() -> void:
	_hud.show_journal_page("Память")
	await _layout()
	assert_false(_page.facts.is_visible_in_tree())
	assert_string_contains(_page.notes.get_parsed_text(), "Зацепки")
	assert_gt(_page.notes.size.x, _page.size.x * 0.8)
	Knowledge.learn("dogs_bark_at_night")
	_hud.refresh()
	await _layout()
	assert_true(_page.facts.is_visible_in_tree())
	assert_lt(_page.notes.get_global_rect().end.x, _page.facts.get_global_rect().position.x)
	assert_string_contains(_line("dogs_bark_at_night").text, "Новое")  # значок с подсказкой «Новое» (#109)


func test_fragment_and_guess_do_not_disclose_missing_words_or_truth() -> void:
	Knowledge.hear_line(Timeline.events["horst_temper_d2"]["lines"][0], 5, 2)
	Knowledge.learn("goblin_tracks_ford")
	Head.facts_at_life_start = Head.facts.size()
	Knowledge.learn("patrol_drinks_at_night")
	Knowledge.learn("sivy_drinks_evenings")
	Knowledge.learn("horst_temper")
	Head.guess_marks["sivy_fears_horst"] = "confirmed"
	var before: String = WorldState.fingerprint()
	var memory: Dictionary = Head.to_dict().duplicate(true)
	_hud.show_journal_page("Память")
	assert_string_contains(_page.notes.get_parsed_text(), "[не разобрал]")
	assert_false(_page.notes.get_parsed_text().contains("Пошёл прочь!"))
	var guess: String = _line("ford_unwatched").get_parsed_text()
	assert_string_contains(guess, "Не проверено")
	assert_string_contains(_line("ford_unwatched").text, "Новое")  # значок с подсказкой (#109)
	assert_false(guess.contains("Подтверждено"))
	assert_false(_line("goblin_tracks_ford").text.contains("Новое"))
	assert_string_contains(_line("patrol_drinks_at_night").text, "Новое")
	assert_string_contains(_line("sivy_fears_horst").get_parsed_text(), "Подтверждено")
	assert_eq(WorldState.fingerprint(), before)
	assert_eq(Head.to_dict(), memory)
	Head.facts_at_life_start = Head.facts.size()
	Head.guess_marks["ford_unwatched"] = "refuted"
	_hud.refresh()
	var checked: RichTextLabel = _line("ford_unwatched")
	assert_string_contains(checked.get_parsed_text(), "Опровергнуто")
	assert_string_contains(checked.text, "[s]")
	assert_false(checked.text.contains("Новое"))
	assert_not_null(_line("goblin_tracks_ford"))
	assert_not_null(_line("patrol_drinks_at_night"))


func test_portrait_needs_known_face_intact_record_and_room() -> void:
	Knowledge.learn("sivy_drinks_evenings")
	_hud.show_journal_page("Память")
	await _layout()
	var row: Node = _line("sivy_drinks_evenings").get_parent()
	assert_false(row.has_node("Portrait"))
	Head.faces["sivy"] = {}
	_hud.refresh()
	await _layout()
	row = _line("sivy_drinks_evenings").get_parent()
	var face: TextureRect = row.get_node("Portrait")
	assert_not_null(face.texture)
	assert_true(face.is_visible_in_tree())
	_window.size = Vector2i(840, 648)
	await _layout()
	assert_false(face.is_visible_in_tree())
	assert_gte(_page.facts.get_global_rect().position.y, _page.notes.get_global_rect().end.y)
	_window.size = Vector2i(1152, 648)
	await _layout()
	assert_true(face.is_visible_in_tree())
	Head.corrupted["sivy_drinks_evenings"] = true
	_hud.refresh()
	assert_false(_page.facts.get_child(1).has_node("Portrait"))
	assert_string_contains(_page.facts.get_child(1).get_child(0).text, "[bgcolor=")


func test_long_record_wraps_and_keeps_scroll_across_tabs() -> void:
	var data: Dictionary = ArcData.load_json("facts.json")
	var id: String = "test_long_entry"
	data["facts"].append({"id": id, "text": "Запись [в скобках] и длинное наблюдение. ".repeat(120)})
	ArcData.overlay["facts.json"] = data
	Head.facts.append(id)
	_hud.show_journal_page("Память")
	await _layout()
	var line: RichTextLabel = _page.facts.get_child(1).get_child(0)
	assert_string_contains(line.get_parsed_text(), "[в скобках]")
	assert_gt(line.size.y, _page.size.y)
	assert_lte(line.get_global_rect().end.x, _page.get_global_rect().end.x)
	_page.scroll_vertical = 160
	var pos: int = _page.scroll_vertical
	assert_gt(pos, 0)
	for tab: String in ["Ной", "Люди", "Управление", "Память"]:
		_hud.show_journal_page(tab)
		await _layout()
		assert_eq((_hud._journal_tabs.get_pressed_button() as Button).text, tab)
	assert_eq(_page.scroll_vertical, pos)
	_hud.toggle_journal()
	assert_false(_hud.journal.visible)
	_hud.toggle_journal()
	assert_eq(_page.scroll_vertical, 0)


func test_missing_art_keeps_full_text_without_placeholder() -> void:
	var people: Dictionary = ArcData.load_json("npcs.json")
	people["sivy"]["portrait"] = "test_missing_portrait"
	ArcData.overlay["npcs.json"] = people
	Head.faces["sivy"] = {}
	Knowledge.learn("sivy_drinks_evenings")
	_hud.show_journal_page("Память")
	await _layout()
	var line: RichTextLabel = _line("sivy_drinks_evenings")
	assert_eq(line.get_parent().get_child_count(), 1)
	assert_almost_eq(line.size.x, _page.facts.size.x, 1.0)
