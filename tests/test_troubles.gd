extends GutTest
## Беда сама приходит к Ною (решение автора 26.12.2026, #680; Troubles): тихого Ноя находят, а от каждой беды
## можно уйти. Люди — заглушки, черты и включение — подмена данных.

const DRUNK: String = "yon"
const THROWER: String = "sivy"
const BETTOR: String = "laska"
const VICTIM: String = "patrol_1"
const FRIEND: String = "hilda"
const BOSS: String = "horst"
const SECOND: String = "shchuka"
const EATER: String = "pia"
const FIGHT: String = "goblin_ravine"
const OPEN: Vector2i = Vector2i(14, 18)
const AWAY: Vector2i = Vector2i(8, 9)

var thoughts: Array[String] = []
var words: Array[String] = []


func before_each() -> void:
	TestKit.reset()
	thoughts = []
	words = []
	Head.noah_thought.connect(_on_thought)
	Perception.overheard.connect(_on_words)


func after_each() -> void:
	Head.noah_thought.disconnect(_on_thought)
	Perception.overheard.disconnect(_on_words)
	ArcData.overlay.clear()
	TestKit.reset()


func _on_thought(kind: String, text: String) -> void:
	if kind == "warned":
		thoughts.append(text)


func _on_words(_who: String, text: String) -> void:
	words.append(text)


## Включить одну беду: лагерь пуст, Ной на открытом месте, до её часа — minutes минут.
func _use(id: String, minutes: int = 1) -> void:
	var all: Dictionary = ArcData.load_json(Troubles.DATA)["troubles"]
	var off: Array = all.keys()
	off.erase(id)
	var npcs: Dictionary = ArcData.load_json("npcs.json")
	var people: Dictionary = npcs.get("npcs", npcs)
	(people[DRUNK]["character"] as Dictionary).erase("greedy")
	people[DRUNK]["character"]["drinks"] = {}
	(people[THROWER]["character"] as Dictionary).erase("drinks")
	people[BETTOR]["character"] = {"greedy": {"shows": ["near:laska,noah"]}}
	people[EATER]["character"] = {"superstitious": {"shows": ["near:pia,noah"]}}
	people[SECOND]["character"] = {"armed": {"shows": ["near:shchuka,noah"]}}
	people[BOSS]["character"] = {"punishes": {"shows": ["near:horst,noah"]}}
	ArcData.overlay = {"npcs.json": npcs, "troubles.json": {"gap_hours": 12, "zone": "camp",
			"places": {"post": "forest_edge", "ambush": "forest_edge"}, "fight": FIGHT, "off": off}}
	assert_eq(World.read_arc(), [] as Array[String], "данные бед читаются без ошибок")
	Timeline.by_step.clear()  # своих событий у этих дней нет
	Timeline.reactive.clear()
	var none: Array[Dictionary] = []
	for code: String in ArcData.npc_codes():
		WorldState.npcs[code]["out"] = "gone"
		Schedules.entries[code] = none.duplicate()
	var clock: PackedStringArray = str(all[id]["time"]).split(":")
	WorldState.step = Clock.time_to_step(2, int(clock[0]), int(clock[1])) - minutes * Clock.STEPS_PER_MINUTE
	_rest()
	_noah(OPEN)


func _put(code: String, cell: Vector2i, awake: bool = true) -> void:
	var n: Dictionary = WorldState.npcs[code]
	n["out"] = ""
	n["x"] = cell.x
	n["y"] = cell.y
	n["dir"] = Rules.dir_towards(cell, WorldState.noah_cell()) if cell != WorldState.noah_cell() else 0
	WorldState.noah_dir = posmod(int(n["dir"]) + 4, 8)  # лицом друг к другу
	n["path"] = []
	n["goto"] = []
	n["activity"] = "idle" if awake else "sleep"
	WorldState.set_npc_state(code, "awake", 1 if awake else 0)


func _noah(cell: Vector2i) -> void:
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	WorldState.path.clear()


func _bed() -> Vector2i:
	return Schedules.spots[Hunts._beds[0]][0]


func _to_bed() -> void:
	_noah(_bed())
	WorldState.noah_sleep = "bed"
	WorldState.noah_sleep_from = WorldState.step
	WorldState.noah_woke_at = WorldState.step - 16 * Clock.STEPS_PER_HOUR


## Сразу оказаться у часа clock: ждать сутки по шагам долго.
func _jump(clock: String) -> void:
	WorldState.step = Troubles._next(clock, WorldState.step + 1) - Clock.STEPS_PER_MINUTE
	_rest()


## Выспался и сыт.
func _rest() -> void:
	WorldState.noah_sleep = ""
	WorldState.noah_woke_at = WorldState.step
	WorldState.noah_fed_at = WorldState.step


## Прожить до часа clock (не больше суток); раньше — если Ной умер.
func _until(clock: String) -> void:
	var to: int = Troubles._next(clock, WorldState.step + 1)
	var lives: int = Head.deaths.size()
	while WorldState.step < to and Head.deaths.size() == lives:
		TestKit.steps(1)


func _minutes(n: int) -> void:
	TestKit.steps(n * Clock.STEPS_PER_MINUTE)


func _last_death() -> Array:
	return [str(Head.deaths.back()["cause"]), Head.death_by_of(Head.deaths.back())] if not Head.deaths.is_empty() else []


# --- сорвать злость -------------------------------------------------------------------

func test_the_drunk_finds_noah_beats_him_and_comes_back_worse() -> void:
	_use("anger")
	_put(DRUNK, OPEN + Vector2i(5, 0))
	_until("22:30")
	assert_eq(WorldState.noah_wounds, 1, "побои")
	assert_eq(thoughts.size(), 1, "увидел, что идут к нему")
	assert_eq(words.size(), 1, "и услышал")
	WorldState.noah_wounds = 0
	_jump("21:10")
	_put(DRUNK, OPEN + Vector2i(5, 0))
	_until("22:30")
	assert_eq(WorldState.noah_wounds, 2, "на второй вечер — рана")
	WorldState.noah_wounds = 0
	_jump("21:10")
	_put(DRUNK, OPEN + Vector2i(5, 0))
	_until("22:30")
	assert_eq(_last_death(), ["trouble_beaten", DRUNK], "на третий — насмерть")


func test_a_hidden_noah_is_not_found() -> void:
	_use("anger")
	_noah(AWAY)
	WorldState.hidden = true
	_put(DRUNK, OPEN + Vector2i(5, 0))
	_until("23:00")
	assert_eq(WorldState.noah_wounds, 0)
	assert_eq(TroublesState.of().id, "", "поискал и бросил")
	assert_true(TroublesState.of().again.is_empty(), "и больше не придёт")


func test_one_more_cup_puts_the_drunk_to_sleep() -> void:
	_use("anger")
	_put(DRUNK, OPEN + Vector2i(12, 0))
	_minutes(2)
	assert_eq(TroublesState.of().id, "anger")
	WorldState.set_npc_state(DRUNK, "drunk", 2)
	_minutes(1)
	assert_eq(TroublesState.of().id, "")
	assert_eq(WorldState.npc_state(DRUNK, "awake"), 0, "свалился")
	assert_eq(WorldState.noah_wounds, 0)


func test_he_backs_off_when_a_friend_is_near() -> void:
	_use("anger")
	_put(DRUNK, OPEN + Vector2i(5, 0))
	_put(FRIEND, OPEN + Vector2i(-1, 0))
	Relations.shift(FRIEND, Relations.NOAH, "trust", 3)
	_until("22:30")
	assert_eq(WorldState.noah_wounds, 0)
	assert_eq(words.size() - _omens().size(), 2, "нашёл, посмотрел и ушёл")
	assert_eq(_omens().size(), 1, "а друг успел предупредить")


# --- яблоко ----------------------------------------------------------------------------

func _apple(wine: bool) -> void:
	_use("apple")
	_put(THROWER, OPEN + Vector2i(5, 0))
	_put(BETTOR, OPEN + Vector2i(7, 1))
	if wine:
		WorldState.ground.append([20, 25, Catches._bribe_items[Catches.snitch_bribe][0]])


func test_a_drunk_hand_hits_noah() -> void:
	_apple(false)
	_until("17:00")
	assert_eq(WorldState.npc_state(THROWER, "drunk"), 1, "за час до спора выпил")
	assert_eq(WorldState.noah_wounds, 2, "нож попал в Ноя")
	assert_eq(TroublesState.of().id, "")


func test_a_sober_hand_hits_the_apple() -> void:
	_apple(true)
	var before: int = Relations.value(THROWER, Relations.NOAH, "trust")
	_until("17:00")
	assert_eq(WorldState.npc_state(THROWER, "drunk"), 0, "вино спрятано")
	assert_eq(WorldState.noah_wounds, 0)
	assert_gt(Relations.value(THROWER, Relations.NOAH, "trust"), before, "зауважал")


func test_running_from_the_post_is_punished() -> void:
	_apple(true)
	_until("16:13")
	assert_eq(TroublesState.of().node, "stand")
	_noah(OPEN + Vector2i(-6, 0))
	_minutes(8)
	assert_eq(WorldState.noah_wounds, 1, "догнал и побил")
	assert_eq(TroublesState.of().id, "")


func test_noah_out_of_sight_misses_the_bet() -> void:
	_apple(false)
	_noah(AWAY)
	WorldState.hidden = true
	_until("17:10")
	assert_eq(WorldState.noah_wounds, 0)
	assert_eq(TroublesState.of().id, "")


# --- лишние уши ---------------------------------------------------------------------------

func _ears(noah_in_bed: bool) -> void:
	_use("ears")
	_put(THROWER, _bed() + Vector2i(-4, -4), false)
	_put(BETTOR, _bed() + Vector2i(-5, -4), false)
	_put(VICTIM, OPEN + Vector2i(3, 0))
	if noah_in_bed:
		_to_bed()
	else:
		_noah(AWAY)
		WorldState.hidden = true


func test_who_heard_the_whisper_is_stabbed_asleep_next_night() -> void:
	_ears(true)
	_until("03:20")
	assert_eq(words.size(), 2, "разбудили шёпотом")
	assert_eq(Troubles.marked(), THROWER, "весь день не спускает глаз")
	_jump("02:10")
	_to_bed()
	_until("03:20")
	assert_eq(_last_death(), ["trouble_knife", THROWER])


func test_sleeping_elsewhere_the_next_night_saves_noah_not_the_victim() -> void:
	_ears(true)
	_until("03:20")
	_noah(AWAY)
	WorldState.hidden = true
	_jump("02:10")
	_until("04:20")
	assert_eq(Head.deaths.size(), 0)
	assert_eq(str(WorldState.npcs[VICTIM]["out"]), "dead", "убили того, о ком шептались")


func test_who_was_not_there_hears_nothing_and_the_victim_dies() -> void:
	_ears(false)
	_until("04:20")
	assert_eq(words.size(), 0)
	assert_eq(str(WorldState.npcs[VICTIM]["out"]), "dead")
	assert_eq(TroublesState.of().id, "")


func test_a_warned_victim_strikes_first() -> void:
	_ears(true)
	_until("03:20")
	_noah(WorldState.person_cell(VICTIM) + Vector2i(1, 0))
	assert_true(Troubles.builtin_actions(WorldState.noah_cell()).size() == 1, "есть кнопка «Предупредить»")
	Actions._builtin_do("trouble:warn")
	_to_bed()
	_jump("02:10")
	_until("04:20")
	assert_eq(Head.deaths.size(), 0)
	assert_eq(str(WorldState.npcs[VICTIM]["out"]), "")
	assert_eq(TroublesState.of().id, "")


func test_the_warning_needs_the_whisper() -> void:
	_ears(true)
	_until("03:20")
	TroublesState.of().heard = false
	Head.fragments.clear()
	_noah(WorldState.person_cell(VICTIM) + Vector2i(1, 0))
	assert_eq(Troubles.builtin_actions(WorldState.noah_cell()).size(), 0, "не слышал — нечего и сказать")


# --- крайний ---------------------------------------------------------------------------------

func _scapegoat() -> void:
	_use("scapegoat")
	_put(BETTOR, OPEN + Vector2i(8, 0), false)
	_put(VICTIM, OPEN + Vector2i(4, 0), false)


func test_noah_is_hunted_for_a_theft_he_did_not_do() -> void:
	_scapegoat()
	_noah(AWAY)
	_until("01:50")
	assert_eq(TroublesState.of().node, "morning")
	_put(BOSS, OPEN + Vector2i(2, 2))
	_jump("10:15")
	_minutes(3)
	assert_true(Hunts.active(), "главный послал за Ноем")
	assert_eq(words.size(), 2, "крик слышит весь лагерь")
	assert_eq(Troubles.builtin_actions(WorldState.person_cell(VICTIM)).size(), 0, "ночью не видел — назвать некого")


func test_who_saw_the_thief_names_him() -> void:
	_scapegoat()
	_until("01:50")
	assert_true(TroublesState.of().marks.has("saw"), "видел, как роется")
	_put(BOSS, OPEN + Vector2i(2, 2))
	_jump("10:15")
	_minutes(3)
	assert_true(Hunts.active())
	_noah(WorldState.person_cell(VICTIM) + Vector2i(1, 0))
	Actions._builtin_do("trouble:name")
	_minutes(2)
	assert_false(Hunts.active(), "больше не ищут")
	assert_eq(TroublesState.of().id, "")


func test_the_stolen_thing_can_be_taken_back_and_returned() -> void:
	_scapegoat()
	_until("01:50")
	_noah(WorldState.person_cell(BETTOR) + Vector2i(1, 0))
	WorldState.npcs[BETTOR]["dir"] = 4  # отвернулся
	assert_eq(_labels(), ["Вытащить краденое"])
	Actions._builtin_do("trouble:pull")
	assert_eq(_labels(), [], "второй раз вытащить нечего")
	_put(BETTOR, OPEN + Vector2i(8, 0), false)
	_noah(WorldState.person_cell(VICTIM) + Vector2i(1, 0))
	_put(VICTIM, WorldState.person_cell(VICTIM))
	Actions._builtin_do("trouble:return")
	assert_eq(TroublesState.of().id, "", "крика не будет")
	assert_eq(Relations.value(VICTIM, Relations.NOAH, "trust"), 2)


func _labels() -> Array:
	return Troubles.builtin_actions(WorldState.noah_cell()).map(func(a: Dictionary) -> String: return str(a["label"]).get_slice(":", 0))


# --- попробуй первым -----------------------------------------------------------------------------

func _tasting() -> void:
	_use("tasting")
	_put(EATER, OPEN + Vector2i(4, 0))
	_put(BETTOR, OPEN + Vector2i(8, 0))


func test_noah_eats_first_and_dies_of_the_poison() -> void:
	_tasting()
	_noah(OPEN + Vector2i(0, 3))
	_until("19:20")
	_jump("19:40")
	_until("20:10")
	assert_gt(WorldState.noah_poison, 0, "съел")
	assert_eq(TroublesState.of().id, "")
	WorldState.noah_poison = WorldState.step + 4
	_minutes(2)
	assert_eq(_last_death(), ["trouble_poison", BETTOR])


func test_the_bowl_can_be_tipped_over() -> void:
	_tasting()
	_until("19:20")
	_jump("19:40")
	while TroublesState.of().node != "taste" and WorldState.step < Clock.time_to_step(2, 20, 30):
		_minutes(1)
	_noah(WorldState.person_cell(EATER) + Vector2i(1, 0))
	assert_true(_labels().has("Опрокинуть миску"))
	Actions._builtin_do("trouble:tip")
	assert_eq([WorldState.noah_poison, WorldState.noah_wounds], [0, 1], "побили, но жив")


func test_the_poisoner_can_be_named_or_fed() -> void:
	for id: String in ["tell", "swap"]:
		TestKit.reset()
		_tasting()
		_until("19:20")
		assert_true(TroublesState.of().marks.has("saw"), "видел, кто сыпал")
		_noah(WorldState.person_cell(EATER if id == "tell" else BETTOR) + Vector2i(1, 0))
		Actions._builtin_do("trouble:" + id)
		_until("20:00")
		assert_eq(WorldState.npc_state(BETTOR, "awake"), 0, "отравителю досталось: " + id)
		assert_eq([WorldState.noah_poison, WorldState.noah_wounds], [0, 0])


func test_a_death_by_that_hand_is_remembered() -> void:
	_tasting()
	_noah(AWAY)
	_until("19:20")
	_noah(WorldState.person_cell(EATER) + Vector2i(1, 0))
	assert_eq(_labels(), [], "не видел")
	Head.deaths.append({"arc": Head.arc, "cause": "trouble_poison", "way": "poison", "by": BETTOR, "step": 0})
	assert_true(_labels().has("Сказать, кто сыпал"))


func test_without_noah_the_eater_eats_alone() -> void:
	_tasting()
	_noah(AWAY)
	WorldState.hidden = true
	_until("19:20")
	_jump("19:40")
	_until("21:10")
	assert_eq(WorldState.npc_state(EATER, "awake"), 0)


# --- чужой пост --------------------------------------------------------------------------------------

func _post() -> Vector2i:
	return Troubles._place("post")


func test_noah_stands_the_hour_and_the_guard_owes_him() -> void:
	_use("post")
	_put(DRUNK, OPEN + Vector2i(4, 0))
	_until("23:50")
	assert_eq(TroublesState.of().node, "way")
	assert_eq(Troubles.task(), "Сменить часового " + str(ArcData.zones()["forest_edge"]["label"]))
	assert_eq(Orders.open_texts(), [Troubles.task()] as Array[String], "видно на экране")
	assert_eq(Perception.access_at(_post()), "allowed", "Ной здесь по праву")
	_noah(_post())
	_minutes(64)
	assert_eq(TroublesState.of().id, "")
	assert_true(Relations.friend(DRUNK), "часовой ему должен")


func test_an_empty_post_is_punished_in_the_morning() -> void:
	_use("post")
	_put(DRUNK, OPEN + Vector2i(4, 0))
	_until("00:50")
	assert_eq(TroublesState.of().node, "empty")
	_jump("07:30")
	_noah(OPEN)
	_put(DRUNK, OPEN + Vector2i(4, 0))
	_until("08:20")
	assert_eq(WorldState.noah_wounds, 2)


func test_the_guard_can_be_reported() -> void:
	_use("post")
	_put(DRUNK, OPEN + Vector2i(4, 0))
	_put(BOSS, OPEN + Vector2i(-1, 0))
	_until("23:50")
	Actions._builtin_do("trouble:report")
	assert_eq(TroublesState.of().id, "")
	assert_eq(WorldState.npc_state(DRUNK, "awake"), 0)


# --- иди вперёд -----------------------------------------------------------------------------------------

func _vanguard() -> void:
	_use("vanguard")
	_put(BOSS, OPEN + Vector2i(4, 0))
	_put(THROWER, OPEN + Vector2i(5, 1))
	_put(SECOND, OPEN + Vector2i(5, 2))
	_until("06:30")
	assert_eq(TroublesState.of().node, "way")
	assert_eq(Wayfinding.errand_area({}, {}, Rules.ctx()["zone_rects"]), Rules.ctx()["zone_rects"]["forest_edge"], "место видно на экране")


func test_the_ambush_strikes_and_the_two_come_running() -> void:
	_vanguard()
	Combat.no_quiet = true
	_noah(Troubles._place("ambush"))
	_minutes(1)
	assert_true(Combat.is_active(), "засада бьёт по первому")
	for code: String in [THROWER, SECOND]:
		assert_eq(WorldState.npcs[code]["gait"], "run", "свои бегут")


func test_a_stone_springs_the_ambush_from_afar() -> void:
	_vanguard()
	_noah(Troubles._place("ambush") + Vector2i(0, 9))
	assert_eq(_labels(), [])
	WorldState.give_item("stone")
	assert_eq(_labels(), ["Бросить камень в кусты"])
	Actions._builtin_do("trouble:stone")
	assert_false(WorldState.has_item("stone"))
	assert_false(WorldState.combat.is_empty() and WorldState.quiet_combat.is_empty())


func test_who_does_not_go_is_beaten_by_the_boss() -> void:
	_vanguard()
	_minutes(90)
	assert_eq(WorldState.noah_wounds, 2)


func test_another_is_sent_if_noah_hides() -> void:
	_use("vanguard")
	_put(BOSS, OPEN + Vector2i(4, 0))
	_put(THROWER, OPEN + Vector2i(5, 1))
	_put(SECOND, OPEN + Vector2i(5, 2))
	_noah(AWAY)
	WorldState.hidden = true
	_until("07:15")
	assert_eq(WorldState.npc_state(THROWER, "awake") + WorldState.npc_state(SECOND, "awake"), 1, "один не вернулся")


# --- общее ------------------------------------------------------------------------------------

# --- друг предупреждает -------------------------------------------------------------------

## Что говорит друг перед бедой.
func _omens() -> Array:
	return words.filter(func(w: String) -> bool: return (ArcData._clean(Troubles.DATA)["warn"]["says"] as Array).has(w))


## Друг рядом с Ноем, пьяница далеко; до беды — hours часов.
func _with_friend(hours: int, trust: int = 2) -> void:
	_use("anger", hours * 60)
	_put(DRUNK, AWAY)
	_put(FRIEND, OPEN + Vector2i(2, 0))
	Relations.shift(FRIEND, "noah", "trust", trust - Relations.value(FRIEND, "noah", "trust"))


func test_a_friend_warns_when_trouble_is_near() -> void:
	_with_friend(9)
	_minutes(2)
	assert_eq(_omens().size(), 1, "сказал")
	_minutes(30)
	assert_eq(_omens().size(), 1, "и больше не повторяет")
	assert_eq(TroublesState.of().next_id, "anger", "беда правда придёт")


func test_no_warning_long_before_from_a_stranger_or_from_afar() -> void:
	_with_friend(14)
	_minutes(5)
	assert_eq(_omens(), [], "рано")
	_with_friend(9, 1)
	_minutes(5)
	assert_eq(_omens(), [], "не друг")
	_with_friend(9)
	_put(FRIEND, OPEN + Vector2i(6, 0))
	_minutes(5)
	assert_eq(_omens(), [], "далеко")


func test_no_trouble_no_warning() -> void:
	_with_friend(9)
	ArcData.overlay.erase("troubles.json")
	World.read_arc()
	_minutes(5)
	assert_eq(_omens(), [], "беды выключены — и предупреждать не о чем")


func test_the_warning_is_spent_with_its_trouble() -> void:
	_with_friend(9)
	_minutes(2)
	var st: TroublesState = TroublesState.of()
	assert_true(st.warned)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(WorldState.snapshot()))
	st.warned = false
	WorldState.restore(saved)
	assert_true(TroublesState.of().warned, "сохранение помнит")
	_put(DRUNK, OPEN + Vector2i(5, 0))
	_jump("21:10")
	_minutes(3)
	assert_eq(TroublesState.of().id, "anger")
	assert_false(TroublesState.of().warned, "к следующей беде — заново")


func test_off_without_the_arc_file() -> void:
	assert_false(Troubles.enabled(), "у заглушек бед нет")
	assert_false(WorldState.snapshot().has(TroublesState.KEY), "и снимки прежние")
	assert_false(ArcData.has_death_cause("trouble_beaten"))


func test_loading_in_the_middle_gives_the_same_world() -> void:
	for id: String in ["anger", "apple", "ears", "scapegoat", "tasting"]:
		match id:
			"scapegoat": _scapegoat()
			"tasting": _tasting()
			"apple": _apple(false)
			"ears": _ears(true)
			_:
				_use(id)
				_put(DRUNK, OPEN + Vector2i(9, 0))
		_minutes(8)
		var saved: Dictionary = JSON.parse_string(JSON.stringify(WorldState.snapshot(), "", true, true))
		_minutes(30)
		var end: String = WorldState.fingerprint()
		WorldState.restore(saved)
		_minutes(30)
		assert_eq(WorldState.fingerprint(), end, id)


func test_a_save_with_a_trouble_that_is_gone_from_the_data() -> void:
	_use("anger")
	TroublesState.of().id = "gone"
	TroublesState.of().next_id = "gone"
	TroublesState.of().again.append({"at": 0, "id": "gone", "cast": {}})
	_minutes(2)
	assert_ne(TroublesState.of().id, "gone")
	assert_eq(Troubles.marked(), "")


func test_beds_and_people_that_do_not_fit_are_reported() -> void:
	var bad: Dictionary = {"troubles": {"x": {"time": "25:00", "cast": {"a": {"traits": ["нет"]}},
			"nodes": {"start": {"seek": "b", "found": [{"go": "nowhere"}], "typo": 1}}}}}
	ArcData.overlay = {"troubles.json": {"zone": "нет", "off": ["y"]}, Troubles.DATA: bad}
	var errors: String = "\n".join(World.read_arc())
	for part: String in ["zone:", "нет беды «y»", "«ЧЧ:ММ»", "нет черты «нет»", "нет роли «b»", "нет шага «nowhere»", "«typo»"]:
		assert_string_contains(errors, part)


func test_a_surviving_noah_is_credited_for_dodging() -> void:
	_use("anger")
	_put(DRUNK, OPEN + Vector2i(5, 0))
	Head.deaths.append({"arc": Head.arc, "cause": "trouble_beaten", "way": "beating", "by": DRUNK, "step": 0})
	var points: int = Head.skill_points
	WorldState.hidden = true
	_until("23:00")
	assert_eq(Head.skill_points, points + 1, "тот же человек, та же смерть — и мимо")
