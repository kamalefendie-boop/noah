extends GutTest
## Арка «Срок», проба на два дня (#566): каждое обличье ночи и переговоров случается от состояния мира,
## знание из прошлой жизни меняет ход, приказ вечером смертелен для незнающего.

const ARC: Dictionary = {"id": "srok", "dir": "res://data/srok/", "title": "Срок (проба)"}


func before_each() -> void:
	TestKit.reset()
	ArcData.arcs_override = [ARC.duplicate()]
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


func test_data_is_clean() -> void:
	assert_eq(World.read_arc(), [] as Array[String])


func test_without_noah_both_guards_die_and_sickle_lies_twice() -> void:
	_to(3, 12, 30)
	assert_eq(str(WorldState.npcs["gans"]["out"]), "dead", "проиграл смену")
	assert_eq(str(WorldState.npcs["patrol_2"]["out"]), "dead")
	assert_eq(str(WorldState.npcs["diter"]["out"]), "")
	assert_true(_flag("horst_sickle") and _flag("ulrich_bound"), "серп у Хорста, Ульрих связан")
	_to(3, 14)
	assert_true(World.check("at:ulrich,cart"), "сидит у телеги")
	_to(4, 1)
	assert_true(_flag("diter_took"), "висельника снял Дитер")


func test_late_errand_to_the_edge_kills() -> void:
	_to(1, 22, 30)
	_put(Vector2i(69, 66))
	var before: int = Head.deaths.size()
	World.advance(120)
	assert_eq(Head.deaths.size(), before + 1, "пришёл за кувшином — умер")
	assert_eq(str(Head.last_death()["cause"]), "edge_night")
	assert_eq(str(WorldState.npcs["gans"]["out"]), "", "Ганс снова жив")


func test_bush_shows_who_came_and_who_put_the_sickle() -> void:
	_to(1, 22, 30)
	_put(Vector2i(62, 71))
	_to(1, 23, 5)
	assert_true(World.check("fact:not_people"), "видел, что не люди")
	assert_true(World.check("fact:sickle_planted"), "видел, как кладут серп")


func test_dice_decide_who_dies() -> void:
	_to(1, 19, 50)
	assert_true(_flag("dice_on"), "играют")
	World.apply("set:dice_nudged")
	_to(4, 0)
	assert_eq(str(WorldState.npcs["diter"]["out"]), "dead")
	assert_eq(str(WorldState.npcs["gans"]["out"]), "")
	assert_true(_flag("hanged_gone") and not _flag("diter_took"), "Дитера нет — висельника снимает родня")


func test_sober_guard_holds_and_village_sees_the_body() -> void:
	_to(1, 21)
	World.apply("object:watch_wine=watered")
	_to(3, 13)
	assert_eq(str(WorldState.npcs["gans"]["out"]), "")
	assert_true(_flag("goblin_body") and _flag("ulrich_free") and not _flag("ulrich_bound"))
	_to(4, 1)
	assert_eq(WorldState.arc_outcome, "truth")


func test_hidden_sickle_leaves_nobody_to_blame() -> void:
	_to(2, 1)
	World.apply("object:edge_sickle=taken")
	World.apply("item_give:sickle")
	_to(3, 12, 30)
	assert_false(_flag("horst_sickle") or _flag("ulrich_bound"))
	assert_true(_flag("ulrich_free"), "Ульрих остался искать сам")


func test_shchuka_guards_the_edge_when_told() -> void:
	_to(1, 20)
	World.apply("set:shchuka_on_edge")
	_to(1, 23)
	assert_true(_flag("watch_saved"))
	assert_true(World.check("at:shchuka,forest_edge"))


func test_everyone_reaches_the_talk() -> void:
	_to(3, 12, 4)
	for who: String in ["horst", "sivy", "ulrich", "villager_1", "village_woman", "elder"]:
		assert_true(World.check("at:%s,parley" % who), who + " у брода")
	_to(3, 12, 20)
	assert_false(World.check("at:shchuka,parley"), "Щука ушёл до полудня")


## Ной делает это сам, кнопкой: действие доступно на месте и меняет мир.
func _do(cell: Vector2i, id: String) -> void:
	_put(cell)
	World.advance(2)
	World.submit("action:" + id)
	World.advance(60)


func test_player_can_do_it_with_his_own_hands() -> void:
	_to(1, 19, 48)
	_do(Vector2i(int(WorldState.npcs["gans"]["x"]) + 1, int(WorldState.npcs["gans"]["y"])), "nudge_dice")
	assert_true(_flag("dice_nudged"), "толкнул бочонок")
	_to(1, 20, 55)
	_do(Vector2i(65, 98), "water_wine")
	assert_true(World.check("object:watch_wine==watered"), "разбавил вино")
	_to(2, 17, 15)
	World.apply("set:boots_asked")
	_do(Vector2i(83, 101), "boots_day")
	assert_true(_flag("boots_gone") and _flag("boots_seen"), "сапоги сняты на виду")


func test_sickle_goes_from_grass_to_its_father() -> void:
	_to(1, 23, 30)
	_do(Vector2i(69, 66), "take_sickle")
	assert_true(World.check("item:sickle"), "серп у Ноя")
	_to(3, 13, 45)
	assert_true(_flag("ulrich_free"))
	_do(Vector2i(int(WorldState.npcs["ulrich"]["x"]), int(WorldState.npcs["ulrich"]["y"]) + 1), "sickle_ulrich")
	assert_false(World.check("item:sickle"))
	assert_true(World.check("fact:sickle_is_greta"), "Ульрих узнал серп")


func test_knowing_noah_wakes_the_camp() -> void:
	Knowledge.learn("not_people")
	_to(1, 22, 10)
	_do(Vector2i(65, 98), "bang_pot")
	assert_true(_flag("edge_alarm"))
	_to(1, 23)
	assert_true(_flag("watch_saved") and not _flag("edge_dead"))


## Новичок слышит приказ, идёт к дозору своими ногами — и это первая смерть; утром Хильда уже рядом.
func test_obedient_newcomer_walks_into_the_first_death() -> void:
	_to(1, 22, 5)
	_put(Vector2i(71, 89))
	_to(1, 22, 16)
	assert_true(_flag("jug_asked"), "Йон послал за кувшином")
	assert_true(Orders.open_texts().any(func(t: String) -> bool: return t.contains("кувшин")), "приказ виден как задача")
	World.submit("move:69,66")
	for i: int in 60:
		World.advance(8)
		if not Head.deaths.is_empty():
			break
		if i == 40:
			World.submit("action:take_jug")
	assert_eq(Head.deaths.size(), 1)
	assert_eq(str(Head.last_death()["cause"]), "edge_night")
	assert_eq(int(Clock.step_to_time(WorldState.step)["day"]), 1)
	World.advance(40)
	assert_true(WorldState.fired_once.has("hilda_hears_names"), "память окупается в первое же утро")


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


func test_words_from_the_past_life_save_the_guard() -> void:
	Head.deaths.append({"cause": "edge_night", "arc": Head.arc, "step": 0, "x": 69, "y": 66})
	Knowledge.learn("not_people")
	_to(1, 16, 20)
	_talk("gans", ["s_gans_dont", "s_gans_goblins"] as Array[String])
	assert_true(_flag("watch_sober"), "Ганс пить не станет")
	_to(1, 23)
	assert_true(_flag("watch_saved"))


func test_sister_makes_shchuka_listen() -> void:
	Head.deaths.append({"cause": "edge_night", "arc": Head.arc, "step": 0, "x": 69, "y": 66})
	Knowledge.learn("shchuka_sister")
	Knowledge.learn("goblins_many")
	_to(1, 16, 40)
	_talk("shchuka", ["s_shchuka_sister", "s_shchuka_keep"] as Array[String])
	assert_true(_flag("shchuka_trusts"))
	_talk("shchuka", ["s_shchuka_night", "s_shchuka_tracks"] as Array[String])
	assert_true(_flag("shchuka_on_edge"), "сядет на опушке сам")


## Два знания из разных жизней складываются: Ульрих приходит к переговорам, уже зная правду.
func test_night_talk_turns_the_parley() -> void:
	Knowledge.learn("sickle_is_greta")
	Knowledge.learn("sickle_planted")
	_to(2, 23)
	assert_true(_flag("ulrich_night"))
	_talk("ulrich", ["s_ulrich_n_warn", "s_ulrich_n_tell"] as Array[String], "ulrich_night")
	assert_true(_flag("ulrich_warned"))
	_to(3, 12, 30)
	assert_true(_flag("horst_sickle") and _flag("ulrich_free") and not _flag("ulrich_bound"))
	_to(4, 1)
	assert_eq(WorldState.arc_outcome, "word")


func test_tuesday_finds_the_bodies_and_keeps_going() -> void:
	_to(2, 7)
	assert_true(_flag("horst_sickle"), "серп у Хорста с утра")
	_to(2, 21)
	assert_true(_flag("treasury_counted"), "казну посчитали")
	assert_true(_flag("torches_ready"), "смолу варят")


func test_talks_of_the_third_day_are_heard_in_their_places() -> void:
	_to(3, 17)
	for id: String in ["s_sivy_wants_ulrich_1", "s_laska_offer_1", "s_graves_1", "s_tracks_talk_1"]:
		assert_true(Timeline.events.values().any(func(e: Dictionary) -> bool:
			return (e["lines"] as Array).any(func(l: Dictionary) -> bool: return str(l["id"]) == id)), id)
	assert_true(_flag("ulrich_bound") and World.check("at:laska,captain_tent") and World.check("at:horst,captain_tent"))
