extends GutTest
## Узнанное о людях видно в моменте (Г5 аудита 17.12; #249): тихая мысль Ноя, перо у портрета,
## «Новое» на карточке страницы «Люди». Только показ: мир не меняется.

var _thoughts: Array = []


func before_each() -> void:
	TestKit.reset()
	_thoughts = []
	Head.noah_thought.connect(_on_thought)


func after_each() -> void:
	Head.noah_thought.disconnect(_on_thought)


func _on_thought(kind: String, text: String) -> void:
	_thoughts.append([kind, text])


func _someone() -> Array:
	for who: String in ArcData.npc_codes():
		for tid: String in Faces.traits_of(who):
			if Faces.facet_of(tid) != "" and not StateSchema.DESIGN_FACETS.has(tid):
				return [who, tid]
	return []


func test_seeing_a_trait_is_a_quiet_thought() -> void:
	var p: Array = _someone()
	assert_false(p.is_empty(), "в заглушках у кого-то есть черты")
	Faces.see(p[0], p[1])
	assert_eq(_thoughts.size(), 1)
	assert_eq(_thoughts[0][0], "face")
	var what: String = Faces.label_of(p[0], p[1])
	assert_true(str(_thoughts[0][1]).contains(ArcData.npc_name(p[0])), _thoughts[0][1])
	assert_true(str(_thoughts[0][1]).contains(what.substr(0, 1).to_lower() + what.substr(1)), _thoughts[0][1])


func test_trait_without_facet_is_silent() -> void:
	for who: String in ArcData.npc_codes():
		for tid: String in Faces.traits_of(who):
			if Faces.facet_of(tid) == "":
				Faces.see(who, tid)
				assert_true(_thoughts.is_empty(), tid)
				assert_false(Faces.has_news(), tid)
				return
	pass_test("в заглушках нет черт без грани")


func test_rumor_has_its_own_words_and_seeing_twice_is_silent() -> void:
	var p: Array = _someone()
	Faces.hear(p[0], p[1])
	assert_true(str(_thoughts[0][1]).begins_with("Говорят"), _thoughts[0][1])
	Faces.see(p[0], p[1])
	Faces.see(p[0], p[1])
	assert_eq(_thoughts.size(), 2, "слух, потом увидел; второй раз — молча")


func test_news_until_the_people_page_is_shown() -> void:
	var p: Array = _someone()
	assert_false(Faces.has_news())
	Faces.see(p[0], p[1])
	assert_true(Faces.has_news(), "перо у портрета")
	var found: bool = false
	for card: Dictionary in Faces.cards():
		for f: Dictionary in card["facets"]:
			for it: Dictionary in f["items"]:
				found = found or bool(it["new"])
	assert_true(found, "«Новое» на карточке")
	var page: PeoplePage = PeoplePage.new(ThemeDB.fallback_font)
	add_child_autofree(page)
	page.refresh()
	assert_eq(_marks(page), 1, "показано с пометкой")
	assert_false(Faces.has_news(), "показали — перо гаснет")
	page.refresh()
	assert_eq(_marks(page), 0, "при следующем открытии пометки нет")


## Строки «Новое» на странице, кроме удаляемых (refresh убирает старые через queue_free).
func _marks(page: Node) -> int:
	var n: int = 0
	for c: Node in page.find_children("new", "", true, false):
		var alive: bool = true
		var up: Node = c
		while up != null and up != page:
			alive = alive and not up.is_queued_for_deletion()
			up = up.get_parent()
		if alive:
			n += 1
	return n


func test_shown_survives_save() -> void:
	var p: Array = _someone()
	Faces.see(p[0], p[1])
	Faces.mark_shown()
	var d: Dictionary = JSON.parse_string(JSON.stringify(Head.to_dict()))
	Head.faces_shown = {}
	Head.from_dict(d)
	assert_false(Faces.has_news())


func test_passive_run_learns_nothing_and_says_nothing() -> void:
	var p: Array = _someone()
	RunState.building = true
	Faces.see(p[0], p[1])
	RunState.building = false
	assert_true(_thoughts.is_empty())
	assert_false(Faces.has_news())
