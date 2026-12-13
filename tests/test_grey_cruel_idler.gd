extends GutTest
## Наполнение арки игры (data/arcs.json; серая арка — её содержание автору не пересказывать):
## жестокие реплики (раздел 8) и «бездельника гоняют» (раздел 5). Проверяется наполнение, а не система:
## система — test_cruel и test_errands_actions на заглушках.


func before_each() -> void:
	TestKit.reset(12345, true)


func after_each() -> void:
	Development.simulating = false
	TestKit.reset()


func _stage(id: String) -> void:
	Head.stress = 0
	for st: Variant in Development.stages:
		if str((st as Dictionary)["id"]) == id:
			Head.stress = int((st as Dictionary)["from"])
	assert_eq(str((Development.stages[Development.stage_index()] as Dictionary)["id"]), id)


func _open(dlg: String, node: String = "") -> void:
	var at: String = node if node != "" else str(Dialogues.dialogues[dlg]["start"])
	WorldState.dialogue = {"id": dlg, "node": at, "back": "", "fact": "", "option": ""}


func _ids() -> Array[String]:
	var out: Array[String] = []
	for o: Dictionary in Dialogues.options():
		out.append(str(o["id"]))
	return out


## Все жестокие ответы арки: [{dlg, node, od}].
func _cruel_options() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dlgs: Array = Dialogues.dialogues.keys()
	dlgs.sort()
	for d: Variant in dlgs:
		var nodes: Dictionary = Dialogues.dialogues[d]["nodes"]
		for n: Variant in nodes:
			for o: Variant in (nodes[n] as Dictionary).get("options", []):
				var od: Dictionary = o
				if bool(od.get("cruel", false)):
					out.append({"dlg": str(d), "node": str(n), "od": od})
	return out


func test_arc_has_all_three_kinds_of_cruel_answers() -> void:
	var plain: int = 0
	var both: int = 0
	var only_of: int = 0
	for c: Dictionary in _cruel_options():
		var od: Dictionary = c["od"]
		var of: bool = str(od.get("cruel_of", "")) != ""
		var tag: bool = bool(od.get("cruel_tag", false))
		if tag and of:
			both += 1
		elif of:
			only_of += 1
		else:
			plain += 1
	assert_gt(plain, 0, "есть ответ только с #cruel")
	assert_gt(both, 0, "есть ответ с #cruel и #cruel_of — автор проверяет его на отыгрыше")
	assert_gt(only_of, 0, "есть ответ только с #cruel_of — автор проверяет его на отыгрыше")


## «На грани» подмена не запирает игрока: в узле с подменой остаётся ответ без условия,
## не жестокий и не тот, который подменили.
func test_takeover_never_leaves_only_cruel_answers() -> void:
	for c: Dictionary in _cruel_options():
		var soft: String = str((c["od"] as Dictionary).get("cruel_of", ""))
		if soft == "":
			continue
		var free: int = 0
		for o: Variant in (Dialogues.dialogues[c["dlg"]]["nodes"][c["node"]] as Dictionary)["options"]:
			var od: Dictionary = o
			if not bool(od.get("cruel", false)) and str(od["id"]) != soft and (od["if"] as Array).is_empty():
				free += 1
		assert_gt(free, 0, "%s ~ %s: «на грани» остаётся выход без жестокости" % [c["dlg"], c["node"]])


## Каждый жестокий ответ что-то стоит и что-то делает сам по данным: ведёт в свой узел.
func test_every_cruel_answer_leads_to_its_own_node() -> void:
	for c: Dictionary in _cruel_options():
		var od: Dictionary = c["od"]
		var next: String = str(od.get("next", "end"))
		assert_ne(next, "end", "%s: у жестокого ответа есть узел-ответ" % od["id"])
		assert_true((Dialogues.dialogues[c["dlg"]]["nodes"] as Dictionary).has(next), "%s: узел %s есть" % [od["id"], next])


## Ответ с обоими тегами: до «кошмаров» не виден, с «кошмаров» — рядом с мягким, «на грани» — вместо него.
## Ответ только с #cruel_of: до «грани» не виден вовсе, «на грани» — вместо мягкого.
func test_stages_show_and_replace_as_the_rule_says() -> void:
	for c: Dictionary in _cruel_options():
		var od: Dictionary = c["od"]
		var soft: String = str(od.get("cruel_of", ""))
		if soft == "":
			continue
		var id: String = str(od["id"])
		var tag: bool = bool(od.get("cruel_tag", false))
		_stage("tremor")
		_open(c["dlg"], c["node"])
		assert_false(_ids().has(id), "%s: до «кошмаров» не виден" % id)
		assert_true(_ids().has(soft), "%s: мягкий на месте" % id)
		_stage("nightmares")
		_open(c["dlg"], c["node"])
		assert_eq(_ids().has(id), tag, "%s: с «кошмаров» виден только с тегом #cruel" % id)
		assert_true(_ids().has(soft), "%s: мягкий ещё есть" % id)
		_stage("edge")
		_open(c["dlg"], c["node"])
		assert_true(_ids().has(id), "%s: «на грани» виден" % id)
		assert_false(_ids().has(soft), "%s: мягкого «на грани» нет" % id)
		assert_gt(_ids().size(), 1, "%s: «на грани» есть и другой ответ" % id)


## Цена платится на данных арки: обиженный зол, голова помнит, поступок записан; после этого
## жестокий ответ и то, что вело к нему, в этой жизни больше не предлагаются.
func test_price_is_paid_and_the_answer_does_not_repeat() -> void:
	for c: Dictionary in _cruel_options():
		TestKit.reset(12345, true)
		var od: Dictionary = c["od"]
		var id: String = str(od["id"])
		var who: String = str(Dialogues.dialogues[c["dlg"]]["who"])
		for cond: Variant in od["if"]:
			var cd: Dictionary = cond
			if str(cd.get("k", "")) == "fact" and not bool(cd.get("neg", false)):
				Knowledge.learn(str(cd.get("name", "")))
		_stage("edge")
		_open(c["dlg"], c["node"])
		assert_true(_ids().has(id), "%s: «на грани» доступен" % id)
		Dialogues.command("say", id)
		assert_eq(int(WorldState.npc_state(who, "hurt")), 1, "%s: hurt" % id)
		assert_eq(str(WorldState.npc_state(who, "mood")), "angry", "%s: зол" % id)
		assert_true(Head.cruel_to.has(who), "%s: голова помнит" % id)
		assert_true(Head.deeds.has(str(Dialogues.cruel_data()["deed"])), "%s: поступок записан" % id)
		# Дочитать узел-ответ до конца разговора.
		var guard: int = 0
		while Dialogues.is_open() and guard < 8:
			var ids: Array[String] = _ids()
			Dialogues.command("say", ids[ids.size() - 1])
			guard += 1
		assert_false(Dialogues.is_open(), "%s: разговор кончается" % id)
		_open(c["dlg"])
		assert_false(_ids().is_empty(), "%s: с обиженным можно заговорить и уйти" % id)
		for o: Dictionary in Dialogues.options():
			assert_false(bool(o["cruel"]), "%s: второй раз за жизнь жестокого в начале разговора нет" % id)


func test_someone_shoos_the_idler() -> void:
	assert_gt(Errands.idler_lines.size(), 0, "в арке игры есть кому гонять бездельника")
	for code: Variant in Errands.idler_lines:
		assert_true(ArcData.npcs().has(str(code)))
		assert_ne(str(Errands.idler_lines[code]).strip_edges(), "")


## Жестокий ответ, который ломает чужой замысел, — отдельная дорога к тихому исходу: дальше Ной
## ничего не делает, арка кончается без катастрофы, а в итоге есть строка про эти слова.
func test_words_alone_can_end_the_arc_quietly() -> void:
	TestKit.start_at("rp3")
	Knowledge.learn("agnes_stash")
	_stage("nightmares")
	_open("agnes", "stash")
	assert_true(_ids().has("g_agnes_crush"))
	Dialogues.command("say", "g_agnes_crush")
	Dialogues.command("say", "agnes.crushed.next")
	assert_false(Dialogues.is_open())
	assert_true(bool(WorldState.flags.get("agnes_plan_broken", false)))
	var guard: int = 0
	while WorldState.arc_outcome == "" and Head.deaths.is_empty() and guard < 40:
		TestKit.steps(Clock.STEPS_PER_DAY / 10)
		guard += 1
	assert_eq(Head.deaths.size(), 0, "без катастрофы")
	assert_eq(WorldState.arc_outcome, "night_passed")
	var texts: String = JSON.stringify(Outcomes.compose(WorldState.arc_outcome))
	assert_true(texts.contains("хватило нескольких слов"), "строка итога про слова")
	assert_false(texts.contains("так и не узнала"), "строка про неизвестного — не к этому случаю")
