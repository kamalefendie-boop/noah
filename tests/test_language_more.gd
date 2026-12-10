extends GutTest
## Язык условий: «ИЛИ», выбывшие люди, состояние Ноя, варианты мира, наследие, память дара.


func before_each() -> void:
	TestKit.reset()


func _c(list: Array) -> Array[Dictionary]:
	var errors: Array[String] = []
	var out: Array[Dictionary] = Rules.compile_conditions(list, "тест", errors)
	assert_eq(errors, [] as Array[String], str(list))
	return out


func _e(list: Array) -> Array[Dictionary]:
	var errors: Array[String] = []
	var out: Array[Dictionary] = Rules.compile_effects(list, "тест", errors)
	assert_eq(errors, [] as Array[String], str(list))
	return out


func _is_error(text: String, effect: bool = false) -> void:
	var errors: Array[String] = []
	if effect:
		Rules.compile_effects([text], "тест", errors)
	else:
		Rules.compile_conditions([text], "тест", errors)
	assert_false(errors.is_empty(), "должно быть ошибкой: " + text)


func test_any_and_atleast() -> void:
	WorldState.flags["coins_planted"] = true
	assert_true(World.check(_c(["any:flag:massacre|flag:coins_planted"])))
	assert_false(World.check(_c(["any:flag:massacre|flag:crisis_averted"])))
	assert_true(World.check(_c(["!any:flag:massacre|flag:crisis_averted"])))
	assert_true(World.check(_c(["atleast:2:flag:coins_planted|!flag:massacre|flag:crisis_averted"])))
	assert_false(World.check(_c(["atleast:3:flag:coins_planted|!flag:massacre|flag:crisis_averted"])))
	assert_true(World.check(_c(["any:object:lantern_post==lit|item:coins"])), "внутри — любые условия")


func test_or_typos_are_load_errors() -> void:
	_is_error("any:flag:no_such|flag:massacre")
	_is_error("any:flag:massacre")
	_is_error("any:flag:massacre|")
	_is_error("atleast:3:flag:massacre|flag:crisis_averted")
	_is_error("atleast:x:flag:massacre|flag:crisis_averted")


func test_out_effect_and_condition() -> void:
	var who: String = ArcData.npc_codes()[0]
	assert_true(World.check(_c(["!out:" + who])))
	World.apply(_e(["out:%s=dead" % who]))
	assert_true(World.check(_c(["out:" + who, "out:%s==dead" % who, "out:%s!=gone" % who])))
	World.apply(_e(["out:%s=" % who]))
	assert_true(World.check(_c(["!out:" + who])), "out:кто= — вернулся")
	_is_error("out:%s==asleep" % who)
	_is_error("out:noah")
	_is_error("out:%s=asleep" % who, true)
	_is_error("out:noah=dead", true)


func test_noah_state_conditions() -> void:
	Head.stress = 0
	assert_true(World.check(_c(["stage==normal", "!cracked", "lives==1"])))
	Head.stress = 14
	assert_true(World.check(_c(["stage>=nightmares", "stage<edge", "stage>tremor"])))
	Head.cracked = true
	Head.life = 12
	assert_true(World.check(_c(["cracked", "lives>=10"])))
	_is_error("stage>=panic")
	_is_error("lives>=many")


func test_variant_condition_reads_head() -> void:
	TestKit.two_variants()
	Head.variants = {"watch_mood": "drunk"}
	assert_true(World.check(_c(["variant:watch_mood==drunk"])))
	Head.variants = {"watch_mood": "calm"}
	assert_true(World.check(_c(["variant:watch_mood!=drunk"])))
	_is_error("variant:no_such==x")
	_is_error("variant:watch_mood==sober")


func test_legacy_and_gift() -> void:
	# В первой арке наследия нет: брать его можно только у арок раньше текущей.
	_is_error("legacy:arc1:outcome=averted")
	_is_error("gift:no_arc:outcome=averted")
	_is_error("gift:arc1:outcome=no_such")
	var c: Array[Dictionary] = _c(["gift:arc1:outcome=averted"])
	assert_false(World.check(c))
	Head.gift.assign(["arc1:outcome=averted"])
	assert_true(World.check(c))
