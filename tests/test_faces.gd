extends GutTest
## Лица, шаг 1 (#124): черты по граням, проявление открывает грань, слух — половина, распорядок,
## безымянные по зерну прохождения, условия knows: и heard:.


func before_each() -> void:
	TestKit.reset()


func _cond(text: String) -> bool:
	var errors: Array[String] = []
	var c: Array[Dictionary] = Rules.compile_conditions([text], "тест", errors)
	assert_eq(errors, [] as Array[String])
	return Rules.check(c)


func _stand_by_noah(who: String) -> void:
	var cell: Vector2i = WorldState.noah_cell()
	WorldState.npcs[who]["x"] = cell.x
	WorldState.npcs[who]["y"] = cell.y


func test_data_has_no_errors() -> void:
	assert_eq(World.data_errors, [] as Array[String])


func test_manifestation_seen_opens_facet() -> void:
	assert_false(_cond("knows:sivy.weakness"))
	(WorldState.npcs["sivy"]["states"] as Dictionary)["drunk"] = 1
	WorldState.npcs["sivy"]["x"] = 0  # не на виду — не узнал
	WorldState.npcs["sivy"]["y"] = 0
	World.step()
	assert_eq(Faces.level("sivy", "drinks"), 0)
	_stand_by_noah("sivy")
	(WorldState.npcs["sivy"]["states"] as Dictionary)["drunk"] = 1
	var news: int = Head.news
	Faces.on_step()
	assert_eq(Faces.level("sivy", "drinks"), Faces.SEEN)
	assert_true(_cond("knows:sivy.weakness"), "грань открыта")
	assert_true(_cond("knows:sivy.drinks"), "и сама черта")
	assert_true(_cond("knows:sivy.threat"), "рядом с Ноем видно и оружие (своё проявление в данных)")
	assert_false(_cond("knows:sivy.anger"))
	assert_gt(Head.news, news, "узнанная черта — новое")


func test_rumor_is_half() -> void:
	Rules.apply(Rules.compile_effects(["rumor:sivy.armed"], "тест", [] as Array[String]))
	assert_eq(Faces.level("sivy", "armed"), Faces.HEARD)
	assert_true(_cond("heard:sivy.threat"))
	assert_false(_cond("knows:sivy.threat"), "слух — только половина")
	Faces.see("sivy", "armed")
	Faces.hear("sivy", "armed")
	assert_eq(Faces.level("sivy", "armed"), Faces.SEEN, "слух не понижает увиденное")


func test_overheard_line_with_trait_is_rumor() -> void:
	Knowledge.hear_line({"id": "t_line", "text": "Сивый опять в стельку.", "fact": "", "trait": "sivy.drinks"}, 0, 3)
	assert_eq(Faces.level("sivy", "drinks"), Faces.HEARD)


func test_routine_after_three_places() -> void:
	Faces._note_routine("yon", 0)
	Faces._note_routine("yon", 0)
	Faces._note_routine("yon", 2)
	assert_false(_cond("knows:yon.routine"))
	Faces._note_routine("yon", 5)
	assert_true(_cond("knows:yon.routine"))


func test_nameless_traits_by_playthrough_seed() -> void:
	var a: Array[String] = Faces.rolled("patrol", 1)
	assert_eq(Faces.rolled("patrol", 1), a, "одно зерно — одни черты")
	assert_between(a.size(), 1, 2)
	for t: String in a:
		assert_true(["drinks", "sound_sleeper"].has(t))
	var differs: bool = false
	for s: int in range(2, 40):
		differs = differs or Faces.rolled("patrol", s) != a
	assert_true(differs, "между прохождениями черты меняются")
	Head.playthrough_seed = 1
	assert_eq(Faces.traits_of("patrol"), a)
	assert_eq(Faces.subject_of("patrol_1"), "patrol", "одна карточка на вид")
	TestKit.die()
	assert_eq(Faces.traits_of("patrol"), a, "во всех жизнях одинаковы")


func test_bad_refs_are_data_errors() -> void:
	var errors: Array[String] = []
	Rules.compile_effects(["rumor:yon.drinks"], "тест", errors)
	assert_eq(errors.size(), 1, "у Йона нет такой черты")
	errors.clear()
	Rules.compile_conditions(["knows:nobody.weakness"], "тест", errors)
	assert_eq(errors.size(), 1)
	errors.clear()
	Faces._compile("yon", "fears_boss", {}, ArcData.traits_catalog()["traits"], errors)
	assert_eq(errors.size(), 1, "черта без проявления — ошибка")
	errors.clear()
	Faces._compile("yon", "fears_dark", {}, ArcData.traits_catalog()["traits"], errors)
	assert_eq(errors.size(), 0, "черта, что показывает себя в деле (Faces.SELF_SHOWING), — можно без shows")


func test_faces_saved_and_reset_with_arc() -> void:
	Faces.see("sivy", "drinks")
	Faces._note_routine("yon", 1)
	assert_true(LoopManager.save())
	Head.reset()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_eq(Faces.level("sivy", "drinks"), Faces.SEEN)
	assert_eq(Head.routine_seen["yon"], [1])
	Head.archive_arc(0)
	assert_true(Head.faces.is_empty())


func _texts(n: Node) -> Array[String]:
	var out: Array[String] = []
	for l: Node in n.find_children("*", "Label", true, false):
		out.append((l as Label).text)
	return out


func test_people_page_shows_facets_and_empty_cells() -> void:
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	hud.show_journal_page("Люди")
	assert_true(hud.people_page.visible)
	assert_true(_texts(hud.people_page).has("Пока никого не знаю. Присмотрюсь к людям и запомню, кто чем занят."))
	Faces.see("sivy", "drinks")
	Faces.hear("sivy", "armed")
	Head.playthrough_seed = 1
	Head.faces["patrol"] = {}
	hud.show_journal_page("Люди")
	var card: Node = hud.people_page.find_child("card_sivy", true, false)
	assert_not_null(card)
	var texts: Array[String] = []
	for s: String in _texts(card):
		texts.append(s.trim_prefix(PeoplePage.NEW_MARK))  # узнанное впервые помечено «Новое» (#249)
	assert_true(texts.has("Пьёт"))
	assert_true(texts.has("Вооружён" + PeoplePage.HEARD_MARK), "слух — с пометкой")
	assert_true(texts.has(PeoplePage.EMPTY), "неузнанная грань — пустая клетка")
	assert_false(texts.has("Бережёт: Агнес"), "неузнанная черта не выдаётся")
	var patrol: Node = hud.people_page.find_child("card_patrol", true, false)
	assert_not_null(patrol, "безымянные — одна карточка на вид")
	assert_false(_texts(patrol).has("Кого бережёт"))
	assert_false(hud.people_page.find_child("card_yon", true, false) != null, "не встречал — карточки нет")


func test_meeting_someone_makes_an_empty_card() -> void:
	_stand_by_noah("yon")
	Faces.on_step()
	assert_true(Head.faces.has("yon"))
	var subjects: Array = Faces.cards().map(func(c: Dictionary) -> String: return str(c["subject"]))
	assert_true(subjects.has("yon"))
