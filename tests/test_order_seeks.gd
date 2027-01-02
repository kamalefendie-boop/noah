extends GutTest
## Приказ находит Ноя (#756): тот, кто велит, зовёт на весь лагерь и идёт искать; от него можно спрятаться.
## Крик (реплика loud) слышно дальше обычных слов. Данные — заглушки.

const GIVER: String = "yon"
const WORDS: String = "Принеси воды"
const CRY: String = "Малой! Сюда!"
const NOAH_AT: Vector2i = Vector2i(12, 18)
const GIVER_AT: Vector2i = Vector2i(24, 18)
const ID: String = "zz_order"

var _heard: Array[String] = []


func before_each() -> void:
	TestKit.reset()
	_heard = []
	Perception.overheard.connect(_on_heard)
	WorldState.step = Clock.time_to_step(2, 12, 0)


func after_each() -> void:
	Perception.overheard.disconnect(_on_heard)
	ArcData.overlay = {}
	TestKit.reset()


func _on_heard(_who: String, text: String) -> void:
	_heard.append(text)


## Приказ через шаг; людей, кроме того, кто велит, нет, распорядка тоже.
func _order(task: Dictionary = {}, extra: Dictionary = {}) -> void:
	var at: int = WorldState.step + Clock.STEPS_PER_MINUTE
	var full: Dictionary = {"text": WORDS, "until": "d2 20:00", "done": ["hungry"], "by": GIVER, "seek": 30, "call": [CRY],
			"zone": "camp"}
	full.merge(task, true)
	var event: Dictionary = {"id": ID, "at": Clock.format_step(at), "label": "Приказ", "task": full}
	event.merge(extra, true)
	var data: Array = ArcData.events().duplicate(true)
	data.append(event)
	ArcData.overlay = {"events.json": {"events": data}}
	World.load_arc()
	assert_eq(World.data_errors, [] as Array[String])
	var none: Array[Dictionary] = []
	for code: String in ArcData.npc_codes():
		WorldState.npcs[code]["out"] = "gone"
		Schedules.entries[code] = none.duplicate()
	var n: Dictionary = WorldState.npcs[GIVER]
	n["out"] = ""
	n["x"] = GIVER_AT.x
	n["y"] = GIVER_AT.y
	n["path"] = []
	n["goto"] = []
	(n["states"] as Dictionary)["awake"] = 1
	WorldState.noah_x = NOAH_AT.x
	WorldState.noah_y = NOAH_AT.y
	WorldState.noah_woke_at = WorldState.step
	WorldState.noah_fed_at = WorldState.step
	WorldState.errand = {}


func _minutes(n: int) -> void:
	TestKit.steps(n * Clock.STEPS_PER_MINUTE)


func _given() -> bool:
	return WorldState.fired_once.has(ID)


func test_bad_seek_is_a_data_error() -> void:
	var good: Dictionary = {"text": WORDS, "until": "d2 20:00", "done": ["hungry"], "by": GIVER, "seek": 30, "call": [CRY], "zone": "camp"}
	var errors: Array[String] = []
	Orders.compile(good, "тест", errors)
	assert_eq(errors, [] as Array[String])
	for broken: Dictionary in [{"by": "nobody"}, {"seek": 0}, {"call": []}, {"zone": ""}, {"place": "nowhere"}]:
		errors.clear()
		Orders.compile(good.merged(broken, true), "тест", errors)
		assert_gt(errors.size(), 0, str(broken))


func test_far_noah_is_called_and_found() -> void:
	_order()
	_minutes(2)
	assert_false(_given(), "ещё не дошёл")
	assert_has(_heard, CRY, "зовёт на весь лагерь")
	assert_eq(Orders.caller(), GIVER)
	assert_eq(Orders.open_texts(), ["%s зовёт" % ArcData.npc_name(GIVER)] as Array[String])
	var at: Rect2i = Wayfinding.errand_area({}, {}, Rules.ctx()["zone_rects"])
	assert_eq(at.position, WorldState.person_cell(GIVER), "флажок — к тому, кто зовёт")
	_minutes(15)
	assert_true(_given(), "дошёл и велел")
	assert_eq(Orders.caller(), "")
	assert_eq(Orders.open_texts(), [WORDS] as Array[String])


func test_near_noah_hears_it_at_once() -> void:
	_order()
	WorldState.noah_x = GIVER_AT.x - 2
	_minutes(2)
	assert_true(_given())
	assert_does_not_have(_heard, CRY)


func test_noah_may_come_himself() -> void:
	_order()
	_minutes(2)
	WorldState.noah_x = WorldState.person_cell(GIVER).x - 1
	WorldState.noah_y = WorldState.person_cell(GIVER).y
	WorldState.npcs[GIVER]["dir"] = 4
	_minutes(1)
	assert_true(_given(), "подошёл на зов — услышал приказ сразу")


func test_hidden_noah_gets_no_order() -> void:
	_order({"seek": 12})
	WorldState.hidden = true
	_minutes(20)
	assert_false(_given())
	assert_eq(OrdersState.of().calls, [] as Array[Dictionary], "срок вышел — отстал")
	assert_eq(Orders.open_texts(), [] as Array[String])


func test_sleeper_is_shaken_awake_and_the_point_stays() -> void:
	_order()
	WorldState.noah_woke_at = WorldState.step - 16 * Clock.STEPS_PER_HOUR
	WorldState.noah_sleep = "bed"
	WorldState.noah_sleep_from = WorldState.step
	var wakes: int = Head.wakes.size()
	_minutes(3)
	assert_true(Body.asleep())
	assert_eq(Orders.caller(), "", "спящий зова не слышит")
	_minutes(15)
	assert_true(_given())
	assert_false(Body.asleep())
	assert_eq(Head.wakes.size(), wakes, "растолкали — не пробуждение")


func test_giver_who_cannot_come_gives_no_order() -> void:
	_order()
	(WorldState.npcs[GIVER]["states"] as Dictionary)["awake"] = 0
	_minutes(5)
	assert_false(_given())
	assert_eq(OrdersState.of().calls, [] as Array[Dictionary])


func test_search_survives_a_save() -> void:
	_order()
	_minutes(2)
	var kept: Variant = JSON.parse_string(JSON.stringify(WorldState.snapshot()))
	_minutes(15)
	var after: String = WorldState.fingerprint()
	WorldState.restore(kept)
	assert_eq(Orders.caller(), GIVER)
	_minutes(15)
	assert_eq(WorldState.fingerprint(), after, "продолжает искать так же")


func test_place_is_marked_and_allowed() -> void:
	_order({"place": "captain_tent"})
	WorldState.noah_x = GIVER_AT.x - 2
	var inside: Vector2i = Schedules.spots["captain_tent"][0]
	assert_ne(Perception.access_at(inside), "allowed")
	_minutes(2)
	assert_eq(Orders.place_zone(), "captain_tent")
	assert_eq(Perception.access_at(inside), "allowed", "куда велели, туда и можно")
	assert_eq(Wayfinding.errand_area({}, {}, Rules.ctx()["zone_rects"]), Rules.ctx()["zone_rects"]["captain_tent"])


func test_shout_carries_further_than_talk() -> void:
	_order()
	WorldState.noah_x = GIVER_AT.x - Perception.HEAR_FRAGMENT - Perception.HEAR_BONUS_EAVESDROP - 1
	var line: Dictionary = {"id": "zz_said", "who": GIVER, "text": "Идут!", "fact": ""}
	Perception.overhear([line])
	assert_eq(_heard, [] as Array[String])
	Perception.overhear([line.merged({"loud": true})])
	assert_eq(_heard, ["Идут!"] as Array[String])
