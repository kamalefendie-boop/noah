extends GutTest
## Обиды и месть (раздел 5, «Обиды и месть»; тест 17): смертельная обида на убийцу, мелкая —
## по событию; большая месть, просто убийство, пакость, близость; облегчение не ниже стадии.


func before_each() -> void:
	TestKit.reset()


func _stage_from(id: String) -> int:
	for st: Variant in Development.stages:
		if str((st as Dictionary)["id"]) == id:
			return int((st as Dictionary)["from"])
	return 0


func _r(kind: String) -> int:
	return int(Development.relief[kind])


func test_killer_leaves_a_mortal_grudge_and_events_leave_petty_ones() -> void:
	Development.on_death("beaten_sivy", false)
	assert_true(Development.has_grudge("sivy", "mortal"), "Сивый забил — смертельная обида")
	assert_false(Development.has_grudge("horst"))
	Rules.apply(Rules.compile_effects(["grudge:yon"], "тест", [] as Array[String]))
	assert_true(Development.has_grudge("yon", "petty"), "подзатыльник — мелкая")
	assert_true(Rules.check(Rules.compile_conditions(["grudge:sivy=mortal", "grudge:yon"], "тест", [] as Array[String])))


func test_big_revenge_relieves_once_per_arc_and_always_adds_cruelty() -> void:
	Head.grudges = {"sivy": ["mortal"], "horst": ["mortal"]}
	Head.stress = _stage_from("nightmares") + 5
	var s: int = Head.stress
	Development.on_kill("sivy")
	assert_eq(Head.stress, s - _r("revenge"), "первая большая месть снимает стресс")
	assert_eq(Head.cruelty, 1)
	assert_true(Head.avenged)
	Development.on_kill("horst")
	assert_eq(Head.stress, s - _r("revenge"), "вторая за арку — нет")
	assert_eq(Head.cruelty, 2, "жестокость растёт при каждой")
	assert_true(Rules.check(Rules.compile_conditions(["cruelty>=2"], "тест", [] as Array[String])))


func test_murder_without_a_mortal_grudge_is_just_murder() -> void:
	Head.grudges = {"yon": ["petty"]}
	Head.stress = _stage_from("nightmares") + 5
	var s: int = Head.stress
	Development.on_kill("yon")
	assert_eq(Head.stress, s, "облегчения нет")
	assert_eq(Head.cruelty, 1, "жестокость есть")
	assert_false(Head.avenged)


## B6: облегчение снимает целиком, стадия — высшая достигнутая.
func test_relief_is_whole_but_the_stage_stays() -> void:
	Head.grudges = {"sivy": ["mortal"]}
	Head.stress = _stage_from("nightmares") + 1
	Development.note_stage()
	Development.on_kill("sivy")
	assert_eq(Head.stress, maxi(0, _stage_from("nightmares") + 1 - _r("revenge")), "снято целиком")
	assert_eq(str(Development.stage()["id"]), "nightmares", "кошмары уже не уйдут")


func test_spite_needs_a_petty_grudge_and_works_once_per_person() -> void:
	Head.stress = _stage_from("nightmares") + 5
	var s: int = Head.stress
	Development.spite("yon")
	assert_eq(Head.stress, s, "без обиды пакость не лечит")
	Head.grudges = {"yon": ["petty"], "sivy": ["petty"]}
	Development.spite("yon")
	assert_eq(Head.stress, s - _r("spite"))
	Development.spite("yon")
	assert_eq(Head.stress, s - _r("spite"), "Йону — раз за арку")
	Development.spite("sivy")
	assert_eq(Head.stress, s - 2 * _r("spite"), "с каждым своя")
	assert_eq(Head.cruelty, 0, "пакость не жестокость")
	assert_false(Head.avenged, "и близость не закрывает")


func test_closeness_heals_until_the_first_big_revenge() -> void:
	Head.stress = _stage_from("nightmares") + 4
	var s: int = Head.stress
	Development.closeness("shchuka")
	assert_eq(Head.stress, s - _r("closeness"))
	Development.closeness("shchuka")
	assert_eq(Head.stress, s - _r("closeness"), "с одним человеком — раз за арку")
	Head.avenged = true
	Development.closeness("hilda")
	assert_eq(Head.stress, s - _r("closeness"), "после большой мести близость не лечит")


func test_new_arc_resets_relief_marks_but_not_grudges_or_cruelty() -> void:
	Head.grudges = {"sivy": ["mortal"]}
	Head.cruelty = 2
	Head.relieved.append("revenge")
	Head.archive_arc(0)
	assert_true(Development.has_grudge("sivy"))
	assert_eq(Head.cruelty, 2)
	assert_false(Head.relieved.has("revenge"))


func test_grudges_survive_save() -> void:
	Head.grudges = {"sivy": ["mortal", "petty"]}
	Head.cruelty = 3
	Head.avenged = true
	var d: Dictionary = JSON.parse_string(JSON.stringify(Head.to_dict()))
	Head.reset()
	Head.from_dict(d)
	assert_eq(Head.grudges, {"sivy": ["mortal", "petty"]})
	assert_eq(Head.cruelty, 3)
	assert_true(Head.avenged)


# --- зарезать спящего ---------------------------------------------------------

func _next_to_sleeping(code: String) -> void:
	Head.life = 3
	Head.unlock_verbs()
	WorldState.items["knives"] = 3
	(WorldState.npcs[code]["states"] as Dictionary)["awake"] = 0
	var at: Vector2i = WorldState.person_cell(code)
	for d: Vector2i in WorldState.DIRS:
		if World.is_walkable(at + d):
			WorldState.noah_x = (at + d).x
			WorldState.noah_y = (at + d).y
			break
	var no_entries: Array[Dictionary] = []
	Schedules.entries[code] = no_entries


func _ids() -> Array[String]:
	var out: Array[String] = []
	for a: Dictionary in Actions.available_all():
		out.append(str(a["id"]))
	return out


func test_one_stab_does_not_kill_a_sleeping_merc_and_he_kills_noah() -> void:
	_next_to_sleeping("sivy")
	assert_true(_ids().has("b:stab:sivy"))
	var deaths: int = Head.deaths.size()
	World.submit("action:b:stab:sivy")
	World.step()
	assert_eq(Head.deaths.size(), deaths + 1)
	assert_eq(str(Head.deaths[-1]["cause"]), "beaten_sivy", "проснулся и забил")
	assert_true(Development.has_grudge("sivy", "mortal"))


func test_finish_the_lying_rank_kills_him() -> void:
	Head.skills["knife_close"] = 1
	_next_to_sleeping("sivy")
	World.submit("action:b:stab:sivy")
	World.step()
	assert_eq(str(WorldState.npcs["sivy"]["out"]), "dead", "«добить лежащего» — три раны")
	assert_eq(Head.cruelty, 1)
