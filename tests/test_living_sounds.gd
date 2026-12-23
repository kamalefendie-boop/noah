extends GutTest
## Живые звуки (#538): занятия людей, природа, вода и голоса в бою. Только показ.


func before_each() -> void:
	TestKit.reset()
	Sfx.reload()
	Sfx.life.reload()
	Sfx.played.clear()
	Sfx._last_ms.clear()


func after_each() -> void:
	WorldState.combat = {}
	Clock.running = false


## Крутить живые звуки seconds секунд по четверти секунды.
func _spin(seconds: float) -> void:
	for i: int in int(seconds * 4.0):
		Sfx._last_ms.clear()
		Sfx.life.advance(0.25, false)


## Человек стоит на своём месте за делом activity рядом с Ноем.
func _busy(who: String, activity: String) -> void:
	var n: Dictionary = WorldState.npcs[who]
	n["activity"] = activity
	n["path"] = []
	n["out"] = ""
	n["chase"] = 0
	n["x"] = WorldState.noah_x + 2
	n["y"] = WorldState.noah_y


func _still_everyone() -> void:
	for who: String in ArcData.npc_codes():
		WorldState.npcs[who]["activity"] = "idle"


func test_data_points_to_events_with_files() -> void:
	assert_eq(LivingSounds.check(Sfx.life.data, Sfx.data["events"]), [] as Array[String])
	var licensed: Array[String] = Sfx.licensed_files()
	for e: Variant in Sfx.data["events"]:
		var event: String = str(e)
		if event.begins_with("life_") or event.begins_with("nature_") or event.begins_with("cry_") or event.begins_with("gear_"):
			assert_true(Sfx.files.has(event), "есть файл: " + event)
			for path: Variant in Sfx.files.get(event, []):
				assert_true(licensed.has(str(path).get_file()), "лицензия: " + str(path))


func test_check_finds_mistakes() -> void:
	var bad: Dictionary = {"people": {"cook": [{"sounds": ["нет такого"], "every": [3]}]}}
	assert_eq(LivingSounds.check(bad, Sfx.data["events"]).size(), 2)


func test_every_activity_with_sound_exists() -> void:
	TestKit.reset(12345, true)
	for activity: Variant in Sfx.life.data["people"]:
		assert_true(ArcData.activities().has(str(activity)), "занятие есть: " + str(activity))


func test_secret_activities_are_silent() -> void:
	for secret: String in ["hide", "flee", "watch_noah", "check_noah", "rummage", "fetch"]:
		assert_false((Sfx.life.data["people"] as Dictionary).has(secret), "звук не выдаёт: " + secret)


func test_busy_person_is_heard_and_walking_one_is_not() -> void:
	_still_everyone()
	Clock.running = true
	var who: String = ArcData.npc_codes()[0]
	_busy(who, "count")
	Sfx.life.data["nature"] = {}
	_spin(30.0)
	assert_has(Sfx.played, "life_coins", "считает монеты — слышно")
	Sfx.played.clear()
	WorldState.npcs[who]["path"] = [[1, 1]]
	assert_eq(Sfx.life.life_of(who).size(), 0, "идёт — молчит")
	_spin(30.0)
	assert_eq(Sfx.played, [] as Array[String])


func test_paused_clock_menu_and_simulation_are_quiet() -> void:
	_still_everyone()
	_busy(ArcData.npc_codes()[0], "count")
	Clock.running = false
	_spin(30.0)
	Clock.running = true
	Clock.menu_open = true
	_spin(30.0)
	Clock.menu_open = false
	RunState.simulating = true
	_spin(30.0)
	RunState.simulating = false
	for i: int in 100:
		Sfx.life.advance(0.25, true)
	assert_eq(Sfx.played, [] as Array[String])


func test_world_does_not_notice() -> void:
	Clock.running = true
	_busy(ArcData.npc_codes()[0], "cook")
	var before: String = JSON.stringify(WorldState.snapshot())
	var head: String = str(Rng.head.state)
	_spin(60.0)
	assert_eq(JSON.stringify(WorldState.snapshot()), before, "мир тот же")
	assert_eq(str(Rng.head.state), head, "голова случайность не тратила")


func test_waits_stay_in_their_window() -> void:
	for n: int in 200:
		assert_between(LivingSounds.wait([4, 9], "cook", n), 4.0, 9.0)
	assert_ne(LivingSounds.chance("a", 1), LivingSounds.chance("a", 2))
	assert_eq(LivingSounds.chance("a", 1), LivingSounds.chance("a", 1), "повторяется")


func test_nature_sits_around_noah() -> void:
	var ring: Array = Sfx.life.data["ring"]
	for n: int in 40:
		var at: Vector3 = Sfx.life.around(Vector3(5.0, 0.0, 5.0), "птица", n)
		assert_between(Vector2(at.x - 5.0, at.z - 5.0).length(), float(ring[0]) - 0.01, float(ring[1]) + 0.01)
	for part: String in ["morning", "noon", "evening", "night", "deep_night"]:
		assert_true((Sfx.life.data["nature"] as Dictionary).has(part), part)


func test_whose_voice_in_a_fight() -> void:
	WorldState.combat = {"units": {"g": {"kind": "goblin"}, "m": {"kind": "human", "woman": false},
			"w": {"kind": "human", "woman": true}}}
	assert_eq(Sfx.life.voice_event("g", "ранен"), "cry_goblin_hurt")
	assert_eq(Sfx.life.voice_event("m", "убит"), "cry_man_dead")
	assert_eq(Sfx.life.voice_event("w", "в спину"), "cry_woman_hurt")
	assert_eq(Sfx.life.voice_event(Combat.NOAH, "ранен"), "cry_noah_hurt")
	assert_eq(Sfx.life.voice_event(Combat.NOAH, "убит"), "", "смерть Ноя — своим звуком возврата")
	assert_eq(Sfx.life.voice_event("g", "броня"), "")
	assert_eq(Sfx.life.voice_event("нет", "ранен"), "")
	Sfx._combat_word("ранен", Combat.NOAH)
	assert_eq(Sfx.played, ["hit_flesh", "cry_noah_hurt"] as Array[String], "удар и голос")


func test_water_strips_and_nearest() -> void:
	var strips: Array[Vector3i] = WaterSound.strips({"props": [{"kind": "bank", "x": 0, "y": 10, "w": 5},
			{"kind": "tree", "x": 1, "y": 1}]}, {"ford": {"floor": "water", "rect": [8.0, 10.0, 2.0, 2.0]}, "yard": {"floor": "gravel", "rect": [0, 0, 3, 3]}})
	assert_eq(strips.size(), 3, "полоса реки и две строки брода")
	var near: Array = WaterSound.nearest(strips, Vector2i(3, 7))
	assert_eq(near[0], Vector2i(3, 10))
	assert_almost_eq(float(near[1]), 3.0, 0.001)
	assert_eq(float(WaterSound.nearest([] as Array[Vector3i], Vector2i.ZERO)[1]), INF, "воды нет")


func test_water_grows_near_the_river() -> void:
	TestKit.reset(12345, true)
	Sfx.water._key = ""
	Sfx.water._look()
	assert_gt(Sfx.water._strips.size(), 0, "река на карте игры")
	var strip: Vector3i = Sfx.water._strips[0]
	WorldState.noah_x = strip.x
	WorldState.noah_y = strip.y - 1
	for i: int in 30:
		Sfx.water.advance(0.1, false)
	assert_almost_eq(Sfx.water.level, 1.0, 0.01, "у самой воды — в полную силу")
	WorldState.noah_y = maxi(0, strip.y - 60)
	for i: int in 30:
		Sfx.water.advance(0.1, false)
	assert_eq(Sfx.water.level, 0.0, "далеко — не слышно")
	assert_false(Sfx.water.player.playing)
