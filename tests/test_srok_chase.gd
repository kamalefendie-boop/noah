extends GutTest
## Арка «Срок», четверг и пятница (#628): кого заберут в ночь поминок и куда уведёт след, решает мир;
## каждое обличье достижимо, знание из прошлой жизни меняет ход.

const ARC: Dictionary = {"id": "srok", "dir": "res://data/srok/", "title": "Срок (проба)"}


func before_each() -> void:
	TestKit.reset()
	ArcData.arcs_override = [ARC.duplicate()]
	ArcData.overlay = {"troubles.json": {}}  # проверяем сюжет: беды (test_srok_troubles) приходят поверх него
	ArcData.clear_cache()
	ArcData.use_arc("srok")
	Snapshots.clear()
	World.reset()
	Recorder.reset()
	LoopManager.reset(TestKit.SAVE_PATH)
	var first: String = ArcData.first_point_id()
	Head.new_game(12345, first)
	WorldState.restore(Snapshots.for_point(first))
	Recorder.start_life()
	Knowledge.update_leads()


func after_all() -> void:
	_worlds = {}
	ArcData.arcs_override = []
	ArcData.clear_cache()
	TestKit.reset()


func _to(day: int, hour: int, minute: int = 0) -> void:
	var goal: int = Clock.time_to_step(day, hour, minute)
	while WorldState.step < goal and WorldState.arc_outcome == "":
		var was: int = WorldState.step
		World.advance(mini(80, goal - WorldState.step))
		if WorldState.step == was:
			fail_test("время встало")
			return


## Ной выспался и стоит на клетке: тест проверяет историю, а не усталость.
func _put(cell: Vector2i) -> void:
	World.apply("wake")
	WorldState.noah_woke_at = WorldState.step
	WorldState.noah_fed_at = WorldState.step
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y


func _flag(code: String) -> bool:
	return World.check("flag:" + code)


## Ной делает это сам, кнопкой: действие доступно на месте и меняет мир.
func _do(cell: Vector2i, id: String) -> void:
	_put(cell)
	World.advance(2)
	World.submit("action:" + id)
	World.advance(60)


func _talk(who: String, words: Array[String], did: String = "") -> void:
	var n: Dictionary = WorldState.npcs[who]
	_put(Vector2i(int(n["x"]) + 1, int(n["y"])))
	World.advance(1)
	World.submit("talk:" + (did if did != "" else who))
	World.advance(2)
	for w: String in words:
		World.submit("say:" + w)
		World.advance(2)
	for i: int in 8:  # дослушать до конца: пока разговор открыт, время стоит
		if not Dialogues.is_open():
			return
		World.submit("say:" + str(Dialogues.options()[0]["id"]))
		World.advance(2)
	fail_test("разговор не кончился: " + who)



## Мир без Ноя, один раз на весь файл: шаг -> снимок. Прогон дня долгий, а начало у проверок общее.
static var _worlds: Dictionary = {}


## Четверг (и дальше), в который Ной ни во что не вмешивался.
func _thursday(hour: int, minute: int = 0, day: int = 4) -> void:
	var goal: int = Clock.time_to_step(day, hour, minute)
	var from: int = -1
	for s: int in _worlds:
		if s <= goal and s > from:
			from = s
	WorldState.restore(_worlds[from] if from >= 0 else Snapshots.for_point("rp4"))
	Recorder.start_life()
	_to(day, hour, minute)
	_worlds[goal] = WorldState.snapshot()


func _out(who: String) -> String:
	return str(WorldState.npcs[who]["out"])


func test_without_noah_the_lonely_one_is_taken_and_the_false_trail_wins() -> void:
	_thursday(14, 40)
	assert_true(_flag("buried") and World.check("at:horst,graves"), "часовых хоронят")
	_to(4, 20, 45)
	assert_true(_flag("veronika_alone"), "лента среды выгнала Веронику")
	_to(4, 21, 30)
	assert_true(_flag("diter_out"), "Дитер проговорился")
	_to(4, 22, 40)
	assert_true(_flag("ulrich_beaten"), "Сивый был у телеги")
	_to(4, 23, 30)
	assert_eq(_out("veronika"), "captive")
	assert_eq(_out("pia") + _out("diter"), "", "берут одного")
	_to(5, 7, 30)
	assert_true(_flag("party_on"))
	assert_true(World.check("at:veronika,lair_cage"), "она на стоянке, а не идёт через лес")
	_to(5, 9, 30)
	assert_true(World.check("at:shchuka,trail_fork"), "Щука у развилки")
	_to(5, 11, 30)
	assert_true(_flag("false_proof") and World.check("at:shchuka,false_end"), "лоскут увёл к деревне")
	_to(5, 17, 20)
	assert_true(_flag("party_back"))
	_to(6, 1)
	assert_eq(WorldState.arc_outcome, "false")


func test_someone_else_is_alone_when_veronika_has_a_roof() -> void:
	_thursday(20, 45)
	_talk("hilda", ["s_hilda_veronika", "s_hilda_dark"] as Array[String])
	assert_true(_flag("veronika_safe"))
	_to(4, 23, 30)
	assert_eq(_out("veronika"), "")
	assert_eq(_out("diter"), "dead", "один у брода остался Дитер")


func test_wet_diter_says_nothing_then_pia_is_the_one() -> void:
	_thursday(20, 40)
	World.apply("set:veronika_safe")
	_to(4, 20, 55)
	_do(Vector2i(int(WorldState.npcs["diter"]["x"]), int(WorldState.npcs["diter"]["y"]) + 1), "spill_mug")
	assert_true(_flag("diter_kept"), "кружка опрокинута")
	_to(4, 23, 30)
	assert_false(_flag("diter_out"))
	assert_eq(_out("diter"), "")
	assert_eq(_out("pia"), "captive", "одна ушла на опушку Пия")


func test_sober_shchuka_loses_nobody() -> void:
	_thursday(19, 40)
	Knowledge.learn("whistle_copied")
	_talk("shchuka", ["s_shchuka_whistle"] as Array[String])
	assert_true(_flag("shchuka_watches"))
	_to(5, 7, 30)
	assert_true(_flag("nobody_taken") and _flag("party_on"))
	assert_eq(_out("veronika") + _out("diter") + _out("pia"), "")


func test_alone_in_the_dark_noah_dies() -> void:
	_thursday(23, 0)
	_put(Vector2i(69, 66))
	var before: int = Head.deaths.size()
	World.advance(120)
	assert_eq(Head.deaths.size(), before + 1)
	assert_eq(str(Head.last_death()["cause"]), "feast_night")


func test_bush_shows_whom_they_choose() -> void:
	_thursday(23, 0)
	_put(Vector2i(62, 71))
	_to(4, 23, 15)
	assert_true(World.check("fact:feast_taken"))


func test_horst_calls_sivy_off() -> void:
	_thursday(22, 5)
	assert_true(_flag("sivy_at_cart"), "Сивый у телеги")
	Knowledge.learn("sivy_at_cart")
	_talk("horst", ["s_horst_sivy"] as Array[String])
	_to(4, 22, 40)
	assert_true(_flag("ulrich_guarded") and not _flag("ulrich_beaten"))


func test_untied_ulrich_goes_home() -> void:
	_thursday(19, 0)
	_do(Vector2i(int(WorldState.npcs["ulrich"]["x"]), int(WorldState.npcs["ulrich"]["y"]) + 1), "untie_ulrich")
	assert_true(_flag("ulrich_fled") and not _flag("ulrich_bound"))
	_to(4, 22, 30)
	assert_true(World.check("at:ulrich,far_bank"), "ушёл за брод")
	assert_false(_flag("ulrich_beaten"))


## Ной сам: рассмотрел лоскут, сказал Щуке, прополз стороной, развязал — и она говорит при всех.
func test_noah_brings_the_living_one_home() -> void:
	_thursday(9, 10, 5)
	_do(Vector2i(47, 46), "look_rag")
	assert_true(World.check("fact:rag_tied"), "лоскут привязан")
	_talk("shchuka", ["s_shchuka_rag"] as Array[String])
	_to(5, 10, 50)
	assert_true(World.check("at:shchuka,lair_rim"), "Щука над стоянкой")
	_put(Vector2i(43, 40))
	World.advance(4)
	assert_true(_flag("lair_known"))
	assert_eq(WorldState.combat.size(), 0, "их не заметили")
	assert_eq(str(WorldState.quiet_combat.get("id", "")), "lair", "гоблины у огня видны")
	World.submit("sneak:on")
	for goal: String in ["40,44", "21,44", "18,35"]:
		World.submit("move:" + goal)
		World.advance(8)
		while not WorldState.path.is_empty() and WorldState.combat.is_empty():
			World.advance(8)
		assert_eq(WorldState.combat.size(), 0, "дошёл тихо до " + goal)
	assert_lt(WorldState.step, Clock.time_to_step(5, 13, 0), "ползком успевает до налёта")
	World.submit("action:cut_captive")
	World.advance(8)
	while WorldState.busy_action != "" and WorldState.combat.is_empty():
		World.advance(8)
	World.advance(24)
	assert_true(_flag("captive_free") and World.check("fact:girls_alive"))
	_to(5, 17, 20)
	assert_eq(WorldState.combat.size(), 0, "ушла незаметно")
	assert_true(_flag("living_word") and World.check("at:veronika,yard"))
	_put(Vector2i(66, 98))  # в темноте у стоянки не ждут
	_to(6, 1)
	assert_eq(WorldState.arc_outcome, "alive")


func test_straight_way_wakes_the_lair_and_shchuka_joins() -> void:
	_thursday(9, 10, 5)
	World.apply("set:true_trail")
	_to(5, 10, 50)
	_put(Vector2i(43, 40))
	World.advance(4)
	World.submit("move:27,31")
	World.advance(300)
	assert_eq(str(WorldState.combat.get("id", "")), "lair", "прямо пройти нельзя")
	assert_true((WorldState.combat["units"] as Dictionary).has("shchuka"), "Щука рядом")


func test_scarf_can_be_held_in_hands() -> void:
	_thursday(10, 30, 5)
	_put(Vector2i(37, 21))
	World.advance(2)
	assert_eq(str(WorldState.quiet_combat.get("id", "")), "lair_alone", "Ной тут один")
	_do(Vector2i(37, 21), "take_scarf")
	assert_true(World.check("item:greta_scarf") and World.check("fact:greta_was_here"))
	assert_false(_flag("lair_done"), "она ещё там")
	_to(5, 19, 30)
	_do(Vector2i(int(WorldState.npcs["ulrich"]["x"]), int(WorldState.npcs["ulrich"]["y"]) + 1), "scarf_ulrich")
	assert_true(_flag("scarf_ulrich"))
	_to(6, 1)
	assert_eq(WorldState.arc_outcome, "thing", "платок сильнее рукава")


## Среда, прожитая иначе, меняет пятницу: свободный Ульрих сам видит чужой узел.
func test_free_ulrich_sees_the_knot() -> void:
	_to(1, 21)
	World.apply("object:watch_wine=watered")
	_to(4, 12)
	World.apply("trust:ulrich+3")
	_to(4, 19, 30)
	assert_true(_flag("feast_on") and not _flag("buried"), "хоронить некого — пьют за живых")
	_to(5, 10, 30)
	assert_true(_flag("true_trail") and not _flag("false_trail"))
	assert_true(World.check("at:ulrich,lair_rim") or World.check("near:ulrich,shchuka"), "идёт с отрядом")
	_to(6, 1)
	assert_eq(WorldState.arc_outcome, "alive", "отбили без Ноя")


func test_laska_keeps_a_debt() -> void:
	_thursday(17)
	Knowledge.learn("laska_packs")
	_talk("laska", ["s_laska_linen", "s_laska_nothing"] as Array[String])
	assert_true(_flag("laska_owes"))


func test_sister_gives_bread_and_asks_about_the_hood() -> void:
	_thursday(11)
	assert_true(World.check("at:village_woman,ford"))
	_talk("village_woman", ["s_sister_what", "s_sister_take", "s_sister_all"] as Array[String], "sister")
	assert_true(_flag("sister_gave") and not _flag("sister_knows"))
	_talk("ulrich", ["s_ulrich_bread"] as Array[String])
	assert_true(_flag("bread_given"))


## Два часа дня: Ной рядом — Щука ведёт всех, и это настоящий бой, а не строка в журнале.
func test_at_two_everyone_goes_in() -> void:
	_thursday(9, 10, 5)
	World.apply("set:true_trail")
	_to(5, 13, 50)
	_put(Vector2i(43, 40))
	World.advance(4)
	_to(5, 14, 1)
	assert_true(_flag("raid_on"), "Щука ждать не стал")
	for i: int in 60:
		if not WorldState.combat.is_empty():
			break
		World.advance(8)
	assert_eq(str(WorldState.combat.get("id", "")), "lair", "начался бой")
	assert_true((WorldState.combat["units"] as Dictionary).has("gans") or (WorldState.combat["units"] as Dictionary).has("diter") \
			or (WorldState.combat["units"] as Dictionary).has("patrol_1") or (WorldState.combat["units"] as Dictionary).has("shchuka"))


## Налёт до первого хода Ноя (#719): высмотрел стоянку с края, потом отполз на cell.
func _raid(cell: Vector2i) -> Dictionary:
	_thursday(9, 10, 5)
	World.apply("set:true_trail")
	_to(5, 13, 50)
	_put(Vector2i(43, 40))
	World.advance(4)
	_put(cell)
	_to(5, 14, 1)
	for i: int in 60:
		if not WorldState.combat.is_empty():
			break
		World.advance(8)
	assert_eq(str(WorldState.combat.get("id", "")), "lair", "налёт начался")
	assert_eq(CombatCaptive.who(WorldState.combat), "veronika", "она на поле")
	return WorldState.combat


func _raid_turn() -> void:
	var was: int = int(WorldState.combat["turn"])
	for i: int in 300:
		if not Combat.is_active() or int(WorldState.combat["turn"]) != was or not Head.deaths.is_empty():
			return
		if str(WorldState.combat["phase"]) == "blow":
			World.submit("cdodge:no")
		elif Combat.is_noah_turn():
			World.submit("cend")
		World.step()


## Весь ход Ноя — к клетке goal: шаги, рывок и снова шаги.
func _run_to(c: Dictionary, goal: Vector2i) -> void:
	for i: int in 3:
		var best: Vector2i = CombatGrid.noah(c)
		for cell: Vector2i in CombatNoah.noah_reach():
			if Rules.dist(cell, goal) < Rules.dist(best, goal):
				best = cell
		if best != CombatGrid.noah(c):
			World.submit("cmove:%d,%d" % [best.x, best.y])
			World.step()
		if not Combat.is_noah_turn() or CombatGrid.noah(c) == goal or CombatForce.dashes(c) == 0:
			return
		World.submit("cdash")
		World.step()


## Пока свои держат гоблинов, Ной срезает верёвки: она на воле, хотя бой ещё идёт.
func test_noah_cuts_her_loose_while_the_others_fight() -> void:
	var c: Dictionary = _raid(Vector2i(21, 40))
	for i: int in 3:
		_run_to(c, CombatGrid.from_world(Vector2i(18, 34), c))
		if Combat.is_noah_turn():
			World.submit("cuse:lair_ropes,cut")
			World.step()
		if not CombatCaptive.bound(c, "veronika"):
			break
		_raid_turn()
	assert_false(CombatCaptive.bound(c, "veronika"), "верёвки срезаны")
	_raid_turn()
	assert_true(_flag("captive_free") and not _flag("captive_lost"))
	assert_true(Combat.is_active(), "а бой ещё идёт")


func _wait_on_rim(cell: Vector2i) -> Dictionary:
	var c: Dictionary = _raid(cell)
	assert_true(Grid.is_walkable(cell) and Rules.in_zone(cell, "lair_rim"))
	var carried := false
	for i: int in 14:
		if not Combat.is_active():
			break
		_raid_turn()
		carried = carried or str(c["units"]["veronika"]["out"]) == "carried"
	assert_true(carried, "Ной не вмешивался, пленницу схватили")
	return c


## Ной лежит на краю и ждёт: стоянку возьмут, но её за это время уволокут.
func test_waiting_out_the_raid_loses_her() -> void:
	var c: Dictionary = _wait_on_rim(Vector2i(43, 39))
	assert_eq(str(c["units"]["veronika"]["out"]), "abducted")
	assert_true(_flag("captive_lost") and not _flag("captive_free"))


## При прежней позиции Ноя после обхода валуна (#722) отряд успевает за похитителем.
func test_waiting_one_cell_south_the_party_catches_the_abductor() -> void:
	var c: Dictionary = _wait_on_rim(Vector2i(43, 40))
	assert_eq(str(c["units"]["veronika"]["out"]), "")
	assert_true(_flag("captive_free") and not _flag("captive_lost"))


## Ной остался в лагере, а след настоящий: без Ульриха стоянку не взять, пленницу уводят.
func test_party_without_noah_loses_her() -> void:
	_thursday(9, 10, 5)
	World.apply("set:true_trail")
	_to(5, 17, 20)
	assert_true(_flag("captive_lost") and _flag("lair_known") and not _flag("lair_beaten"))
	assert_eq(_out("veronika"), "captive")


## Мысли Ноя приходят на месте: у огня, где все пьяны, и пока Дитер решается.
func test_noah_notices_what_the_camp_does_not() -> void:
	_thursday(20, 40)
	_put(Vector2i(int(Schedules.spots["campfire"][4].x), int(Schedules.spots["campfire"][4].y)))
	_to(4, 20, 55)
	assert_true(WorldState.fired_once.has("feast_dead"), "на опушке никого")
	assert_true(WorldState.fired_once.has("quarrel_noah"), "Дитер вот-вот скажет")


## Щука погиб в лесу — вечером он не докладывает: об этом говорят другие.
func test_dead_shchuka_reports_nothing() -> void:
	_thursday(9, 10, 5)
	World.apply("set:true_trail")
	_to(5, 13, 0)
	World.apply("event:lair_won")
	World.apply("out:shchuka=dead")
	watch_signals(Timeline)
	_to(5, 17, 20)
	assert_true(_flag("party_back"))
	var said: Array = []
	for i: int in get_signal_emit_count(Timeline, "fired"):
		said.append(str(get_signal_parameters(Timeline, "fired", i)[0]))
	assert_has(said, "home_no_shchuka")
	assert_does_not_have(said, "home_won")


## Развязанную верёвку утром находят.
func test_untied_rope_is_found() -> void:
	_thursday(23, 55)
	World.apply("clear:ulrich_bound")
	World.apply("set:ulrich_fled")
	var was: int = WorldState.counter("camp_suspicion")
	_to(5, 7, 5)
	assert_eq(WorldState.counter("camp_suspicion"), was + 2)
