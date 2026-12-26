extends "res://tests/test_tutorial_focus.gd"
## Арка «Срок», проба (#630): игра начинается утром понедельника, и обучение проходится по точке внимания
## до точки ноль — та же проверка, что у серой арки (test_tutorial_focus), на данных «Срока».

const ARC: Dictionary = {"id": "srok", "dir": "res://data/srok/", "title": "Срок (проба)"}


func after_all() -> void:
	ArcData.arcs_override = []
	ArcData.clear_cache()
	TestKit.reset()


func _begin() -> void:
	TestKit.reset()
	ArcData.arcs_override = [ARC.duplicate()]
	ArcData.clear_cache()
	ArcData.use_arc("srok")
	Snapshots.clear()
	World.reset()
	Recorder.reset()
	LoopManager.reset(TestKit.SAVE_PATH)
	assert_eq(World.read_arc(), [] as Array[String])


func test_game_opens_in_the_morning_and_can_skip_to_the_point() -> void:
	_begin()
	LoopManager.new_game(12345)
	assert_true(Prologue.active())
	assert_eq(Clock.format_step(WorldState.step), "д1 09:30")
	LoopManager.new_game(12345, true)
	assert_false(Prologue.active(), "«сразу в лагерь» — с точки ноль")
	assert_eq(WorldState.step, int(ArcData.return_points()[0]["step"]))


## Обучение одно на две арки: бой, уроки и утренние события не должны разойтись.
func test_tutorial_is_the_same_in_both_arcs() -> void:
	var grey: Dictionary = _read("res://data/grey/combats/prologue_edge.json")
	var srok: Dictionary = _read("res://data/srok/combats/prologue_edge.json")
	for d: Dictionary in [grey, srok]:
		d.erase("_note")
	assert_eq(JSON.stringify(srok), JSON.stringify(grey), "бой")
	var events: Dictionary = {}
	for e: Dictionary in _read("res://data/grey/events.json")["events"]:
		events[e["id"]] = e
	for e: Dictionary in _read("res://data/srok/events.json")["events"]:
		if str(e["id"]).begins_with("pro_"):
			assert_eq(JSON.stringify(e), JSON.stringify(events.get(e["id"], {})), str(e["id"]))
	var lessons: Array = _read("res://data/grey/prologue.json")["focus"]
	var ours: Array = _read("res://data/srok/prologue.json")["focus"]
	assert_eq(ours.size(), lessons.size())
	for i: int in range(mini(ours.size(), lessons.size())):
		lessons[i].erase("say")
		ours[i].erase("say")
		assert_eq(JSON.stringify(ours[i]), JSON.stringify(lessons[i]), str(ours[i]["id"]))


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


## Чего ещё нет или уже взяли, того на поляне не видно (#651).
func test_absent_things_are_not_drawn() -> void:
	_begin()
	LoopManager.new_game(12345)
	for o: Dictionary in _read("res://data/srok/objects.json")["objects"]:
		assert_eq(WorldView.object_here(o["id"]), o["state"] != "none", str(o["id"]))
	WorldState.objects["edge_sickle"] = "taken"
	assert_false(WorldView.object_here("edge_sickle"))
