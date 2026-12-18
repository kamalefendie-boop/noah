extends GutTest
## Опоры ролей (каркас, раздел 9; #120, шаг 3): удачный обман, страх, безопасность — рядом с близостью,
## спасением, пакостью и местью. Каждое — раз за арку на человека (укрытие — на место).


func before_each() -> void:
	TestKit.reset()
	Head.stress = 8


func _r(kind: String) -> int:
	return int(ArcData.stress_data()["relief"][kind])


func test_fear_and_deceit_once_per_person() -> void:
	Growth.relieve("threaten:sivy", "threaten")
	Growth.relieve("threaten:sivy", "threaten")
	assert_eq(Head.stress, 8 - _r("threaten"))
	Growth.relieve("deceit:yon", "deceit")
	assert_eq(Head.stress, 8 - _r("threaten") - _r("deceit"))
	assert_true(Rules.check(Rules.compile_conditions(["relief:threaten"], "тест", [] as Array[String])))


func test_sleeping_out_the_night_in_a_hideout_is_safety() -> void:
	var zone: Dictionary = ArcData.zones()["woodpile"]
	var r: Array = zone["rect"]
	WorldState.noah_x = int(r[0])
	WorldState.noah_y = int(r[1])
	WorldState.step = Clock.try_parse_time("d2 07:00")  # проспал ночь (#276)
	WorldState.noah_sleep = "floor"
	WorldState.noah_sleep_from = WorldState.step - Body.wake_sleep_steps()
	Body.wake("noise")
	assert_eq(Head.stress, 8, "разбудили — нашли: не безопасность")
	WorldState.noah_sleep = "floor"
	WorldState.noah_sleep_from = WorldState.step - Body.wake_sleep_steps()
	Body.wake("rested")
	assert_eq(Head.stress, 8 - _r("safety"))
	assert_true(Head.relieved.has("safety:woodpile"))
