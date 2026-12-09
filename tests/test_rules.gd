extends GutTest
## Язык условий и последствий: разбор с проверкой кодов, проверка и применение.
## Коды берутся из данных арки, чтобы тест пережил смену заглушек.

var who: String
var other: String
var zone: String
var flag: String


func before_each() -> void:
	TestKit.reset()
	who = ArcData.npc_codes()[0]
	other = ArcData.npc_codes()[1]
	zone = str(ArcData.zones().keys()[0])
	flag = str(ArcData.declared_flags().keys()[0])


func _errors_for_condition(text: String) -> Array[String]:
	var errors: Array[String] = []
	Rules.compile_condition(text, "тест", errors)
	return errors


func _errors_for_effect(text: String) -> Array[String]:
	var errors: Array[String] = []
	Rules.compile_effect(text, "тест", errors)
	return errors


func _cond(text: String) -> Array[Dictionary]:
	var errors: Array[String] = []
	var out: Array[Dictionary] = Rules.compile_conditions([text], "тест", errors)
	assert_eq(errors, [] as Array[String], text)
	return out


func _eff(list: Array) -> Array[Dictionary]:
	var errors: Array[String] = []
	var out: Array[Dictionary] = Rules.compile_effects(list, "тест", errors)
	assert_eq(errors, [] as Array[String], str(list))
	return out


func test_valid_strings_compile() -> void:
	for text: String in ["flag:" + flag, "!flag:" + flag, "state:%s.drunk>=2" % who, "state:%s.mood==angry" % who,
			"at:%s,%s" % [who, zone], "at:noah,%s" % zone, "near:%s,noah" % who,
			"time:d1 19:00-d1 23:00", "count:witchcraft>=3"]:
		assert_eq(_errors_for_condition(text), [] as Array[String], text)
	for text: String in ["set:" + flag, "clear:" + flag, "state:%s.drunk+1" % who, "state:%s.mood=angry" % who,
			"count:witchcraft+1", "die:debug", "arc_end:averted"]:
		assert_eq(_errors_for_effect(text), [] as Array[String], text)


func test_typos_are_load_errors() -> void:
	for text: String in ["flag:no_such_flag", "state:nobody.drunk>=1", "state:%s.drnk>=1" % who,
			"state:%s.drunk>=7" % who, "state:%s.mood>=angry" % who, "state:%s.mood==happy" % who,
			"at:%s,no_such_zone" % who, "near:%s,nobody" % who, "time:d1 23:00-d1 19:00",
			"count:no_such_counter>=1", "fact:no_such_fact", "item:no_such_item", "verb:fly", "daypart:teatime",
			"object:no_such_object==ok", "skill:juggling>=1", "weather:rain", "state:noah.drunk>=1"]:
		assert_eq(_errors_for_condition(text).size(), 1, text)
	for text: String in ["set:no_such_flag", "state:%s.mood+1" % who, "state:%s.drunk=9" % who,
			"event:no_such_event", "event_in:0,arc_resolve", "die:no_such_death", "arc_end:", "teleport:x",
			"learn:no_such_fact", "item_give:no_such_item", "start_combat:no_such_combat"]:
		assert_eq(_errors_for_effect(text).size(), 1, text)


func test_flags() -> void:
	assert_false(World.check(_cond("flag:" + flag)))
	assert_true(World.check(_cond("!flag:" + flag)))
	World.apply(_eff(["set:" + flag]))
	assert_true(World.check(_cond("flag:" + flag)))
	World.apply(_eff(["clear:" + flag]))
	assert_false(World.check(_cond("flag:" + flag)))


func test_states_add_clamp_and_set() -> void:
	World.apply(_eff(["state:%s.drunk+1" % who, "state:%s.drunk+1" % who, "state:%s.drunk+1" % who]))
	assert_eq(WorldState.npc_state(who, "drunk"), 2, "не выше 2")
	assert_true(World.check(_cond("state:%s.drunk>=2" % who)))
	World.apply(_eff(["state:%s.drunk-5" % who]))
	assert_eq(WorldState.npc_state(who, "drunk"), 0, "не ниже 0")
	World.apply(_eff(["state:%s.mood=angry" % who]))
	assert_true(World.check(_cond("state:%s.mood==angry" % who)))
	assert_false(World.check(_cond("state:%s.mood!=angry" % who)))
	assert_eq(WorldState.npc_state(other, "mood"), "calm", "у другого не меняется")


func test_at_and_near() -> void:
	var rect: Rect2i = Rules.ctx()["zone_rects"][zone]
	WorldState.npcs[who]["x"] = rect.position.x
	WorldState.npcs[who]["y"] = rect.position.y
	assert_true(World.check(_cond("at:%s,%s" % [who, zone])))
	WorldState.npcs[who]["x"] = rect.position.x - 1
	assert_false(World.check(_cond("at:%s,%s" % [who, zone])))
	WorldState.noah_x = int(WorldState.npcs[who]["x"]) + Rules.NEAR_CELLS
	WorldState.noah_y = int(WorldState.npcs[who]["y"]) - Rules.NEAR_CELLS
	assert_true(World.check(_cond("near:%s,noah" % who)))
	WorldState.noah_x += 1
	assert_false(World.check(_cond("near:noah,%s" % who)))


func test_time_window_is_half_open() -> void:
	var c: Array[Dictionary] = _cond("time:d1 19:00-d1 19:01")
	WorldState.step = Clock.time_to_step(1, 19, 0) - 1
	assert_false(World.check(c))
	WorldState.step += 1
	assert_true(World.check(c))
	WorldState.step += Clock.STEPS_PER_MINUTE - 1
	assert_true(World.check(c))
	WorldState.step += 1
	assert_false(World.check(c))


func test_counters() -> void:
	World.apply(_eff(["count:witchcraft+2", "count:witchcraft+1"]))
	assert_eq(WorldState.witchcraft, 3)
	assert_true(World.check(_cond("count:witchcraft>=3")))
	World.apply(_eff(["count:witchcraft-1"]))
	assert_false(World.check(_cond("count:witchcraft>=3")))
	World.apply(_eff(["count:witchcraft=0"]))
	assert_eq(WorldState.witchcraft, 0)


func test_die_effect_kills_at_end_of_step() -> void:
	World.apply(_eff(["die:debug"]))
	assert_eq(Head.life, 1, "до конца шага Ной жив")
	World.step()
	assert_eq(Head.life, 2)
	assert_eq(Head.deaths[0]["cause"], "debug")


func test_arc_end_stops_the_world() -> void:
	World.apply(_eff(["arc_end:averted"]))
	assert_eq(WorldState.arc_outcome, "averted")
	var s: int = WorldState.step
	assert_eq(Clock.advance(10), 0)
	World.step()
	assert_eq(WorldState.step, s)
