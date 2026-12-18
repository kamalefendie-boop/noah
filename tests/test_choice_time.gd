extends GutTest
## Сколько игрок думает над картой и над глубиной срыва (#373): секунды с первого показа окна до выбора.

const DIR: String = "user://test_choice_time_logs/"


func before_each() -> void:
	TestKit.reset()
	_clean()
	SessionLog.start(DIR)


func after_each() -> void:
	SessionLog.screen = "world"
	SessionLog.stop()
	_clean()
	TestKit.reset()


func _clean() -> void:
	var d: DirAccess = DirAccess.open(DIR)
	if d == null:
		return
	for f: String in d.get_files():
		d.remove(f)


func _last(kind: String) -> Dictionary:
	var found: Dictionary = {}
	for l: String in FileAccess.get_file_as_string(SessionLog.session_path()).split("\n", false):
		var line: Dictionary = JSON.parse_string(l)
		if str(line["kind"]) == kind:
			found = line
	return found


func test_card_think_time_counts_from_first_view() -> void:
	SessionLog.cards_dealt("death", [{"skill": "stealth", "closed": false, "blot": false}])
	SessionLog.screen = "cards"
	SessionLog._cards_seen_ms -= 3000  # будто карты висят на экране три секунды
	SessionLog.screen = "journal"  # отошёл и вернулся — отсчёт с первого показа
	SessionLog.screen = "cards"
	SessionLog.card_taken("stealth", false)
	var line: Dictionary = _last("card_taken")
	assert_almost_eq(float(line["think_s"]), 3.0, 0.5)
	assert_eq(int(SessionLog._summary.get("card_think_n", 0)), 1)


func test_card_never_shown_has_no_think_time() -> void:
	SessionLog.cards_dealt("death", [{"skill": "stealth", "closed": false, "blot": false}])
	SessionLog.card_taken("stealth", true)
	assert_false(_last("card_taken").has("think_s"), "без окна (тесты систем, без графики) — не меряем")


func test_breakdown_depth_think_time() -> void:
	SessionLog.screen = "breakdown"
	SessionLog._breakdown_seen_ms -= 5000
	SessionLog._log_breakdown({"voluntary": true, "step": 10, "to": "p1"})
	assert_almost_eq(float(_last("breakdown")["think_s"]), 5.0, 0.5)
	SessionLog._log_breakdown({"voluntary": false, "step": 20, "to": "p1"})
	assert_false(_last("breakdown").has("think_s"), "следующий срыв меряется заново")
