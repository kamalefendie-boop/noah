extends GutTest
## Аудит Fable 14 декабря, находки В6 и В8 (#113).
## В6: путь, оставивший разговор открытым, кончается ошибкой, а не зависанием; команды шага — один раз.
## В8: разговор не пишет в голову в шаге смерти — мир откатится, игрок реплик не видел.


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	DeathMark.clear()
	WorldState.dialogue = {}


func _path(id: String) -> Dictionary:
	for p: Dictionary in Paths.load_all():
		if str(p["id"]) == id:
			return p.duplicate(true)
	return {}


func test_open_dialogue_stalls_the_path_with_an_error() -> void:
	var p: Dictionary = _path("ambush_warn_rp1")
	assert_false(p.is_empty(), "нужен путь с разговором")
	var kept: Array = []
	for c: Variant in p["commands"]:
		kept.append(c)
		if str((c as Array)[2]).begins_with("talk:"):
			break  # разговор открыт, ответов нет — время встаёт
	p["commands"] = kept
	var r: Dictionary = Paths.run(p)
	assert_true(bool(r["stalled"]), "путь застрял")
	assert_push_error("время встало")


func test_full_path_is_fed_once_and_not_stalled() -> void:
	var p: Dictionary = _path("ambush_warn_rp1")
	var r: Dictionary = Paths.run(p)
	assert_false(bool(r["stalled"]))
	assert_eq(r["outcome"], p["outcome"])


func _open_yon() -> void:
	WorldState.dialogue = {"id": "yon", "node": Dialogues.dialogues["yon"]["start"], "back": "", "fact": "", "option": ""}


func test_show_in_death_step_marks_nothing_heard() -> void:
	_open_yon()
	DeathMark.mark("debug")
	var before: Dictionary = Head.heard.duplicate()
	Dialogues._show()
	assert_eq(Head.heard, before, "в шаге смерти реплики не помечаются слышанными")


func test_answer_in_death_step_closes_and_writes_nothing() -> void:
	_open_yon()
	DeathMark.mark("debug")
	var before: Dictionary = Head.heard.duplicate()
	Dialogues._take(Dialogues._find_option("yon_ask_sivy"))
	assert_false(Dialogues.is_open(), "разговор закрыт")
	assert_eq(Head.heard, before, "следующий узел не показан")
