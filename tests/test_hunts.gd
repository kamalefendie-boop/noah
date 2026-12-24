extends GutTest
## Донос — погоня, а не приговор (решение автора 24.12.2026, #620; Hunts): главный посылает за Ноем, посланный
## ищет там, где Ноя видят, бежит за ним и догоняет; можно спрятаться, откупиться, отвлечь, переждать.

const INFORMER: String = "agnes"
const GUARD: String = "patrol_1"
const OTHER_GUARD: String = "patrol_2"
const BOSS_AT: Vector2i = Vector2i(24, 18)
const NOAH_AT: Vector2i = Vector2i(12, 18)

var thoughts: Array[String] = []
var boss: String = ""


func before_each() -> void:
	TestKit.reset()
	thoughts = []
	Head.noah_thought.connect(_on_thought)
	WorldState.step = Clock.time_to_step(2, 12, 0)
	boss = Witnesses.report_to()
	var none: Array[Dictionary] = []
	for code: String in ArcData.npc_codes():
		WorldState.npcs[code]["out"] = "gone"
		Schedules.entries[code] = none.duplicate()
	_noah(NOAH_AT)
	_put(boss, BOSS_AT, 0)  # отвернулся
	Relations._remember(INFORMER, "theft")
	Thefts.stolen("coins", [INFORMER] as Array[String])


func after_each() -> void:
	Head.noah_thought.disconnect(_on_thought)
	Catches.interactive = false


func _on_thought(_kind: String, text: String) -> void:
	thoughts.append(text)


func _put(code: String, cell: Vector2i, dir: int) -> void:
	var n: Dictionary = WorldState.npcs[code]
	n["out"] = ""
	n["x"] = cell.x
	n["y"] = cell.y
	n["dir"] = dir
	n["path"] = []
	n["goto"] = []
	(n["states"] as Dictionary)["awake"] = 1


func _noah(cell: Vector2i) -> void:
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y


## Приказ, который посланный уже выслушал.
func _order(why: String = Hunts.THEFT) -> void:
	Hunts.order(boss, why, INFORMER, WorldState.step)
	Hunts.on_minute(WorldState.step)
	HuntsState.of().from = WorldState.step - Clock.STEPS_PER_MINUTE
	for code: String in ArcData.npc_codes():
		WorldState.npcs[code]["goto"] = []


func _catches() -> int:
	return int(WorldState.npcs[boss]["catches"])


## Сколько минут прошло до поимки; -1 — не поймали за столько.
func _caught_within(minutes: int) -> int:
	for i: int in range(minutes):
		TestKit.steps(Clock.STEPS_PER_MINUTE)
		if _catches() > 0 or Catches.offer_open():
			return i + 1
	return -1


func test_the_report_sends_a_guard_and_punishes_nobody_yet() -> void:
	_put(GUARD, BOSS_AT + Vector2i(2, 0), 0)
	_put(OTHER_GUARD, BOSS_AT + Vector2i(5, 0), 0)
	Relations.shift(INFORMER, "noah", "trust", -5)
	_put(INFORMER, BOSS_AT + Vector2i(0, 1), 0)
	Relations.influence_minute(WorldState.step)
	assert_true(Hunts.active(), "донёс — за Ноем послали")
	assert_eq(Hunts.hunter(), GUARD, "ближайший к главному, кто ловит везде")
	assert_eq(_catches(), 0, "на месте не наказывают")


func test_without_guards_the_boss_goes_himself() -> void:
	_order()
	assert_eq(Hunts.hunter(), boss)


## Ноя видят — посланный приходит и ловит; наказывает главный.
func test_the_guard_runs_noah_down() -> void:
	_put(GUARD, BOSS_AT + Vector2i(-2, 0), 0)
	_put("hilda", NOAH_AT + Vector2i(2, 0), 4)  # видит Ноя
	_order()
	var took: int = _caught_within(40)
	assert_gt(took, 1, "не сразу: сначала дошёл")
	assert_eq(_catches(), 1, "поимка — на счету главного")
	assert_eq(int(WorldState.npcs[GUARD]["catches"]), 0)
	assert_false(Hunts.active())
	assert_false(Thefts.knows(INFORMER), "за эту кражу ответил")


## Никто не видит — проверяет, где Ной спит, и не находит; два часа прошло — отстали, кража не забыта.
func test_unseen_noah_is_not_found() -> void:
	_put(GUARD, BOSS_AT + Vector2i(2, 0), 0)
	var bed: Vector2i = Hunts._bed_spot(GUARD)
	assert_ne(bed, Vector2i(-1, -1), "место, где Ной спит, известно из данных")
	_noah(Vector2i(1, 1) if Grid.is_walkable(Vector2i(1, 1)) else NOAH_AT)
	_order()
	Hunts.on_minute(WorldState.step)
	var goto: Array = WorldState.npcs[GUARD]["goto"]
	assert_eq(Vector2i(int(goto[0]), int(goto[1])), bed)
	WorldState.step = HuntsState.of().until
	Hunts.on_minute(WorldState.step)
	assert_false(Hunts.active(), "отстали")
	assert_eq(_catches(), 0)
	assert_true(Thefts.knows(INFORMER))
	assert_true((WorldState.npcs[GUARD]["goto"] as Array).is_empty())


## Друг и тот, кто боится, Ноя не выдают.
func test_friends_and_the_scared_do_not_point() -> void:
	_put(GUARD, BOSS_AT + Vector2i(2, 0), 0)
	_put("hilda", NOAH_AT + Vector2i(2, 0), 4)
	_order()
	assert_true(Perception.can_see("hilda", "noah"))
	assert_true(Hunts._pointed(HuntsState.of()))
	Relations.shift("hilda", "noah", "trust", 5)
	assert_false(Hunts._pointed(HuntsState.of()), "друг")
	Relations.shift("hilda", "noah", "trust", -5)
	Relations.shift("hilda", "noah", "fear", 3)
	assert_false(Hunts._pointed(HuntsState.of()), "боится")


## Скрылся из виду — посланный идёт туда, где видели, а не туда, где Ной на самом деле.
func test_he_goes_where_noah_was_seen() -> void:
	_put(GUARD, BOSS_AT + Vector2i(-2, 0), 0)
	_put("hilda", NOAH_AT + Vector2i(2, 0), 4)
	_order()
	Hunts.on_minute(WorldState.step)
	WorldState.npcs["hilda"]["out"] = "gone"
	_noah(NOAH_AT + Vector2i(0, 6))
	Hunts.on_minute(WorldState.step)
	var goto: Array = WorldState.npcs[GUARD]["goto"]
	assert_eq(Vector2i(int(goto[0]), int(goto[1])), NOAH_AT)


func test_wine_buys_the_guard_off() -> void:
	Catches.interactive = true
	_put(GUARD, NOAH_AT + Vector2i(1, 0), 4)
	WorldState.give_item("wine_jug")
	_order()
	assert_gt(_caught_within(5), 0)
	assert_true(Catches.offer_open(), "берёт вино — можно откупиться")
	assert_eq(Catches.offer_line(GUARD), Hunts.line())
	Catches.answer("give", WorldState.step)
	assert_false(Hunts.active(), "«не нашёл»")
	assert_eq(_catches(), 0)
	assert_true(Thefts.knows(INFORMER), "не наказан — донести ещё могут")


func test_refused_to_pay_and_the_boss_punishes() -> void:
	Catches.interactive = true
	_put(GUARD, NOAH_AT + Vector2i(1, 0), 4)
	WorldState.give_item("wine_jug")
	_order()
	_caught_within(5)
	Catches.answer("refuse", WorldState.step)
	assert_gt(_catches(), 0, "и за само краденое тоже")
	assert_false(Hunts.active())


## За кровь откупа нет, срока нет, и страх посланному не помеха.
func test_blood_is_hunted_to_the_end() -> void:
	Catches.interactive = true
	_put(GUARD, NOAH_AT + Vector2i(4, 0), 0)
	Relations.shift(GUARD, "noah", "fear", 3)
	WorldState.give_item("wine_jug")
	_order()
	assert_ne(Hunts.hunter(), GUARD, "за вором испуганный не идёт")
	_order(Hunts.CRIME)
	Hunts.on_minute(WorldState.step)
	assert_eq(HuntsState.of().until, -1)
	Hunts.drop()
	_order(Hunts.CRIME)
	assert_eq(Hunts.hunter(), GUARD)
	WorldState.npcs[GUARD]["dir"] = 4
	var deaths: int = Head.deaths.size()
	for i: int in range(10):
		TestKit.steps(Clock.STEPS_PER_MINUTE)
		if Head.deaths.size() > deaths:
			break
	assert_eq(Head.deaths.size(), deaths + 1)
	assert_eq(str(Head.deaths[-1]["cause"]), "hanged")
	assert_eq(Head.deaths[-1]["chain"], [["reported", INFORMER], ["caught", GUARD]])


func test_already_punished_or_boss_gone_ends_the_hunt() -> void:
	_put(GUARD, BOSS_AT + Vector2i(2, 0), 0)
	_order()
	Thefts.punished_by_word_of(INFORMER)
	Hunts.on_minute(WorldState.step)
	assert_false(Hunts.active(), "за это уже наказали")
	_order(Hunts.CRIME)
	WorldState.npcs[boss]["out"] = "dead"
	Hunts.on_minute(WorldState.step)
	assert_false(Hunts.active(), "велевшего больше нет")


func test_the_dead_guard_is_replaced() -> void:
	_put(GUARD, BOSS_AT + Vector2i(1, 0), 0)
	_put(OTHER_GUARD, BOSS_AT + Vector2i(4, 0), 0)
	_order()
	WorldState.npcs[GUARD]["out"] = "dead"
	Hunts.on_minute(WorldState.step)
	assert_eq(Hunts.hunter(), OTHER_GUARD)


## Приказ отменили посреди погони — посланный больше не бежит.
func test_dropped_order_stops_the_run() -> void:
	_put(GUARD, NOAH_AT + Vector2i(5, 0), 4)
	_order()
	for i: int in range(80):
		TestKit.steps(1)
		if int(WorldState.npcs[GUARD]["chase"]) > 0:
			break
	assert_gt(int(WorldState.npcs[GUARD]["chase"]), 0, "увидел — побежал")
	assert_eq(str(WorldState.npcs[GUARD]["gait"]), "run")
	Hunts.drop()
	assert_eq(int(WorldState.npcs[GUARD]["chase"]), 0)
	assert_eq(_caught_within(5), -1)


## Ной видит посланного — знает, что за ним идут; конус посланного весь красный.
func test_noah_sees_who_is_after_him() -> void:
	_put(GUARD, NOAH_AT + Vector2i(4, 0), 0)
	WorldState.noah_dir = Rules.dir_towards(NOAH_AT, NOAH_AT + Vector2i(4, 0))
	_order()
	assert_eq(Perception.danger_at(GUARD, WorldState.person_cell(GUARD) + Vector2i(2, 0)), Perception.DANGER_CATCH)
	Hunts.on_minute(WorldState.step)
	assert_true(HuntsState.of().seen)
	assert_has(thoughts, str(Relations.influence()["hunt_thought"]))
	WorldState.step = HuntsState.of().until
	Hunts.on_minute(WorldState.step)
	assert_has(thoughts, str(Relations.influence()["hunt_lost_thought"]))


## Погоня за петлёй — та самая угроза, что убивала: ушёл — обошёл (#562).
func test_the_hunt_is_a_threat_noah_can_dodge() -> void:
	_put(GUARD, NOAH_AT + Vector2i(4, 0), 4)
	_order(Hunts.CRIME)
	assert_eq(Catches.next_punishment(GUARD, 1), Witnesses.murder_on_report)
	assert_gt(CloseCalls._hunters("noose", "horst", 6), 0)


func test_the_order_survives_json() -> void:
	_put(GUARD, BOSS_AT + Vector2i(2, 0), 0)
	_order()
	var fp: String = WorldState.fingerprint()
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(WorldState.snapshot()))
	WorldState.reset()
	assert_false(Hunts.active())
	WorldState.restore(parsed)
	assert_eq(WorldState.fingerprint(), fp)
	assert_eq(Hunts.hunter(), GUARD)
	assert_eq(HuntsState.of().told, [INFORMER] as Array[String])


## Пролог учит, а не ловит: приказ ждёт его конца.
func test_the_hunt_waits_for_the_lessons_to_end() -> void:
	_put(GUARD, NOAH_AT + Vector2i(4, 0), 4)
	Hunts.order(boss, Hunts.THEFT, INFORMER, WorldState.step)
	var enabled: bool = Prologue.enabled
	var first: int = Prologue.first_step
	Prologue.enabled = true
	Prologue.first_step = WorldState.step + Clock.STEPS_PER_HOUR
	Systems._hunt_minute(WorldState.step)
	assert_eq(HuntsState.of().from, -1, "уроки идут — приказ ждёт")
	assert_false(Hunts.holds(GUARD))
	Prologue.first_step = WorldState.step
	Systems._hunt_minute(WorldState.step)
	assert_gt(HuntsState.of().from, WorldState.step)
	Prologue.enabled = enabled
	Prologue.first_step = first


## Ной стоит рядом с дозорным: сначала знак и время уйти, погоня — потом.
func test_there_is_time_to_run_even_next_to_the_guard() -> void:
	_put(GUARD, NOAH_AT + Vector2i(2, 0), 4)
	Hunts.order(boss, Hunts.THEFT, INFORMER, WorldState.step)
	Hunts.on_minute(WorldState.step)
	assert_eq(Hunts.hunter(), GUARD, "знак уже есть")
	assert_false(Hunts.holds(GUARD), "но ещё не ловит")
	assert_eq(_caught_within(Hunts.CALL_MINUTES - 1), -1)
	assert_lt(Grid.metres(WorldState.person_cell(GUARD), BOSS_AT), Grid.metres(NOAH_AT + Vector2i(2, 0), BOSS_AT),
			"идёт к главному за приказом")
	Hunts.order(boss, Hunts.THEFT, "hilda", WorldState.step)
	assert_lte(HuntsState.of().from, WorldState.step + Clock.STEPS_PER_MINUTE * 2, "второй донос не даёт новой отсрочки")
	TestKit.steps(Clock.STEPS_PER_MINUTE * 2)
	assert_true(Hunts.holds(GUARD))


## За удар и убийство первым делом идут туда, где это было.
func test_blood_is_searched_for_where_it_was_spilt() -> void:
	_put(GUARD, BOSS_AT + Vector2i(2, 0), 0)
	_noah(NOAH_AT + Vector2i(0, 9))
	Hunts.order(boss, Hunts.CRIME, INFORMER, WorldState.step, NOAH_AT)
	HuntsState.of().from = WorldState.step - Clock.STEPS_PER_MINUTE
	Hunts.on_minute(WorldState.step)
	var goto: Array = WorldState.npcs[GUARD]["goto"]
	assert_eq(Vector2i(int(goto[0]), int(goto[1])), NOAH_AT)
