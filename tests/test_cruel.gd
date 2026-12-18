extends GutTest
## Жестокие реплики (раздел 8): #cruel виден с «кошмаров», #cruel_of «на грани» встаёт на место мягкого
## ответа; цена — собеседник зол и hurt = 1 до конца жизни, близость с ним до конца арки не лечит,
## поступок и мысль Ноя; колдовство не растёт. Заглушки — разговор со Щукой (data/arc1).

const WHO: String = "shchuka"
const DLG: String = "shchuka"
const CRUEL: String = "shchuka_cruel"
const SOFT: String = "shchuka_bye"
const TAKES_OVER: String = "shchuka_bye_cruel"


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	RunState.simulating = false


func _ids() -> Array[String]:
	var out: Array[String] = []
	for o: Dictionary in Dialogues.options():
		out.append(str(o["id"]))
	return out


func _stage(id: String) -> void:
	Head.stress = 0
	for st: Variant in Development.stages:
		if str((st as Dictionary)["id"]) == id:
			Head.stress = int((st as Dictionary)["from"])
	assert_eq(str((Development.stages[Growth.stage_index()] as Dictionary)["id"]), id)


func _open() -> void:
	WorldState.dialogue = {"id": DLG, "node": str(Dialogues.dialogues[DLG]["start"]), "back": "", "fact": "", "option": ""}


func _cruel() -> Dictionary:
	return ArcData.stress_data()["cruel"]


func test_data_loads_clean() -> void:
	var mine: Array[String] = []
	for e: String in World.data_errors:
		if e.contains("cruel") or e.contains("shchuka.dialogue"):
			mine.append(e)
	assert_eq(mine, [] as Array[String], "жестокие реплики заглушек грузятся без ошибок")


func test_not_visible_before_nightmares() -> void:
	_open()
	assert_false(_ids().has(CRUEL), "на «норме» жестокого ответа нет")
	assert_true(_ids().has(SOFT))
	assert_false(_ids().has(TAKES_OVER), "подмена до «грани» не видна")
	_stage("tremor")
	assert_false(_ids().has(CRUEL), "и на «дрожи» нет")
	Dialogues.command("say", CRUEL)
	assert_eq(str(WorldState.dialogue["node"]), "start", "невидимый ответ не выбирается")
	assert_eq(int(WorldState.npc_state(WHO, "hurt")), 0)


func test_visible_from_nightmares_with_own_mark() -> void:
	_stage("nightmares")
	_open()
	assert_true(_ids().has(CRUEL), "с «кошмаров» — есть")
	assert_true(_ids().has(SOFT), "мягкий ответ ещё есть")
	assert_false(_ids().has(TAKES_OVER), "подмена — только «на грани»")
	for o: Dictionary in Dialogues.options():
		if str(o["id"]) == CRUEL:
			assert_true(bool(o["cruel"]), "своя пометка")
			assert_ne(str(o["type"]), "threaten", "это не рычаг «страх»")
	assert_ne(DialogueView.CRUEL_MARK, str(DialogueView.LEVER_NAMES["threaten"]))


func test_edge_takes_over_the_soft_answer() -> void:
	_stage("edge")
	_open()
	var ids: Array[String] = _ids()
	assert_false(ids.has(SOFT), "мягкого варианта нет")
	assert_true(ids.has(TAKES_OVER), "жестокий встал на его место")
	assert_true(ids.has(CRUEL))
	assert_eq(ids.find(TAKES_OVER), ids.find(CRUEL) + 1, "на месте мягкого (после #cruel, как Ничего.)")
	Dialogues.command("say", SOFT)
	assert_true(Dialogues.is_open(), "мягкий ответ «на грани» не выбрать")
	Dialogues.command("say", TAKES_OVER)
	assert_false(Dialogues.is_open())
	assert_eq(int(WorldState.npc_state(WHO, "hurt")), 1, "подмена — тоже жестокий ответ")


func test_price_angry_and_hurt_for_the_life() -> void:
	_stage("nightmares")
	_open()
	var w: int = WorldState.witchcraft
	Dialogues.command("say", CRUEL)
	assert_eq(str(WorldState.dialogue.get("node", "")), "hurt", "узел ответа — из данных")
	assert_eq(str(WorldState.npc_state(WHO, "mood")), "angry", "собеседник зол")
	assert_eq(int(WorldState.npc_state(WHO, "hurt")), 1, "hurt до конца жизни")
	assert_eq(Portraits.expression(WHO, ""), "angry", "лицо на портрете — angry")
	WorldState.set_npc_state(WHO, "mood", "calm")
	assert_eq(Portraits.expression(WHO, ""), "angry", "hurt держит лицо злым, даже если mood успокоили")
	assert_eq(WorldState.witchcraft, w, "колдовство не растёт")
	assert_true(Head.cruel_to.has(WHO), "голова помнит")
	# Смерть: мир откатывается (hurt — нет), голова — помнит.
	TestKit.die()
	assert_eq(int(WorldState.npc_state(WHO, "hurt")), 0, "hurt — только до конца жизни")
	assert_true(Head.cruel_to.has(WHO), "cruel_to переживает смерть")


func test_closeness_closed_until_arc_end() -> void:
	_stage("nightmares")
	Head.stress += 2
	_open()
	Dialogues.command("say", CRUEL)
	var before: int = Head.stress
	assert_eq(Actions.thought("sit_with_shchuka"), str(_cruel()["closeness_thought"]), "мысль на кнопке")
	Growth.closeness(WHO)
	assert_eq(Head.stress, before, "близость с ним не снимает стресс")
	assert_false(Head.relieved.has("closeness:" + WHO), "и отметку не тратит")
	# Сохранение и загрузка помнят.
	var saved: Dictionary = Head.to_dict()
	Head.cruel_to = {}
	Head.from_dict(saved)
	assert_true(Head.cruel_to.has(WHO))
	# Конец арки — сбрасывается.
	Head.archive_arc(0)
	assert_true(Head.cruel_to.is_empty(), "сбрасывается в archive_arc")


func test_deed_and_thought() -> void:
	_stage("nightmares")
	var got: Array = []
	var f: Callable = func(kind: String, text: String) -> void: got.append([kind, text])
	Head.noah_thought.connect(f)
	_open()
	Dialogues.command("say", CRUEL)
	Head.noah_thought.disconnect(f)
	assert_true(Head.deeds.has(str(_cruel()["deed"])), "поступок записан")
	assert_eq(got, [["cruel", str(_cruel()["thought"])]], "мысль Ноя вида cruel")
	assert_eq(Thoughts.rank_of("cruel"), Thoughts.rank_of("relief"), "группа «состояние»")


func test_no_thought_on_the_edge() -> void:
	_stage("edge")
	var got: Array = []
	var f: Callable = func(kind: String, text: String) -> void: got.append([kind, text])
	Head.noah_thought.connect(f)
	_open()
	Dialogues.command("say", TAKES_OVER)
	Head.noah_thought.disconnect(f)
	assert_eq(got, [], "«на грани» — без мысли")
	assert_true(Head.deeds.has(str(_cruel()["deed"])), "поступок — всё равно")


func test_passive_run_writes_nothing_to_head() -> void:
	_stage("nightmares")
	RunState.simulating = true
	_open()
	Dialogues.command("say", CRUEL)
	RunState.simulating = false
	assert_eq(int(WorldState.npc_state(WHO, "hurt")), 1, "мир — как всегда")
	assert_true(Head.cruel_to.is_empty(), "голова не тронута")
	assert_false(Head.deeds.has(str(_cruel()["deed"])))


## Проверки при загрузке: #cruel с #fear; #cruel_of на ответ не из этого узла.
func _compile(text: String) -> Array[String]:
	var errors: Array[String] = []
	var parsed: Dictionary = DialogueScript.parse(text, "t.dialogue", errors)
	Dialogues._compile("t_cruel", parsed, "t.dialogue", errors)
	return errors


func _has(errors: Array[String], part: String) -> bool:
	for e: String in errors:
		if e.contains(part):
			return true
	return false


func test_cruel_with_fear_is_an_error() -> void:
	var errors: Array[String] = _compile("# who: shchuka\n~ start\nЩука: Ну?\n- Злое. [#cruel, #fear] [ID:t_a] => END\n- Ничего. [ID:t_b] => END\n")
	assert_true(_has(errors, "#cruel и #threaten"), str(errors))


func test_cruel_of_missing_id_is_an_error() -> void:
	var errors: Array[String] = _compile("# who: shchuka\n~ start\nЩука: Ну?\n- Злое. [#cruel_of=t_none] [ID:t_c] => END\n- Ничего. [ID:t_d] => END\n~ other\nЩука: А?\n- Там. [ID:t_none] => END\n")
	assert_true(_has(errors, "#cruel_of: в этом узле нет ответа «t_none»"), str(errors))


func test_good_tags_give_no_errors() -> void:
	var errors: Array[String] = _compile("# who: shchuka\n~ start\nЩука: Ну?\n- Злое. [#cruel] [ID:t_e] => END\n- Ничего. [ID:t_f] => END\n- Отстань. [#cruel_of=t_f] [ID:t_g] => END\n")
	assert_eq(errors, [] as Array[String])


func test_stress_json_needs_cruel() -> void:
	var st: Dictionary = ArcData.load_json("stress.json")
	st.erase("cruel")
	ArcData.overlay = {"stress.json": st}
	var errors: Array[String] = World.read_arc()
	assert_true(_has(errors, "нет cruel"), str(errors))
	ArcData.overlay = {}
	ArcData.clear_cache()
	var st2: Dictionary = ArcData.load_json("stress.json")
	(st2["cruel"] as Dictionary)["deed"] = "no_such_deed"
	ArcData.overlay = {"stress.json": st2}
	errors = World.read_arc()
	assert_true(_has(errors, "cruel.deed"), str(errors))
	ArcData.overlay = {}
	ArcData.clear_cache()
	World.read_arc()
