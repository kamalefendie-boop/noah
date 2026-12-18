extends GutTest
## Молва: мелкое забывается, громкое — нет (#300); сдвиг шкал от забытого остаётся (решение 18.12).

const WHO: String = "yon"
var DAY: int = Clock.STEPS_PER_DAY


func before_each() -> void:
	TestKit.reset()
	WorldState.step = Clock.time_to_step(2, 13, 0)
	for code: String in ArcData.npc_codes():
		WorldState.npcs[code]["out"] = "gone"
	WorldState.npcs[WHO]["out"] = ""


func _days() -> int:
	return int((Relations.data()["forget"] as Dictionary)["days"])


func test_enabled_from_data() -> void:
	assert_true(Forgetting.enabled(), "relations.json → forget")
	assert_eq(World.read_arc(), [] as Array[String], "данные читаются без ошибок")


func test_minor_act_fades_but_trust_stays() -> void:
	var t0: int = WorldState.step
	var trust: int = Relations.value(WHO, Relations.NOAH, "trust")
	Relations.act("theft", "", [WHO])
	assert_true(Relations.knows(WHO, "theft"))
	var after: int = Relations.value(WHO, Relations.NOAH, "trust")
	assert_lt(after, trust, "кража сдвинула доверие")
	Forgetting.on_minute(t0 + _days() * DAY - 1)
	assert_true(Relations.knows(WHO, "theft"), "ещё помнят")
	Forgetting.on_minute(t0 + _days() * DAY)
	assert_false(Relations.knows(WHO, "theft"), "мелкое забылось")
	assert_eq(Relations.value(WHO, Relations.NOAH, "trust"), after, "осадок остался")


func test_repeat_extends() -> void:
	var t0: int = WorldState.step
	Relations.act("idle", "", [WHO])
	WorldState.step = t0 + DAY
	Relations.act("idle", "", [WHO])
	Forgetting.on_minute(t0 + _days() * DAY)
	assert_true(Relations.knows(WHO, "idle"), "повтор продлил срок")
	Forgetting.on_minute(t0 + DAY + _days() * DAY)
	assert_false(Relations.knows(WHO, "idle"))


func test_loud_never_fades() -> void:
	var t0: int = WorldState.step
	Relations.act("murder", "", [WHO])
	Forgetting.on_minute(t0 + 30 * DAY)
	assert_true(Relations.knows(WHO, "murder"), "громкое помнят до конца арки")


func test_infamy_never_fades() -> void:
	var need: int = int((Relations.data()["forget"] as Dictionary)["infamy_from"])
	assert_gt(need, 0)
	for i: int in range(need):
		Relations.act("theft", "", [WHO])
	assert_true(Forgetting.lasting("theft"), "дурная слава")
	Forgetting.on_minute(WorldState.step + 30 * DAY)
	assert_true(Relations.knows(WHO, "theft"))


func test_forgotten_leaves_nickname_and_notice() -> void:
	var t0: int = WorldState.step
	Relations.act("theft", "", [WHO])
	var before: int = Drama.notice()
	Forgetting.on_minute(t0 + _days() * DAY)
	assert_true(Drama.notice() <= before, "заметность — только по неугасшему")
	assert_false(FacesState.of().knows_noah.get(WHO, []).has("theft"))


func test_bad_data_is_reported() -> void:
	var rel: Dictionary = Relations.data().duplicate(true)
	rel["forget"] = {"days": 0, "loud": ["nope"], "act_words": {"bad": "x"}, "oops": 1}
	var errors: Array[String] = []
	Forgetting.configure(rel, errors)
	var all: String = ", ".join(errors)
	for bit: String in ["days", "nope", "bad", "oops"]:
		assert_true(all.contains(bit), bit)
	Forgetting.load_arc([] as Array[String])


func test_snapshot_round_trip() -> void:
	var st: ForgettingState = ForgettingState.of()
	st.acts = {"theft": [2, 123]}
	var out: Dictionary = {}
	st.snapshot_into(out)
	var back: ForgettingState = ForgettingState.new()
	back.restore_from(JSON.parse_string(JSON.stringify(out)))
	assert_eq(back.acts["theft"], [2, 123])
