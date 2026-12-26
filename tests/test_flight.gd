extends GutTest
## Бегство из боя (решение автора 26.12.2026, #694): уйти труднее — скрылся ещё не значит ушёл, враги бегут
## следом, — и награда меньше: половина очка. Вернулся и победил — вторая половина.

const FIGHT: String = "test_flight"
const GOBLIN: String = "kind:goblin"

var _ends: Array[String] = []
var _thoughts: Array[String] = []


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true
	Head.life = 3
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.items["knives"] = 4
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"
	_ends.clear()
	_thoughts.clear()
	Combat.combat_ended.connect(_on_end)
	Head.noah_thought.connect(_on_thought)


func after_each() -> void:
	Combat.combat_ended.disconnect(_on_end)
	Head.noah_thought.disconnect(_on_thought)
	Combat.combats.erase(FIGHT)
	WorldState.combat = {}


func _on_end(outcome: String) -> void:
	_ends.append(outcome)


func _on_thought(kind: String, text: String) -> void:
	if kind == "point":
		_thoughts.append(text)


## Бой во дворе: гоблин видит Ноя, Ной — у восточного края.
func _fight(extra: Dictionary = {}, goblin: Array = [12, 18]) -> Dictionary:
	WorldState.noah_x = 16
	WorldState.noah_y = 18
	WorldState.noah_dir = 0
	WorldState.noah_heading = 0
	var cd: Dictionary = {"label": "Тест", "zone": "yard", "round_steps": 16, "attacker": "noah", "subdivision": 1,
			"ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary],
			"units": [{"id": "g", "name": "g", "kind": "goblin", "cell": goblin, "dir": 0, "armor": "none",
			"wounds_max": 6, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1}]}
	cd.merge(extra, true)
	Combat.combats[FIGHT] = cd
	Combat.start(FIGHT)
	return WorldState.combat


func _put_noah(x: int, y: int) -> void:
	WorldState.noah_x = x
	WorldState.noah_y = y


func _over_the_edge() -> void:
	World.submit("cmove:17,18")
	World.step()


# --- уйти труднее -----------------------------------------------------------------


func test_out_of_sight_is_not_yet_away() -> void:
	var c: Dictionary = _fight()
	_over_the_edge()
	assert_eq(int(c["chase"]), 1, "за ним гонятся")
	WorldState.hidden = true  # спрятался: издалека не видно
	(c["units"]["g"] as Dictionary)["dir"] = 4  # и смотрит в другую сторону
	for turn: int in CombatChase.LOST - 1:
		assert_false(CombatChase.gave_up(c, 9), "ход %d без виду — ещё ищут" % (turn + 1))
	assert_true(CombatChase.gave_up(c, 9), "не видят %d хода подряд — бросили" % CombatChase.LOST)


func test_seen_again_starts_the_count_over() -> void:
	var c: Dictionary = _fight()
	_over_the_edge()
	WorldState.hidden = true
	(c["units"]["g"] as Dictionary)["dir"] = 4
	CombatChase.gave_up(c, 9)
	assert_eq(int(c["chase_lost"]), 1)
	WorldState.hidden = false
	assert_false(CombatChase.gave_up(c, 9))
	assert_false(c.has("chase_lost"), "увидел — всё сначала")
	WorldState.hidden = true
	CombatChase.gave_up(c, 9)
	_put_noah(16, 18)
	assert_false(CombatChase.gave_up(c, 9))
	assert_eq(int(c["chase"]), 0, "вернулся в место боя — погони нет")
	assert_false(c.has("chase_lost"))


func test_a_runner_is_seen_from_afar_but_not_a_creeper() -> void:
	var c: Dictionary = _fight()
	_over_the_edge()
	(c["units"]["g"] as Dictionary)["dir"] = 4
	assert_false(Combat.sees(c, "g", "noah"), "стоит спиной")
	assert_true(CombatChase.follows(c, "g"), "а бегущего не упустит")
	WorldState.sneak = true
	assert_false(CombatChase.follows(c, "g"), "крадущегося издалека не видно")
	WorldState.sneak = false
	WorldState.hidden = true
	assert_false(CombatChase.follows(c, "g"), "спрятавшегося — тоже")


func test_a_runner_is_heard_close_by() -> void:
	var c: Dictionary = _fight()
	_over_the_edge()
	var g: Dictionary = c["units"]["g"]
	var away: Vector2i = WorldState.noah_cell()
	g["seen"]["noah"] = [1, 1]
	g["dir"] = 4
	WorldState.hidden = true  # не видно — остаётся слух
	WorldState.sneak = true
	CombatChase.stepped(c)
	assert_eq(g["seen"]["noah"], [1, 1], "крадётся — не слышно")
	WorldState.sneak = false
	CombatChase.stepped(c)
	assert_eq(g["seen"]["noah"], [away.x, away.y], "бежит рядом — слышно, куда")


func test_pursuers_run() -> void:
	var c: Dictionary = _fight()
	var walk: int = CombatFatigue.moves(c, "g")
	_over_the_edge()
	assert_eq(CombatFatigue.moves(c, "g"), walk + CombatChase.RUN, "в погоне бежит")
	(c["units"]["g"]["seen"] as Dictionary).erase("noah")
	assert_eq(CombatFatigue.moves(c, "g"), walk, "о Ное не знает — не бежит")


func test_a_searcher_goes_where_he_lost_him_and_does_not_forget() -> void:
	var c: Dictionary = _fight({}, [14, 18])
	_over_the_edge()
	var g: Dictionary = c["units"]["g"]
	WorldState.hidden = true
	_put_noah(22, 18)
	assert_false(CombatChase.follows(c, "g"))
	g["plan"] = {"way": "strike", "target": "noah", "cell": [0, 0]}
	CombatAI.act(c, "g")
	assert_lte(Rules.dist(Combat.pos(c, "g"), Vector2i(17, 18)), 1, "добежал туда, где видел")
	assert_true((g["seen"] as Dictionary).has("noah"), "и не бросил сразу")


func test_chase_and_deed_survive_a_save() -> void:
	var c: Dictionary = _fight()
	assert_false(Combat.normalize(c).has("chase_lost"), "нечего помнить — поля нет")
	assert_false(Combat.normalize(c).has("noah_earned"))
	c["chase_lost"] = 2
	c["noah_earned"] = true
	var back: Dictionary = Combat.normalize(JSON.parse_string(JSON.stringify(c)))
	assert_eq(back["chase_lost"], 2)
	assert_eq(back["noah_earned"], true)


# --- награда — половина -------------------------------------------------------------


func test_two_flights_make_one_point() -> void:
	Growth.fought(["kind:spear"] as Array[String], true)
	assert_eq(Head.skill_points, 0, "просто сбежал — целого очка нет")
	assert_true(Growth.has_half())
	assert_eq(_thoughts, [str(ArcData.stress_data()["flee_thought"])] as Array[String])
	Growth.fought(["kind:spear"] as Array[String], true)
	assert_eq(Head.skill_points, 0, "от того же второй раз — ничего")
	Growth.fought(["kind:cutter"] as Array[String], true)
	assert_eq(Head.skill_points, 1, "две половины — очко")
	assert_false(Growth.has_half())


func test_coming_back_to_win_gives_the_other_half() -> void:
	Growth.fought(["sivy"] as Array[String], true)
	Growth.fought(["sivy"] as Array[String])
	assert_eq(Head.skill_points, 1, "сбежал и вернулся — вместе одно очко")
	Growth.fought(["sivy"] as Array[String])
	assert_eq(Head.skill_points, 1, "больше очка один противник не даёт")
	assert_false(Growth.has_half())


func test_talking_him_down_after_a_flight_is_the_other_half() -> void:
	Growth.fought(["sivy"] as Array[String], true)
	Growth.parted("sivy")
	assert_eq(Head.skill_points, 1)
	Growth.parted("yon")
	assert_eq(Head.skill_points, 2, "мирный исход с новым — очко целиком, как было")


func test_half_stops_at_the_arc_cap() -> void:
	Head.arc_points = Growth.points_cap()
	Growth.fought(["kind:spear"] as Array[String], true)
	assert_false(Growth.has_half(), "сверх потолка нет и половины")


func test_a_mere_flight_pays_half() -> void:
	_fight({"chase_turns": 0})
	_over_the_edge()
	World.submit("cend")
	_wait()
	assert_eq(_ends, ["flee"] as Array[String])
	assert_eq(Head.skill_points, 0)
	assert_true(Growth.has_half())


func test_a_flight_after_a_wound_pays_in_full() -> void:
	var c: Dictionary = _fight({"chase_turns": 0})
	CombatStrikes._wound_unit(c, "g", 1, "noah", true)
	_over_the_edge()
	World.submit("cend")
	_wait()
	assert_eq(_ends, ["flee"] as Array[String])
	assert_eq(Head.skill_points, 1, "ранил врага — дрался, а не просто сбежал")
	assert_false(Growth.has_half())


func test_a_dodge_counts_as_a_deed() -> void:
	var c: Dictionary = _fight()
	CombatDodge._evade(c, "g", Vector2i(16, 17), false)
	assert_true(bool(c.get("noah_earned", false)))


func test_marks_show_the_half() -> void:
	assert_eq(LifeWords.bank_marks(0, true), "½")
	assert_eq(LifeWords.bank_marks(2, true), "●● ½")
	Growth.fought(["sivy"] as Array[String], true)
	assert_string_contains(NoahPage.bank_words(), "половина")


func _wait() -> void:
	var n: int = 0
	World.step()
	while Combat.is_active() and not Combat.is_noah_turn() and n < 400:
		if Combat.waits_for_noah():
			World.submit("cdodge:no")
		World.step()
		n += 1
