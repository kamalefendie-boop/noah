extends GutTest
## «Бездельника гоняют» (решено автором 11 декабря 2026, ревью избыточности B14): Ной ждёт на виду у того,
## кто гоняет бездельников, — через errands.json → idler.minutes тот окликает, ожидание прерывается.
## Заглушка: гоняет Щука (npcs.json → idler_line).

const WATCHER: String = "shchuka"


func before_each() -> void:
	TestKit.reset()
	WorldState.step = Clock.time_to_step(1, 12, 30)  # день: видно далеко
	WorldState.errand = {}
	var none: Array[Dictionary] = []
	for code: String in ArcData.npc_codes():
		Schedules.entries[code] = none.duplicate()
		if code != WATCHER:
			WorldState.npcs[code]["out"] = "gone"


## Щука в двух клетках от Ноя, лицом к нему.
func _watcher_near() -> void:
	var at: Vector2i = TestKit.free_run_right(2)
	assert_ne(at, Vector2i(-1, -1))
	var n: Dictionary = WorldState.npcs[WATCHER]
	n["out"] = ""
	n["x"] = at.x
	n["y"] = at.y
	n["path"] = []
	n["goto"] = []
	(n["states"] as Dictionary)["awake"] = 1
	n["dir"] = Rules.dir_towards(at, WorldState.noah_cell())


func _wait_minutes(m: int) -> void:
	World.submit("wait")
	World.step()
	assert_gt(WorldState.wait_until, 0, "Ной ждёт")
	TestKit.steps(m * Clock.STEPS_PER_MINUTE)


func test_waiting_in_sight_gets_shooed() -> void:
	_watcher_near()
	watch_signals(Errands)
	watch_signals(Perception)
	_wait_minutes(Errands.idler_steps / Clock.STEPS_PER_MINUTE - 2)
	assert_gt(WorldState.wait_until, 0, "раньше срока не гонят")
	TestKit.steps(3 * Clock.STEPS_PER_MINUTE)
	assert_eq(WorldState.wait_until, -1, "окрикнули — ожидание прервано")
	assert_signal_emitted_with_parameters(Errands, "auto_stopped", ["shooed"])
	assert_signal_emitted(Perception, "overheard", "окрик слышен")
	assert_eq(WorldState.idler_since, -1)
	assert_eq(WorldState.errand, {}, "мини-поручения нет")


## Второй раз теми же словами не сбивает: отношение падает, ожидание идёт (#561).
func test_same_words_do_not_stop_waiting_twice() -> void:
	_watcher_near()
	_wait_minutes(Errands.idler_steps / Clock.STEPS_PER_MINUTE + 2)
	assert_eq(WorldState.wait_until, -1, "первый раз окликнули")
	var heard: Array[String] = []
	var ear: Callable = func(who: String, _text: String) -> void: heard.append(who)
	Perception.overheard.connect(ear)
	_wait_minutes(Errands.idler_steps / Clock.STEPS_PER_MINUTE + 2)
	Perception.overheard.disconnect(ear)
	assert_gt(WorldState.wait_until, 0, "ждёт дальше")
	assert_eq(heard, [] as Array[String])


func test_out_of_sight_or_hidden_nobody_shooes() -> void:
	_watcher_near()
	WorldState.hidden = true
	_wait_minutes(Errands.idler_steps / Clock.STEPS_PER_MINUTE + 3)
	assert_gt(WorldState.wait_until, 0, "спрятался — не видно, что бездельничает")
	WorldState.hidden = false
	var n: Dictionary = WorldState.npcs[WATCHER]
	n["dir"] = Rules.dir_towards(WorldState.noah_cell(), WorldState.person_cell(WATCHER))  # отвернулась
	TestKit.steps(Errands.idler_steps + 3 * Clock.STEPS_PER_MINUTE)
	assert_gt(WorldState.wait_until, 0, "спиной не видит")


func test_far_away_nobody_shooes() -> void:
	_watcher_near()
	var n: Dictionary = WorldState.npcs[WATCHER]
	var far: Vector2i = TestKit.free_run_right(Errands.idler_distance + 2)
	if far == Vector2i(-1, -1):
		pending("нет свободной клетки дальше idler.distance")
		return
	n["x"] = far.x
	n["y"] = far.y
	n["dir"] = Rules.dir_towards(far, WorldState.noah_cell())
	_wait_minutes(Errands.idler_steps / Clock.STEPS_PER_MINUTE + 3)
	assert_gt(WorldState.wait_until, 0, "издалека не окликают")


func test_outcast_is_not_shooed() -> void:
	_watcher_near()
	WorldState.flags[Catches._outcast_flag] = true
	_wait_minutes(Errands.idler_steps / Clock.STEPS_PER_MINUTE + 3)
	assert_gt(WorldState.wait_until, 0, "изгоя бездельником не гоняют")


func test_at_own_errand_is_not_idling() -> void:
	_watcher_near()
	var e: Dictionary = {}
	for x: Dictionary in Errands.errands:
		e = x
		break
	assert_false(e.is_empty())
	var spots: Array = Schedules.spots.get(e["target"], [])
	assert_false(spots.is_empty())
	var cell: Vector2i = spots[0]
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	WorldState.step = int(e["from"])
	WorldState.errand = {"id": e["id"], "status": "active", "away": 0, "stay": 0}
	WorldState.wait_until = WorldState.step + 100
	var n: Dictionary = WorldState.npcs[WATCHER]
	n["x"] = cell.x + 1
	n["y"] = cell.y
	n["dir"] = Rules.dir_towards(Vector2i(cell.x + 1, cell.y), cell)
	assert_eq(Errands._idler_watcher(), "", "в месте своего поручения — при деле")
	WorldState.errand["status"] = "done"
	assert_eq(Errands._idler_watcher(), WATCHER, "поручение сделано — уже бездельник")


func test_idler_line_must_be_text() -> void:
	var npcs: Dictionary = ArcData.load_json("npcs.json")
	(npcs[WATCHER] as Dictionary)["idler_line"] = 5
	ArcData.overlay["npcs.json"] = npcs
	var errors: Array[String] = []
	Errands.load_arc(errors)
	assert_true(", ".join(errors).contains("idler_line"), str(errors))
	ArcData.overlay = {}
	World.load_arc()


## Работа кончена — вечером можно и постоять (решение автора 23.12.2026, #554).
func test_after_supper_and_at_night_nobody_shooes() -> void:
	var supper: Dictionary = {}
	for e: Dictionary in Errands.errands:
		if Errands.idler_rest.has(str(e["kind"])):
			supper = e
			break
	assert_false(supper.is_empty())
	WorldState.errand = {"id": supper["id"], "status": "done", "stay": 0, "away": 0, "done_at": 0}
	assert_true(Errands._day_is_over(), "ужин подан")
	WorldState.errand["status"] = "active"
	WorldState.step = Clock.time_to_step(1, 23, 0)
	assert_false(Errands._day_is_over(), "дело ждёт — не отдых и ночью")
	WorldState.errand = {}
	assert_true(Errands._day_is_over(), "ночью не гоняют")
	WorldState.step = Clock.time_to_step(1, 18, 0)
	assert_false(Errands._day_is_over(), "до ужина — работай")
