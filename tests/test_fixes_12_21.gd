extends GutTest
## Ошибки механик, найденные 21.12.2026 (#438): бегущий после погони, ночью выгоняют спать,
## кнопка «Подобрать», когда некуда взять.


func before_each() -> void:
	TestKit.reset()
	WorldState.step = Clock.time_to_step(2, 12, 0)
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"


func _put(who: String, cell: Vector2i) -> Dictionary:
	var n: Dictionary = WorldState.npcs[who]
	n["out"] = ""
	n["x"] = cell.x
	n["y"] = cell.y
	n["path"] = []
	(n["states"] as Dictionary)["awake"] = 1
	return n


func test_chaser_stops_running_when_the_chase_ends() -> void:
	var n: Dictionary = _put("patrol_1", Vector2i(26, 6))
	Perception._start_chase("patrol_1", "zone:captain_tent", WorldState.step)
	assert_eq(str(n["gait"]), "run", "гонится — бежит")
	Perception._end_chase("patrol_1", WorldState.step)
	assert_eq(str(n["gait"]), "walk", "не догнал — дальше шагом")
	Perception._start_chase("patrol_1", "zone:captain_tent", WorldState.step)
	WorldState.noah_x = 26
	WorldState.noah_y = 7
	n["dir"] = Rules.dir_towards(Vector2i(26, 6), Vector2i(26, 7))
	Perception._chase("patrol_1", WorldState.step)
	assert_eq(str(n["gait"]), "walk", "догнал — шагом")


func test_caught_at_night_in_the_camp_is_sent_to_sleep() -> void:
	var s: int = Clock.time_to_step(2, 0, 0)
	while Clock.day_part(s) != "night":
		s += Clock.STEPS_PER_MINUTE * 15
	WorldState.step = s
	WorldState.noah_x = 21
	WorldState.noah_y = 20
	assert_eq(Perception.access_at(WorldState.noah_cell()), "suspicious", "ночью в лагере — подозрительно")
	Perception.throw_out(WorldState.step)
	assert_eq(Perception.access_at(WorldState.noah_cell()), "allowed", "выгнали туда, где можно")


func test_no_pick_button_when_there_is_nowhere_to_put_it() -> void:
	var cell: Vector2i = WorldState.noah_cell()
	WorldState.ground.append([cell.x, cell.y, "bucket"])
	WorldState.items["hands"] = ""
	assert_true(str(Actions.available_all()).contains("b:pick:bucket"), "руки свободны — можно взять")
	WorldState.items["hands"] = "tray"
	assert_eq(WorldState.can_take("bucket"), str(ArcData.items()["bucket"].get("slot", "pocket")) != "hands")
	if not WorldState.can_take("bucket"):
		assert_false(str(Actions.available_all()).contains("b:pick:bucket"), "руки заняты — кнопки нет")


## Поручение — пропуск, пока дело не сделано; сделал — ещё leave_minutes, чтобы уйти (решение автора 21.12).
func test_errand_pass_ends_soon_after_the_job_is_done() -> void:
	var e: Dictionary = Errands.errands[0]
	WorldState.errand = {"id": e["id"], "status": "active", "away": 0, "stay": 0}
	assert_true(Errands.pass_zones().has(e["target"]), "пока дело идёт — пропуск")
	WorldState.errand["status"] = "done"
	WorldState.errand["done_at"] = WorldState.step
	assert_true(Errands.pass_zones().has(e["target"]), "сделал — ещё можно уйти")
	WorldState.step += Errands.leave_steps
	assert_true(Errands.pass_zones().is_empty(), "задержался — уже без дела")
	var snap: Dictionary = JSON.parse_string(JSON.stringify(WorldState.snapshot()))
	WorldState.restore(snap)
	assert_eq(int(WorldState.errand["done_at"]), WorldState.step - Errands.leave_steps, "срок переживает сохранение")
