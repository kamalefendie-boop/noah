extends GutTest
## Первые минуты игры (#561): приказ из события виден как задача, Ной угадывает слышанную реплику,
## мысли «запомню» не идут пачкой и молчат на уроках.

const WORDS: String = "Принеси воды"
const LINE: String = "Живой?|Ну и ладно."
var _thoughts: Array[Array] = []


func before_each() -> void:
	TestKit.reset()
	_thoughts = []


func after_each() -> void:
	ArcData.overlay = {}
	Thoughts.clear()
	TestKit.reset()


func _task(task: Variant) -> Array[String]:
	var errors: Array[String] = []
	Orders.compile(task, "тест", errors)
	return errors


func test_bad_task_is_a_data_error() -> void:
	assert_eq(_task({"text": WORDS, "until": "d1 10:00", "done": ["hungry"]}).size(), 0)
	assert_gt(_task("вода").size(), 0)
	assert_gt(_task({"text": "", "until": "d1 10:00", "done": ["hungry"]}).size(), 0)
	assert_gt(_task({"text": WORDS, "until": "когда-нибудь", "done": ["hungry"]}).size(), 0)
	assert_gt(_task({"text": WORDS, "until": "d1 10:00"}).size(), 0, "без done приказ не снять")
	assert_gt(_task({"text": WORDS, "until": "d1 10:00", "done": ["hungry"], "txt": 1}).size(), 0)


func _add(event: Dictionary) -> void:
	var data: Array = ArcData.events().duplicate(true)
	data.append(event)
	ArcData.overlay = {"events.json": {"events": data}}
	World.load_arc()
	assert_eq(World.data_errors, [] as Array[String])


func test_order_hangs_until_done_or_late() -> void:
	var at: int = WorldState.step + 8
	_add({"id": "zz_order", "at": Clock.format_step(at), "label": "Приказ",
			"task": {"text": WORDS, "until": Clock.format_step(at + 80), "done": ["asleep"]}})
	assert_false(Orders.open_texts().has(WORDS), "ещё не велели")
	TestKit.steps(9)
	assert_true(Orders.open_texts().has(WORDS))
	var label: Label = autofree(Label.new())
	WorldState.errand = {}
	DayTasks.new().update_errand(label)
	assert_string_contains(label.text, WORDS)
	var kept: Dictionary = WorldState.snapshot()
	WorldState.noah_sleep = "bed"
	assert_false(Orders.open_texts().has(WORDS), "сделал")
	WorldState.restore(kept)
	assert_true(Orders.open_texts().has(WORDS), "приказ переживает сохранение")
	WorldState.step = at + 80
	assert_false(Orders.open_texts().has(WORDS), "срок вышел")


func _line_event(minutes: int) -> String:
	var who: String = ArcData.npc_codes()[0]
	_add({"id": "zz_line", "at": Clock.format_step(WorldState.step + minutes * Clock.STEPS_PER_MINUTE),
			"label": "Реплика", "lines": [{"id": "zz_said", "who": who, "text": LINE}]})
	WorldState.npcs[who]["x"] = WorldState.noah_x + 1
	WorldState.npcs[who]["y"] = WorldState.noah_y
	Head.noah_thought.connect(_hear)
	return who


func _hear(kind: String, text: String) -> void:
	if kind == "foreknown":
		_thoughts.append([kind, text])


func _foresee() -> void:
	Foresight.reset()
	Foresight.on_minute(WorldState.step)


func test_noah_knows_the_line_he_heard_in_a_past_life() -> void:
	_line_event(3)
	_foresee()
	assert_eq(_thoughts.size(), 0, "в первой жизни знать неоткуда")
	Head.life = 2
	_foresee()
	assert_eq(_thoughts.size(), 0, "этой реплики он не слышал")
	Head.fragments["zz_said"] = [0]
	_foresee()
	assert_eq(_thoughts.size(), 0, "слышал только обрывок")
	Head.fragments["zz_said"] = [0, 1]
	var before: String = WorldState.fingerprint()
	_foresee()
	assert_eq(_thoughts.size(), 1)
	assert_string_contains(str(_thoughts[0][1]), "Живой?")
	assert_eq(WorldState.fingerprint(), before, "мир не тронут")
	Foresight.on_minute(WorldState.step + Clock.STEPS_PER_MINUTE)
	assert_eq(_thoughts.size(), 1, "второй раз подряд — нет")
	Head.noah_thought.disconnect(_hear)


func test_no_foresight_when_the_speaker_is_far() -> void:
	var who: String = _line_event(3)
	Head.life = 2
	Head.fragments["zz_said"] = [0, 1]
	WorldState.npcs[who]["x"] = WorldState.noah_x + 40
	_foresee()
	assert_eq(_thoughts.size(), 0)
	Head.noah_thought.disconnect(_hear)


func test_remember_thoughts_do_not_come_in_a_row() -> void:
	Thoughts.clear()
	Thoughts.push("face", "Первая. Запомню.")
	Thoughts.tick(0.0)
	assert_eq(Thoughts.text(), "Первая. Запомню.")
	Thoughts.step_taken()
	Thoughts.push("face", "Вторая. Запомню.")
	Thoughts.tick(10.0)
	Thoughts.tick(0.0)
	assert_eq(Thoughts.text(), "", "вторая ушла в журнал молча")
	Thoughts.tick(60.0)
	Thoughts.push("face", "Третья. Запомню.")
	Thoughts.tick(0.0)
	assert_eq(Thoughts.text(), "Третья. Запомню.")


func test_lessons_are_not_interrupted() -> void:
	TestKit.reset(7, true)
	LoopManager.new_game(7)
	assert_true(Prologue.active())
	Thoughts.clear()
	Thoughts.push("face", "Запомню.")
	Thoughts.push("combat_tired", "Дышать нечем.")
	assert_eq(Thoughts.queued(), 0)
	Thoughts.push("event", "Надо идти.")
	assert_eq(Thoughts.queued(), 1, "важное доходит")
