extends GutTest
## Скрытность (решено автором 10 декабря 2026): свет по клеткам, край глаза, внимание копится,
## «показалось» — идут проверить, услышал дважды — идёт к шуму, пол и шумные места, шаги людей,
## три приёма «Скрытности», шрамы «Онемевший» и «Холодные руки».

const DAY: Array[int] = [2, 12, 0]
const NIGHT: Array[int] = [2, 23, 30]


func before_each() -> void:
	TestKit.reset()
	_at(DAY)
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"


func _at(t: Array[int]) -> void:
	WorldState.step = Clock.time_to_step(t[0], t[1], t[2])


## Дозорный ловит везде, где запретно. Ставим его в трёх клетках к северу от Ноя у шатра капитана.
func _guard(at: Vector2i = Vector2i(26, 6), facing: Vector2i = Vector2i(26, 9)) -> Dictionary:
	var n: Dictionary = WorldState.npcs["patrol_1"]
	n["out"] = ""
	n["x"] = at.x
	n["y"] = at.y
	n["path"] = []
	(n["states"] as Dictionary)["awake"] = 1
	n["dir"] = Rules.dir_towards(at, facing)
	return n


func _noah(cell: Vector2i) -> void:
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	WorldState.path = [] as Array[Vector2i]


func _watch(times: int) -> void:
	for i: int in range(times):
		Perception._watch_noah("patrol_1", WorldState.step)


func _caught() -> bool:
	return int(WorldState.npcs["patrol_1"]["catches"]) > 0


# --- свет и взгляд ---------------------------------------------------------------

func test_day_is_bright_except_shade() -> void:
	assert_eq(Senses.light_at(Vector2i(20, 15)), Senses.BRIGHT)
	assert_eq(Senses.light_at(Vector2i(8, 4)), Senses.DIM, "под деревьями опушки днём полумрак")


func test_night_light_spreads_from_fires_and_tents_cast_shadow() -> void:
	_at(NIGHT)
	assert_eq(Senses.light_at(Vector2i(21, 20)), Senses.BRIGHT, "у костра светло")
	assert_eq(Senses.light_at(Vector2i(25, 20)), Senses.DIM, "поодаль полумрак")
	assert_eq(Senses.light_at(Vector2i(20, 35)), Senses.DARK, "далеко темно")
	# Палатка лекаря (15–17, 29–31) заслоняет костёр: за ней тень, хотя по расстоянию был бы полумрак.
	var behind: Vector2i = Vector2i(16, 32)
	assert_false(Perception.line_clear(Vector2i(20, 20), behind))
	assert_eq(Senses.light_at(behind), Senses.DARK)


func test_carried_light() -> void:
	_at(NIGHT)
	_noah(Vector2i(20, 35))
	assert_eq(Senses.light_at(WorldState.noah_cell()), Senses.DARK)
	WorldState.items["hands"] = "lantern"
	assert_eq(Senses.light_at(WorldState.noah_cell()), Senses.BRIGHT, "фонарь в руках — Ноя видно")
	WorldState.items["hands"] = ""
	_guard(Vector2i(22, 35), Vector2i(20, 35))
	assert_eq(Senses.light_at(WorldState.noah_cell()), Senses.DIM, "рядом факел дозорного")


func test_light_post_only_when_lit() -> void:
	_at(NIGHT)
	var near_post: Vector2i = Vector2i(34, 13)
	assert_eq(Senses.light_at(near_post), Senses.BRIGHT)
	WorldState.objects["lantern_post"] = "out"
	assert_eq(Senses.light_at(near_post), Senses.DARK, "фонарь погас — темно")


func test_view_range_by_light_and_edge_of_the_eye() -> void:
	assert_eq(Perception.view_range(Vector2i(20, 15)), 9)
	var from: Vector2i = Vector2i(20, 15)
	assert_true(Perception.can_see_cell(from, 0, Vector2i(27, 15)), "прямо — на 7 видно")
	assert_false(Perception.can_see_cell(from, 0, Vector2i(25, 20)), "краем глаза (45°) на 5 — уже нет")
	assert_true(Perception.can_see_cell(from, 0, Vector2i(23, 18)), "краем глаза на 3 — видно")
	_at(NIGHT)
	assert_eq(Perception.view_range(Vector2i(20, 35)), 3, "в темноте — только вблизи")


# --- внимание -------------------------------------------------------------------

func test_noticing_takes_time_and_then_catches() -> void:
	_guard()
	_noah(Vector2i(26, 9))
	_watch(1)
	assert_false(_caught(), "с первого взгляда не ловят")
	assert_gt(int(WorldState.npcs["patrol_1"]["notice"]), 0)
	_watch(40)
	assert_true(_caught(), "пригляделся — поймал")


func test_rate_depends_on_light_movement_edge_and_place() -> void:
	_guard()
	_noah(Vector2i(26, 9))
	var still_day: int = Senses.notice_rate("patrol_1", true)
	WorldState.path = [Vector2i(26, 8)] as Array[Vector2i]
	var walking: int = Senses.notice_rate("patrol_1", true)
	assert_gt(walking, still_day, "движение заметнее")
	WorldState.sneak = true
	assert_eq(Senses.notice_rate("patrol_1", true), still_day, "крадётся — как стоит")
	WorldState.sneak = false
	WorldState.path = [] as Array[Vector2i]
	assert_gt(still_day, Senses.notice_rate("patrol_1", false), "в запретном месте замечают быстрее")
	_at(NIGHT)
	assert_lt(Senses.notice_rate("patrol_1", true), still_day, "в темноте медленнее")
	_at(DAY)
	WorldState.npcs["patrol_1"]["dir"] = 1  # Ной краем глаза
	assert_lt(Senses.notice_rate("patrol_1", true), still_day, "краем глаза медленнее")


func test_glance_turns_and_escape_makes_him_look() -> void:
	var g: Dictionary = _guard(Vector2i(26, 6), Vector2i(29, 7))  # смотрит в сторону, Ной краем глаза
	_noah(Vector2i(28, 9))
	assert_true(Perception.can_see("patrol_1", "noah"))
	var guard: int = 0
	while int(g["notice"]) < Senses.notice_glance() and guard < 100:
		_watch(1)
		guard += 1
	assert_eq(int(g["dir"]), Rules.dir_towards(Vector2i(26, 6), Vector2i(28, 9)), "«?» — обернулся к Ною")
	assert_false(_caught())
	assert_eq(Perception.notice_mark("patrol_1"), "?")
	_noah(Vector2i(20, 15))  # ушёл из виду
	_watch(1)
	assert_eq(Array(g["goto"]).slice(0, 2), [28, 9], "«показалось» — идёт глянуть, где видел")
	assert_eq(int(WorldState.npc_state("patrol_1", "alert")), 1)
	assert_false(_caught())


func test_two_sounds_in_a_minute_bring_him_to_look() -> void:
	var g: Dictionary = _guard(Vector2i(20, 12), Vector2i(20, 8))
	var spot: Vector2i = Vector2i(22, 14)
	Perception.make_noise(spot, 4)
	Perception._react_to_noises(WorldState.step)
	Perception.clear_step()
	assert_true(Array(g["goto"]).is_empty(), "один звук — только обернулся")
	WorldState.step += 4
	Perception.make_noise(spot, 4)
	Perception._react_to_noises(WorldState.step)
	Perception.clear_step()
	assert_true(Array(g["goto"]).is_empty(), "тот же звук без паузы — всё ещё один")
	WorldState.step += 60
	Perception.make_noise(spot, 4)
	Perception._react_to_noises(WorldState.step)
	Perception.clear_step()
	assert_eq(Array(g["goto"]).slice(0, 2), [spot.x, spot.y], "второй звук через паузу — идёт проверить")


# --- звук ----------------------------------------------------------------------

func test_floor_changes_step_noise() -> void:
	assert_eq(Senses.step_noise("walk", Vector2i(20, 25)), 3)
	assert_eq(Senses.step_noise("walk", Vector2i(13, 17)), 5, "гравий двора")
	assert_eq(Senses.step_noise("walk", Vector2i(36, 34)), 6, "вода у брода")
	assert_eq(Senses.step_noise("walk", Vector2i(8, 4)), 2, "трава опушки")
	assert_eq(Senses.step_noise("run", Vector2i(20, 25)), 7)


func test_noisy_places_drown_sounds() -> void:
	var g: Dictionary = _guard(Vector2i(37, 34), Vector2i(36, 34))
	assert_eq(Senses.ambient_at(Vector2i(37, 34)), 2, "вода шумит")
	assert_false(Perception.can_hear("patrol_1", Vector2i(37, 37), 4), "у брода шаги в трёх клетках не слышно")
	assert_true(Perception.can_hear("patrol_1", Vector2i(37, 36), 4))
	g["out"] = "gone"
	_at([1, 19, 0])
	assert_eq(Senses.ambient_at(Vector2i(20, 19)), 2, "вечером у костра поют")
	_at(NIGHT)
	assert_eq(Senses.ambient_at(Vector2i(20, 19)), 0, "ночью тихо")


func test_noah_hears_footsteps_of_people() -> void:
	var heard: Array = []
	var cb: Callable = func(cell: Vector2i, r: int) -> void: heard.append([cell, r])
	Perception.footstep.connect(cb)
	_noah(Vector2i(20, 25))
	var g: Dictionary = _guard(Vector2i(22, 25), Vector2i(23, 25))
	g["path"] = [[23, 25]]
	g["move_started_step"] = WorldState.step
	Perception._footsteps(WorldState.step)
	g["x"] = 30
	Perception._footsteps(WorldState.step)
	Perception.footstep.disconnect(cb)
	assert_eq(heard.size(), 1, "рядом — слышно, далеко — нет")


# --- «Скрытность» ---------------------------------------------------------------

func test_freeze_in_shadow() -> void:
	_at(NIGHT)
	_noah(Vector2i(25, 20))  # полумрак у костра
	_guard(Vector2i(25, 17), Vector2i(25, 20))
	WorldState.sneak = true
	assert_true(Perception.can_see("patrol_1", "noah"), "без навыка видно")
	Head.skills["stealth"] = 1
	assert_false(Perception.can_see("patrol_1", "noah"), "«Замереть»: виден только вплотную")
	WorldState.path = [Vector2i(25, 21)] as Array[Vector2i]
	assert_true(Perception.can_see("patrol_1", "noah"), "двинулся — видно")
	WorldState.path = [] as Array[Vector2i]
	_noah(Vector2i(21, 20))  # на свету у самого костра
	WorldState.npcs["patrol_1"]["dir"] = Rules.dir_towards(Vector2i(25, 17), Vector2i(21, 20))
	assert_true(Perception.can_see("patrol_1", "noah"), "на свету не замрёшь")


func test_not_made_out_means_he_has_to_come_close() -> void:
	Head.skills["stealth"] = 2
	var g: Dictionary = _guard()
	_noah(Vector2i(26, 9))
	_watch(60)
	assert_false(_caught(), "издалека не разглядел — сначала подойти")
	assert_gt(int(g["chase"]), 0, "бежит к Ною")
	assert_eq(Perception.notice_mark("patrol_1"), "!")
	g["dir"] = 6  # Ной скрылся из его взгляда
	_watch(1)
	assert_eq(int(g["chase"]), 0)
	assert_false(_caught(), "ушёл из конуса раньше — только насторожен")
	assert_eq(int(WorldState.npc_state("patrol_1", "alert")), 1)


func test_chase_that_reaches_noah_catches() -> void:
	Head.skills["stealth"] = 2
	var g: Dictionary = _guard()
	_noah(Vector2i(26, 9))
	_watch(60)
	assert_gt(int(g["chase"]), 0)
	g["y"] = 8
	_watch(1)
	assert_true(_caught(), "подошёл вплотную — поймал")


func test_hide_anywhere_in_shadow_in_combat() -> void:
	var shade: Vector2i = Vector2i(8, 4)
	assert_eq(Perception.zone_flag(shade, "cover"), "forest_edge", "опушка и так укрытие")
	var open_dim: Vector2i = Vector2i(25, 20)
	_at(NIGHT)
	assert_false(Combat.hide_spot(open_dim))
	Head.skills["stealth"] = 3
	assert_true(Combat.hide_spot(open_dim), "«Затаиться где угодно»: в тени")
	assert_false(Combat.hide_spot(Vector2i(21, 20)), "на свету — нет")


func test_each_stealth_rank_shortens_the_range_to_noah_by_a_cell() -> void:
	var noah: Vector2i = Vector2i(20, 15)
	_noah(noah)
	var other: Vector2i = Vector2i(21, 15)
	for rank: int in [0, 1, 2, 3]:
		Head.skills["stealth"] = rank
		assert_eq(Perception.view_range(noah), 9 - rank, "светло: на клетку короче за ступень (ступень %d)" % rank)
		assert_eq(Perception.view_range(other), 9, "для других клеток дальность прежняя")
	_at(NIGHT)
	var dark: Vector2i = Vector2i(20, 35)
	_noah(dark)
	assert_eq(Senses.light_at(dark), Senses.DARK)
	var expected: Array[int] = [3, 2, 1, 1]  # короче, но не ближе, чем из укрытия (view.hidden = 1)
	for rank: int in [0, 1, 2, 3]:
		Head.skills["stealth"] = rank
		assert_eq(Perception.view_range(dark), expected[rank], "темно: не короче view.hidden (ступень %d)" % rank)
	assert_gte(Perception.view_range(dark), Senses.hidden_view())


func test_a_guard_makes_out_noah_a_cell_closer_with_each_stealth_rank() -> void:
	var noah: Vector2i = Vector2i(20, 15)
	_noah(noah)
	var seen_at: Array[int] = []
	for rank: int in [0, 1, 2, 3]:
		Head.skills["stealth"] = rank
		var far: int = 0
		for d: int in range(1, 10):
			_guard(noah + Vector2i(d, 0), noah)
			if Perception.can_see("patrol_1", "noah"):
				far = d
		seen_at.append(far)
	assert_eq(seen_at, [9, 8, 7, 6], "дальше всего разглядят: 9, 8, 7, 6 клеток")


func test_combat_sight_of_noah_shortens_too() -> void:
	var noah: Vector2i = Vector2i(20, 15)
	_noah(noah)
	var c: Dictionary = Combat.normalize({"id": "t", "turn": 1, "phase": "noah", "units": {}, "zone": "", "noah": true})
	var from: Vector2i = noah + Vector2i(9, 0)
	assert_true(Combat._see(c, from, 4, noah), "без навыка — на девять клеток")
	Head.skills["stealth"] = 1
	assert_false(Combat._see(c, from, 4, noah), "«Замереть»: девятая клетка — уже нет")
	assert_true(Combat._see(c, noah + Vector2i(8, 0), 4, noah))
	Head.skills["stealth"] = 3
	assert_false(Combat._see(c, noah + Vector2i(7, 0), 4, noah))
	assert_true(Combat._see(c, noah + Vector2i(6, 0), 4, noah))


# --- шрамы ----------------------------------------------------------------------

func test_numb_scar() -> void:
	Head.scars = ["jumpy", "numb"] as Array[String]
	var c: Dictionary = Combat.normalize({"id": "t", "turn": 1, "phase": "noah", "units": {}, "zone": "", "noah": true})
	CombatStrikes._loud(c, WorldState.noah_cell(), "x", true)
	assert_false(bool(c["startled"]), "смерть рядом больше не пугает")
	CombatStrikes._loud(c, WorldState.noah_cell(), "x", false)
	assert_true(bool(c["startled"]), "шум — по-прежнему")


func test_closeness_with_scars() -> void:
	Head.stress = 13
	Head.scars = ["numb"] as Array[String]
	Development.closeness("shchuka")
	assert_eq(Head.stress, 12, "вдвое меньше (2 → 1)")
	Head.scars = ["numb", "cold_hands"] as Array[String]
	Development.closeness("yon")
	assert_eq(Head.stress, 12, "«Холодные руки» — близость не действует")
	assert_true(Actions._is_closeness(Actions.actions["sit_with_shchuka"]))
	WorldState.npcs["shchuka"]["out"] = ""
	_noah(WorldState.person_cell("shchuka"))
	var ids: Array = []
	for a: Dictionary in Actions.available_all():
		ids.append(a["id"])
	assert_false(ids.has("sit_with_shchuka"), "посидеть со Щукой — нельзя")


func test_cold_hands_keep_the_throw_band() -> void:
	Head.stress = 16
	var u: Dictionary = {"x": 22, "y": 15, "armor": "light", "armor_front": false, "down": 0, "dir": 4}
	WorldState.combat = {"units": {"t": u}, "smoke": [], "oil": []}
	_noah(Vector2i(20, 15))
	var narrow: float = CombatStrikes._zone_base("t")
	Head.scars = ["cold_hands"] as Array[String]
	assert_gt(CombatStrikes._zone_base("t"), narrow, "стресс больше не сужает полосу")
	WorldState.combat = {}
