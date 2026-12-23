extends GutTest
## Условия фокуса зависят только от мира. При показе меняется только память о подсказке.


func before_each() -> void:
	TestKit.reset()
	var start: Dictionary = ArcData.start().duplicate(true)
	start["time"] = Clock.format_step(int(ArcData.return_points()[0]["step"]) - Clock.STEPS_PER_HOUR)
	ArcData.overlay["start.json"] = start


func after_each() -> void:
	ArcData.overlay = {}
	World.load_arc()


func _load(focus: Array) -> Array[String]:
	ArcData.overlay["prologue.json"] = {"focus": focus}
	var errors: Array[String] = []
	Prologue.load_arc(errors)
	return errors


func test_focus_rejects_unknown_references_and_head_conditions() -> void:
	for bad: Dictionary in [{"zone": "missing"}, {"object": "missing"}, {"npc": "missing"},
			{"cell": [-1, 0]}, {"cell": [0.5, 1]}, {"cell": [0, 0], "zone": "campfire"},
			{"cell": [0, 0], "light": "missing"}, {"cell": [0, 0], "button": "b:pick:missing"},
			{"cell": [0, 0], "seconds": 0}, {"cell": [0, 0], "if": ["!fact:horst_temper"]}]:
		bad["id"] = "check"
		bad["done"] = ["wounded"]
		assert_false(_load([bad]).is_empty(), str(bad))
	var same: Dictionary = {"id": "twice", "cell": [0, 0], "done": ["wounded"]}
	assert_false(_load([{"id": "endless", "cell": [0, 0]}]).is_empty(), "урок без конца")
	assert_false(_load([{"id": "lost", "cell": [0, 0], "errand": "missing"}]).is_empty())
	assert_false(_load([same, same]).is_empty())
	ArcData.overlay["start.json"]["time"] = Clock.format_step(Prologue.first_step)
	assert_false(_load([same]).is_empty(), "до первой точки должно быть время для обучения")


## Урок — вывод из мира: идёт, пока не сделан, и сделанный больше не возвращается.
func test_lesson_follows_the_world_and_ends_when_done() -> void:
	var flags: Array = ArcData.declared_flags().keys()
	var begun: String = str(flags[0])
	var over: String = str(flags[1])
	var who: String = ArcData.npc_codes()[0]
	assert_eq(_load([{"id": "there", "npc": who, "if": ["flag:" + begun], "done": ["flag:" + over], "text": "Дойди"},
			{"id": "here", "cell": [1, 2], "done": ["wounded"], "text": "Встань"}]), [])
	LoopManager.new_game(999)
	WorldState.flags.erase(begun)
	WorldState.flags.erase(over)
	var fp: String = WorldState.fingerprint()
	assert_eq(Prologue.current().get("id"), "here")
	assert_eq(Prologue.words(Prologue.current()), "Встань")
	assert_eq(Prologue.point().get("cell"), Vector2i(1, 2))
	assert_eq(WorldState.fingerprint(), fp, "подсказка мир не меняет")
	WorldState.flags[begun] = true
	assert_eq(Prologue.current().get("id"), "there", "дело раньше по порядку важнее")
	WorldState.npcs[who]["x"] = 7
	assert_eq(Prologue.point().get("cell"), WorldState.person_cell(who), "ведём туда, где человек сейчас")
	WorldState.flags[over] = true
	Prologue.collect()
	assert_eq(Head.prologue_seen, ["there"] as Array[String])
	WorldState.flags.erase(over)
	assert_eq(Prologue.current().get("id"), "here", "сделанное не возвращается")


func test_wait_stops_at_the_next_lesson() -> void:
	var from: int = Prologue.first_step - 30 * Clock.STEPS_PER_MINUTE
	assert_eq(_load([{"id": "later", "cell": [2, 3], "done": ["wounded"],
			"if": ["time:%s-%s" % [Clock.format_step(from), Clock.format_step(Prologue.first_step)]]}]), [])
	LoopManager.new_game(321)
	assert_true(Prologue.current().is_empty())
	assert_eq(Prologue.next_start(), from)
	assert_eq(Prologue.point().get("id"), "wait", "между делами — кнопка ожидания")
	assert_eq(Errands.wait_target(WorldState.step), mini(from, Clock.next_day_part_step(WorldState.step)))
	Prologue.enabled = false
	assert_eq(Errands.wait_target(WorldState.step), Clock.next_day_part_step(WorldState.step), "без обучения — как всегда")


func test_steps_of_one_lesson_sneak_go_hide_wait() -> void:
	var flag: String = str(ArcData.declared_flags().keys()[0])
	var start: Array = ArcData.start()["noah"]
	var here: Vector2i = Vector2i(int(start[0]), int(start[1]))
	assert_eq(_load([{"id": "hide", "cell": [here.x, here.y], "button": "b:hide", "sneak": true,
			"done": ["flag:" + flag], "text": "Спрячься", "wait_text": "Сиди"}]), [])
	LoopManager.new_game(321)
	WorldState.flags.erase(flag)
	assert_eq(Prologue.point().get("id"), "sneak")
	WorldState.sneak = true
	assert_ne(Prologue.point().get("id"), "sneak")
	WorldState.hidden = true
	assert_eq(Prologue.words(Prologue.current()), "Сиди")
	assert_eq(Prologue.point().get("id"), "wait")
	WorldState.wait_until = WorldState.step + 100
	assert_true(Prologue.point().is_empty(), "время идёт — нажимать нечего")


func test_places_and_lessons_stop_after_first_death() -> void:
	assert_eq(_load([{"id": "thing", "object": "wine_barrel", "light": "wine_barrel", "done": ["wounded"]}]), [])
	LoopManager.new_game(321)
	assert_eq(Prologue.current().get("cell"), Actions.object_cells["wine_barrel"])
	TestKit.die()
	assert_true(Prologue.current().is_empty())
	assert_true(Prologue.point().is_empty())
	assert_true(Head.prologue_seen.is_empty())
