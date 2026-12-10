extends GutTest
## Лог для теста на друзьях (раздел 17): события сессии и итог прохождения пишутся в файлы,
## мир и голову лог не трогает.

const DIR: String = "user://test_logs/"


func before_each() -> void:
	TestKit.reset()
	_clean()
	SessionLog.start(DIR)


func after_each() -> void:
	SessionLog.stop()
	_clean()


func _clean() -> void:
	var d: DirAccess = DirAccess.open(DIR)
	if d == null:
		return
	for f: String in d.get_files():
		d.remove(f)


func _lines() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var text: String = FileAccess.get_file_as_string(SessionLog.session_path())
	for l: String in text.split("\n", false):
		out.append(JSON.parse_string(l))
	return out


func _kinds() -> Array[String]:
	var out: Array[String] = []
	for l: Dictionary in _lines():
		out.append(str(l["kind"]))
	return out


func test_session_starts_and_deaths_count_rewards_streak_and_points() -> void:
	assert_eq(_kinds()[0], "session_start")
	TestKit.die("debug")  # жизнь без награды
	var s: Dictionary = SessionLog.summary()
	assert_eq(int(s["lives_without_reward"]), 1)
	assert_eq(int(s["longest_without_reward"]), 1)
	var fact: String = str((ArcData.facts()[0] as Dictionary)["id"])
	Knowledge.learn(fact)
	TestKit.die("debug_heavy")  # новая причина и новый факт — очко
	s = SessionLog.summary()
	assert_eq(int(s["lives_without_reward"]), 0, "награда обрывает серию")
	assert_eq(int(s["longest_without_reward"]), 1)
	assert_eq(int(s["points"]), 1)
	assert_eq((s["points_by_cause"] as Dictionary).get("debug_heavy"), 1)
	assert_eq(int(s["deaths"]), 2)
	var deaths: Array[Dictionary] = []
	for l: Dictionary in _lines():
		if l["kind"] == "death":
			deaths.append(l)
	assert_eq(deaths.size(), 2)
	assert_eq(deaths[1]["rewards"], ["fact"])
	assert_true(deaths[1].has("familiar_s") and deaths[1].has("life_s"))
	var woke: Dictionary = s["woke_at"]
	var total: int = 0
	for k: Variant in woke:
		total += int(woke[k])
	assert_eq(total, 2, "где просыпался — по каждой смерти")
	assert_true(FileAccess.file_exists(DIR + "playthrough_%s.json" % str(Head.playthrough_seed)),
			"итог прохождения пишется при смерти")


func test_actions_how_answers_wine_and_exit() -> void:
	Actions._finish("ring_alarm")
	SessionLog.how_answer("yon", "how_silent", "how_silent")
	SessionLog.how_answer("yon", "how_lie", "how_silent")
	SessionLog.promise("yon", "promised")
	SessionLog.promise("yon", "paid")
	var s: Dictionary = SessionLog.summary()
	assert_eq((s["actions"] as Dictionary).get("ring_alarm"), 1)
	assert_eq(int(s["how_repeated"]), 1)
	assert_eq((s["wine"] as Dictionary).get("promised"), 1)
	assert_eq((s["wine"] as Dictionary).get("paid"), 1)
	SessionLog.exit()
	assert_false(SessionLog.enabled)
	var last: Dictionary = _lines()[-1]
	assert_eq(last["kind"], "exit")
	assert_true((last["last_minute"] as Array).size() >= 3, "что было за минуту до выхода")
	var saved: Dictionary = SaveFile.read(DIR + "playthrough_%s.json" % str(Head.playthrough_seed))
	assert_eq((saved["exits"] as Array).size(), 1)
	assert_eq(int(saved["sessions"]), 1)


func test_quiet_in_passive_runs_and_does_not_touch_the_world() -> void:
	var fp: String = WorldState.fingerprint()
	var n: int = _lines().size()
	SnapshotBuilder.building = true
	Actions._finish("ring_alarm")
	SessionLog.event("x")
	SnapshotBuilder.building = false
	assert_eq(_lines().size(), n, "в прогонах лог молчит")
	WorldState.restore(Snapshots.for_point(Head.current_point))
	fp = WorldState.fingerprint()
	SessionLog.event("something", {"a": 1})
	SessionLog.reward("fact")
	assert_eq(WorldState.fingerprint(), fp)
