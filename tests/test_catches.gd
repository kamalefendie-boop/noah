extends GutTest
## Поимки, раны, лечение и откуп (решено автором 10 декабря 2026): у каждого своя лесенка и свои
## места, публичная порка и петля, Сивый по своим правилам, ножи Щуки, вино, доносчицы.


func before_each() -> void:
	TestKit.reset()
	Senses.instant_notice = true  # здесь проверяются лесенки и места, а не то, как быстро замечают
	WorldState.step = Clock.time_to_step(2, 13, 0)
	WorldState.items["hands"] = ""  # руки свободны: вино не падает под ноги
	WorldState.errand = {}
	var none: Array[Dictionary] = []
	for code: String in ArcData.npc_codes():
		WorldState.npcs[code]["out"] = "gone"
		Schedules.entries[code] = none.duplicate()


func after_each() -> void:
	Catches.interactive = false


func _put(code: String, cell: Vector2i, dir: int) -> void:
	var n: Dictionary = WorldState.npcs[code]
	n["out"] = ""
	n["x"] = cell.x
	n["y"] = cell.y
	n["dir"] = dir
	n["path"] = []
	n["cooldown"] = 0
	(n["states"] as Dictionary)["awake"] = 1


func _noah_at(zone: String) -> Vector2i:
	var spot: Vector2i = Schedules.spots[zone][0]
	WorldState.noah_x = spot.x
	WorldState.noah_y = spot.y
	WorldState.path.clear()
	return spot


## Поставить человека так, чтобы он видел Ноя (в пределах пары клеток).
func _watcher(code: String) -> bool:
	var at: Vector2i = WorldState.noah_cell()
	for d: int in range(8):
		var cell: Vector2i = at - WorldState.DIRS[d] * 2
		if World.is_walkable(cell):
			_put(code, cell, d)
			if Perception.can_see(code, "noah"):
				return true
	return false


func _catch(code: String) -> void:
	WorldState.npcs[code]["out"] = ""
	WorldState.npcs[code]["cooldown"] = 0
	Perception.catch(code, "test", WorldState.step)


func _ids() -> Array[String]:
	var out: Array[String] = []
	for a: Dictionary in Actions.available_all():
		out.append(str(a["id"]))
	return out


# --- раны в полуранах ----------------------------------------------------------------

func test_noah_has_four_halves_and_a_blow_takes_two() -> void:
	assert_eq(Combat.NOAH_WOUNDS_MAX, 4)
	assert_eq(Combat.WOUND_HALVES, 2)
	WorldState.noah_wounds = 1
	assert_eq(Combat._wounds_left({}, Combat.NOAH), 2, "три полураны — два удара: второй добьёт")
	World.apply(World.compile_effects(["wound:1,beaten_yon"], "тест"))
	assert_eq(WorldState.noah_wounds, 2)
	assert_false(LoopManager.has_pending_death())
	World.apply(World.compile_effects(["wound:2,beaten_yon"], "тест"))
	assert_true(LoopManager.has_pending_death(), "четыре полураны — смерть")


# --- лечение -------------------------------------------------------------------------

func test_hilda_closes_one_wound_after_an_hour() -> void:
	WorldState.noah_wounds = 3
	assert_true(World.check(World.compile_conditions(["wounded"], "тест")))
	World.apply(World.compile_effects(["heal_in:60,2"], "тест"))
	TestKit.steps(Clock.STEPS_PER_HOUR - 2)
	assert_eq(WorldState.noah_wounds, 3, "пока рана не закрылась, она считается")
	TestKit.steps(3)
	assert_eq(WorldState.noah_wounds, 1, "через час — минус рана")


func test_hilda_treats_only_when_wounded() -> void:
	_put("hilda", Vector2i(16, 28), 0)
	WorldState.noah_x = 17
	WorldState.noah_y = 29
	assert_false(_ids().has("hilda_treat_wound"), "без ран лечить нечего")
	WorldState.noah_wounds = 2
	assert_true(_ids().has("hilda_treat_wound"))
	World.submit("action:hilda_treat_wound")
	TestKit.steps(11 * Clock.STEPS_PER_MINUTE)
	assert_false(_ids().has("hilda_treat_wound"), "перевязана — второй раз не перевязывают")
	TestKit.steps(Clock.STEPS_PER_HOUR)
	assert_eq(WorldState.noah_wounds, 0)


func test_self_treatment_needs_the_skill_and_herbs_and_takes_an_hour_like_hilda() -> void:
	WorldState.noah_wounds = 2
	assert_false(_ids().has("treat_wound_self"))
	Head.skills["herbs_wounds"] = 1
	assert_false(_ids().has("treat_wound_self"), "без трав нечем")
	WorldState.give_item("wound_herbs")
	assert_true(_ids().has("treat_wound_self"))
	World.submit("action:treat_wound_self")
	TestKit.steps(16 * Clock.STEPS_PER_MINUTE)
	assert_false(WorldState.has_item("wound_herbs"), "травы потрачены")
	TestKit.steps(Clock.STEPS_PER_HOUR - 3 * Clock.STEPS_PER_MINUTE)
	assert_eq(WorldState.noah_wounds, 2, "пока час не прошёл, рана открыта")
	TestKit.steps(4 * Clock.STEPS_PER_MINUTE)
	assert_eq(WorldState.noah_wounds, 0, "«Травы и раны» 1: за час, как у Хильды")


func test_self_and_hilda_treatment_take_the_same_time_in_both_arcs() -> void:
	for grey: bool in [false, true]:
		TestKit.reset(1, grey)
		var minutes: Dictionary = {}
		for id: String in ["treat_wound_self", "hilda_treat_wound"]:
			for a: Variant in (ArcData.load_json("actions.json") as Dictionary)["actions"]:
				if str((a as Dictionary)["id"]) == id:
					for e: Variant in (a as Dictionary)["effects"]:
						if str(e).begins_with("heal_in:"):
							minutes[id] = str(e).trim_prefix("heal_in:")
		assert_eq(minutes.size(), 2, "оба действия лечат по времени")
		assert_eq(minutes["treat_wound_self"], minutes["hilda_treat_wound"], "сам — столько же, сколько Хильда (grey=%s)" % grey)


func test_herbs_are_gathered_at_the_forest_edge() -> void:
	_noah_at("forest_edge")
	assert_true(_ids().has("gather_wound_herbs"))


func test_full_sleep_heals_all_six_hours_if_fed() -> void:
	WorldState.noah_wounds = 3
	WorldState.noah_fed_at = WorldState.step
	WorldState.noah_woke_at = WorldState.step - 20 * Clock.STEPS_PER_HOUR
	Body.lie_down()
	TestKit.steps(5 * Clock.STEPS_PER_HOUR)
	Body.wake()
	assert_eq(WorldState.noah_wounds, 3, "прервал сон — ничего не зажило")
	Body.lie_down()
	TestKit.steps(6 * Clock.STEPS_PER_HOUR + 1)
	assert_eq(WorldState.noah_sleep, "bed", "ещё спит")
	Body.wake()
	assert_eq(WorldState.noah_wounds, 0, "сытым шесть часов — всё зажило")


func test_hungry_sleep_needs_eight_hours() -> void:
	WorldState.noah_wounds = 2
	WorldState.noah_fed_at = WorldState.step - 20 * Clock.STEPS_PER_HOUR
	WorldState.noah_woke_at = WorldState.step - 30 * Clock.STEPS_PER_HOUR
	Body.lie_down()
	TestKit.steps(6 * Clock.STEPS_PER_HOUR + 1)
	Body.wake()
	assert_eq(WorldState.noah_wounds, 2, "голодным шести часов мало")
	Body.lie_down()
	TestKit.steps(8 * Clock.STEPS_PER_HOUR + 1)
	Body.wake()
	assert_eq(WorldState.noah_wounds, 0)


func test_collapsing_where_he_stood_does_not_heal() -> void:
	WorldState.noah_wounds = 2
	WorldState.noah_sleep = "collapse"
	WorldState.noah_sleep_from = WorldState.step - 10 * Clock.STEPS_PER_HOUR
	Body.wake()
	assert_eq(WorldState.noah_wounds, 2)


func test_yon_wakes_noah_at_dawn() -> void:
	WorldState.step = Clock.time_to_step(2, 6, 0)
	WorldState.noah_woke_at = WorldState.step - 20 * Clock.STEPS_PER_HOUR
	Body.lie_down()
	TestKit.steps(Clock.STEPS_PER_HOUR + 2)
	assert_eq(WorldState.noah_sleep, "", "на рассвете разбудили")


# --- кто где ловит ---------------------------------------------------------------------

func test_each_catches_only_in_his_places() -> void:
	_noah_at("laska_tent")
	assert_true(_watcher("sivy"))
	Perception.on_step(WorldState.step)
	assert_eq(int(WorldState.npcs["sivy"]["catches"]), 0, "Сивому плевать на чужие запретные места")
	WorldState.npcs["sivy"]["out"] = "gone"
	assert_true(_watcher("laska"))
	Perception.on_step(WorldState.step)
	assert_eq(int(WorldState.npcs["laska"]["catches"]), 1, "у казны ловит Ласка")


func test_own_tent_is_caught_only_when_standing() -> void:
	var spot: Vector2i = _noah_at("mercs_tent")
	assert_true(_watcher("shchuka"))
	WorldState.path = [spot + Vector2i(1, 0)] as Array[Vector2i]
	Perception.on_step(WorldState.step)
	assert_eq(int(WorldState.npcs["shchuka"]["catches"]), 0, "мимо пройти можно")
	WorldState.path.clear()
	Perception.on_step(WorldState.step)
	assert_eq(int(WorldState.npcs["shchuka"]["catches"]), 1, "стоит в его палатке — поймал")


func test_loiter_limit_comes_from_data_and_resets_out_of_sight() -> void:
	var spot: Vector2i = _noah_at("mercs_tent")
	assert_true(_watcher("shchuka"))
	WorldState.path.assign([spot + Vector2i.RIGHT])
	var start: int = WorldState.step
	assert_eq(int(Senses.notice["loiter_minutes"]), 5)
	assert_false(Perception._eyed_long("shchuka", start))
	assert_false(Perception._eyed_long("shchuka", start + 5 * Clock.STEPS_PER_MINUTE))
	assert_true(Perception._eyed_long("shchuka", start + 5 * Clock.STEPS_PER_MINUTE + 1))
	var guard: Dictionary = WorldState.npcs["shchuka"]
	guard["dir"] = (int(guard["dir"]) + 4) % 8
	assert_false(Perception._eyed_long("shchuka", start + 6 * Clock.STEPS_PER_MINUTE))
	guard["dir"] = (int(guard["dir"]) + 4) % 8
	var data: Dictionary = ArcData.load_json("senses.json")
	data["notice"]["loiter_minutes"] = 2
	ArcData.overlay["senses.json"] = data
	var errors: Array[String] = []
	Senses.load_arc(errors)
	assert_eq(errors, [])
	var again: int = start + 7 * Clock.STEPS_PER_MINUTE
	Perception._watch_noah("shchuka", again)
	Perception._watch_noah("shchuka", again + 2 * Clock.STEPS_PER_MINUTE)
	assert_eq(int(guard["catches"]), 0)
	Perception._watch_noah("shchuka", again + 2 * Clock.STEPS_PER_MINUTE + 1)
	assert_eq(int(guard["catches"]), 1)


func test_agnes_and_hilda_never_catch() -> void:
	for code: String in ["agnes", "hilda"]:
		_noah_at("captain_tent")
		if not _watcher(code):
			continue
		Perception.on_step(WorldState.step)
		assert_eq(int(WorldState.npcs[code]["catches"]), 0, code)
		WorldState.npcs[code]["out"] = "gone"


# --- лесенки -------------------------------------------------------------------------------

func test_ordinary_ladder_slap_beating_flogging_noose() -> void:
	_noah_at("camp")
	_catch("yon")
	assert_eq(WorldState.noah_wounds, 0, "первый раз — подзатыльник")
	_catch("yon")
	assert_eq(WorldState.noah_wounds, 1, "второй — побои, полурана")
	assert_false(Catches.is_outcast())
	_catch("yon")
	assert_true(Catches.is_outcast(), "третий раз тот же — публичная порка, изгой")
	assert_eq(WorldState.noah_wounds, 1 + Combat.WOUND_HALVES)
	assert_false(LoopManager.has_pending_death())
	_catch("patrol_1")
	assert_true(LoopManager.has_pending_death(), "изгоя кто угодно — в петлю")
	World.step()
	assert_eq(str(Head.deaths[-1]["cause"]), "hanged")


func test_catches_by_different_people_do_not_add_up() -> void:
	_catch("yon")
	_catch("patrol_1")
	_catch("patrol_2")
	_catch("laska")
	assert_false(Catches.is_outcast(), "у каждого своя лесенка")
	assert_eq(WorldState.noah_wounds, 0)


func test_horst_flogs_at_once() -> void:
	_catch("horst")
	assert_true(Catches.is_outcast())
	assert_eq(WorldState.noah_wounds, Combat.WOUND_HALVES)


func test_sivy_has_his_own_rules() -> void:
	WorldState.flags["outcast"] = true
	_catch("sivy")
	assert_false(LoopManager.has_pending_death(), "Сивому плевать на порку: у него своё")
	assert_eq(WorldState.noah_wounds, Combat.WOUND_HALVES, "первый раз — рана")
	_catch("sivy")
	World.step()
	assert_eq(str(Head.deaths[-1]["cause"]), "beaten_sivy", "второй — забил")


func test_shchuka_takes_supper_and_knives_into_his_tent() -> void:
	_noah_at("camp")
	WorldState.items["knives"] = 4
	_catch("shchuka")
	assert_eq(int(WorldState.items["knives"]), 3, "забрал нож")
	assert_true(bool(WorldState.flags.get("no_supper", false)))
	var tent: Vector2i = Schedules.spots["mercs_tent"][0]
	var knives_there: int = 0
	for g: Variant in WorldState.ground:
		if Vector2i(int((g as Array)[0]), int((g as Array)[1])) == tent and str((g as Array)[2]) == "knife":
			knives_there += 1
	assert_eq(knives_there, 1, "нож лежит у него в палатке — можно стащить")
	Timeline.fire("supper_portion")
	assert_false(WorldState.has_item("supper_bowl"), "без ужина")
	Timeline.fire("supper_portion")
	assert_true(WorldState.has_item("supper_bowl"), "только один ужин")
	_catch("shchuka")
	assert_eq(int(WorldState.items["knives"]), 2)
	assert_eq(WorldState.noah_wounds, Combat.WOUND_HALVES, "второй раз — избил")
	WorldState.noah_wounds = 0
	_catch("shchuka")
	assert_eq(int(WorldState.items["knives"]), 1, "при порке — третий нож")
	assert_true(Catches.is_outcast())


# --- откуп -------------------------------------------------------------------------------

func test_bribe_with_wine_the_catch_does_not_count() -> void:
	Catches.interactive = true
	_noah_at("captain_tent")
	WorldState.give_item("wine_jug")
	_catch("patrol_1")
	assert_true(Catches.offer_open(), "берёт вино — спрашивают")
	var at: int = WorldState.step
	World.submit("move:20,20")
	World.step()
	assert_eq(WorldState.step, at, "пока не ответил, время стоит")
	assert_true(WorldState.path.is_empty(), "и другие команды не действуют")
	assert_true(WorldState.has_item("wine_jug"))
	World.submit("bribe:give")
	World.step()
	assert_false(Catches.offer_open())
	assert_false(WorldState.has_item("wine_jug"))
	assert_eq(int(WorldState.npcs["patrol_1"]["catches"]), 0, "поимка не считается")
	assert_eq(Perception.access_at(WorldState.noah_cell()), "allowed", "и всё равно выгнали")


func test_promise_then_pay_then_promise_again() -> void:
	Catches.interactive = true
	_catch("patrol_1")
	assert_eq(Catches.options().size(), 2, "вина нет: пообещать или принять наказание")
	World.submit("bribe:promise")
	World.step()
	assert_eq(int(WorldState.npc_state("patrol_1", "debt")), 1)
	assert_eq(int(WorldState.npcs["patrol_1"]["catches"]), 0)
	_catch("patrol_1")
	assert_false(Catches.offer_open(), "не отдал обещанное — не верят, и откупиться нечем")
	assert_eq(int(WorldState.npcs["patrol_1"]["catches"]), 1)
	# Отдал долг — снова можно обещать.
	WorldState.items["hands"] = ""  # поручение могло дать ношу в руки
	WorldState.give_item("wine_jug")
	_put("patrol_1", WorldState.noah_cell() + Vector2i(1, 0), 4)
	assert_true(_ids().has("b:pay:patrol_1"))
	World.submit("action:b:pay:patrol_1")
	World.step()
	assert_eq(int(WorldState.npc_state("patrol_1", "debt")), 0)
	assert_false(WorldState.has_item("wine_jug"))
	_catch("patrol_1")
	assert_true(Catches.offer_open())


## Ревью избыточности B4: Йон берёт любое вино, как все.
func test_yon_takes_any_wine() -> void:
	Catches.interactive = true
	WorldState.give_item("wine_jug")
	_catch("yon")
	var ids: Array[String] = []
	for o: Dictionary in Catches.options():
		ids.append(str(o["id"]))
	assert_true(ids.has("give"), "простое вино Йону годится")
	World.submit("bribe:refuse")
	World.step()
	assert_eq(int(WorldState.npcs["yon"]["catches"]), 2, "отказался — при обыске нашёл чужой кувшин: кража, ступень дальше")
	assert_false(WorldState.has_item("wine_jug"), "кувшин отобрали")


func test_horst_sivy_shchuka_take_no_bribes() -> void:
	Catches.interactive = true
	WorldState.give_item("wine_jug")
	for code: String in ["horst", "sivy", "shchuka"]:
		assert_false(Catches.takes_bribes(code), code)


func test_runs_and_snapshots_never_ask() -> void:
	WorldState.give_item("wine_jug")
	_catch("patrol_1")
	assert_false(Catches.offer_open(), "в прогонах поимка сразу по лесенке")


# --- доносчицы ----------------------------------------------------------------------------

## Часть дня, когда доносчица (не) закладывает, — по её расписанию в данных (snitch.parts).
func _snitch_part(code: String, wanted: bool) -> String:
	var parts: Array = ArcData.npcs()[code]["snitch"]["parts"]
	for p: String in Catches.DAY_PARTS:
		if parts.has(p) == wanted:
			return p
	return ""


## Шаг второго дня в середине части дня.
func _step_in(part: String) -> int:
	var hour: int = {"morning": 8, "noon": 14, "evening": 19, "night": 23, "deep_night": 3}[part]
	return Clock.time_to_step(2, hour, 30)


## Тот, кому доносят, рядом с доносчицей (не дальше Rules.NEAR_CELLS) и лицом от Ноя — сам его не видит.
func _target_near(snitch: String, target: String) -> bool:
	var at: Vector2i = WorldState.person_cell(snitch)
	for dx: int in range(-Rules.NEAR_CELLS, Rules.NEAR_CELLS + 1):
		for dy: int in range(-Rules.NEAR_CELLS, Rules.NEAR_CELLS + 1):
			var cell: Vector2i = at + Vector2i(dx, dy)
			if cell == at or cell == WorldState.noah_cell() or not World.is_walkable(cell):
				continue
			_put(target, cell, Rules.dir_towards(WorldState.noah_cell(), cell))
			if not Perception.can_see(target, "noah"):
				return true
	return false


## Тот же человек дальше Rules.NEAR_CELLS от доносчицы, лицом от Ноя.
func _target_far(snitch: String, target: String) -> bool:
	var at: Vector2i = WorldState.person_cell(snitch)
	for r: int in range(Rules.NEAR_CELLS + 1, Rules.NEAR_CELLS + 10):
		for d: Vector2i in WorldState.DIRS:
			var cell: Vector2i = at + d * r
			if not World.is_walkable(cell) or Rules.dist(cell, WorldState.noah_cell()) <= Rules.NEAR_CELLS:
				continue
			_put(target, cell, Rules.dir_towards(WorldState.noah_cell(), cell))
			if not Perception.can_see(target, "noah"):
				return true
	return false


## В демо — по расписанию из данных, без броска по зерну прохождения (ревью избыточности B3).
func test_snitch_tells_on_noah_by_her_schedule() -> void:
	_noah_at("captain_tent")
	assert_true(_watcher("lia"))
	assert_true(_target_near("lia", "yon"))
	var quiet: String = _snitch_part("lia", false)
	var tells: String = _snitch_part("lia", true)
	assert_ne(quiet, "")
	assert_ne(tells, "")
	WorldState.step = _step_in(quiet)
	for s: int in [1, 2, 3]:
		Head.playthrough_seed = s
		assert_false(Catches.snitches_now("lia"), "не её часть дня — молчит при любом зерне")
	Perception.on_step(WorldState.step)
	assert_eq(int(WorldState.npcs["yon"]["catches"]), 0, "промолчала")
	assert_eq(int(WorldState.npcs["lia"]["catches"]), 0, "сама не ловит")
	WorldState.step = _step_in(tells)
	assert_true(Catches.snitches_now("lia"))
	WorldState.npcs["lia"]["cooldown"] = 0
	Perception.on_step(WorldState.step)
	assert_eq(int(WorldState.npcs["yon"]["catches"]), 1, "заложила — поимка за Йона")


## Донос засчитывается, только если тот, кому донесли, рядом и на ногах (решение автора, аудит 11.12, М4).
func test_snitch_without_her_man_nearby_is_nothing() -> void:
	_noah_at("captain_tent")
	assert_true(_watcher("lia"))
	assert_true(_target_near("lia", "yon"))
	WorldState.step = _step_in(_snitch_part("lia", true))
	assert_true(Catches.snitches_now("lia"))
	var yon: Dictionary = WorldState.npcs["yon"]
	var near: Vector2i = WorldState.person_cell("yon")
	var tries: Array[String] = ["gone", "asleep", "far"]
	for how: String in tries:
		_put("yon", near, int(yon["dir"]))
		match how:
			"gone":
				yon["out"] = "gone"
			"asleep":
				(yon["states"] as Dictionary)["awake"] = 0
			"far":
				assert_true(_target_far("lia", "yon"))
		WorldState.npcs["lia"]["cooldown"] = 0
		Perception.on_step(WorldState.step)
		assert_eq(int(yon["catches"]), 0, "Йона нет рядом (%s) — донос ничего не даёт" % how)
		assert_eq(int(WorldState.npcs["lia"]["catches"]), 0)
	assert_eq(WorldState.noah_cell(), Schedules.spots["captain_tent"][0], "Ноя не выгоняли")


func test_a_bribed_snitch_keeps_quiet() -> void:
	WorldState.step = _step_in(_snitch_part("pia", true))
	assert_true(Catches.snitches_now("pia"))
	_put("pia", Vector2i(20, 20), 0)
	WorldState.noah_x = 21
	WorldState.noah_y = 20
	WorldState.give_item("wine_jug")
	assert_true(_ids().has("b:bribe:pia"))
	World.submit("action:b:bribe:pia")
	World.step()
	assert_false(WorldState.has_item("wine_jug"))
	assert_false(Catches.snitches_now("pia"), "взяла вино — молчит")


func test_playthrough_seed_survives_save() -> void:
	Head.playthrough_seed = 777
	var d: Dictionary = Head.to_dict()
	Head.playthrough_seed = 0
	Head.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_eq(Head.playthrough_seed, 777)


# --- все возможности сразу --------------------------------------------------------------

func test_no_set_points_tied_to_lives() -> void:
	# Под открытие глаголов точки не подбираются; есть только общее правило «вторая жизнь — в самую
	# раннюю точку» (ревью наград R4), без кода конкретной точки.
	for life: Variant in ArcData.set_points():
		assert_eq(str(ArcData.set_points()[life]), ReturnRules.EARLIEST)
