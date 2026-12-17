extends GutTest
## Реестр слов языка условий (раздел 3 «Слои», шаг 3, #152): у каждого слова систем есть исполнитель,
## лишних нет; данные обеих арок по-прежнему разбираются без ошибок.


func test_every_system_word_has_a_handler() -> void:
	for kind: String in Rules.SYSTEM_CHECKS:
		assert_true(Rules.has_check(kind), "условие %s" % kind)
	for kind: String in Rules.SYSTEM_EFFECTS:
		assert_true(Rules.has_effect(kind), "последствие %s" % kind)


func test_no_stray_handlers() -> void:
	for kind: Variant in Rules._checks:
		assert_true(Rules.SYSTEM_CHECKS.has(str(kind)) or Rules.is_system_word(str(kind), false),
				"условие %s не в SYSTEM_CHECKS и не слово системы" % kind)
	for kind: Variant in Rules._effects:
		assert_true(Rules.SYSTEM_EFFECTS.has(str(kind)) or Rules.is_system_word(str(kind), true),
				"последствие %s не в SYSTEM_EFFECTS и не слово системы" % kind)


## Слова, которые система приносит целиком (реестр систем, шаг 3; #235): у каждого есть и разбор,
## и исполнитель; в списках rules.gd их нет.
func test_system_owned_words() -> void:
	for kind: String in ["trust", "fear", "seen", "role", "unrest", "order", "plan"]:
		assert_true(Rules.is_system_word(kind, false), "условие " + kind)
		assert_true(Rules.has_check(kind), "проверка " + kind)
		assert_false(Rules.SYSTEM_CHECKS.has(kind), kind)
	for kind: String in ["trust", "fear", "role"]:
		assert_true(Rules.is_system_word(kind, true), "последствие " + kind)
		assert_true(Rules.has_effect(kind), "исполнитель " + kind)
	for kind: Variant in Rules._check_words:
		assert_true(Rules.has_check(str(kind)), "у слова %s нет проверки" % kind)
	for kind: Variant in Rules._effect_words:
		assert_true(Rules.has_effect(str(kind)), "у слова %s нет исполнителя" % kind)


func test_system_owned_words_parse_and_run() -> void:
	TestKit.reset()
	var errors: Array[String] = []
	var who: String = ArcData.npc_codes()[0]
	var effects: Array[Dictionary] = Rules.compile_effects(["trust:%s+2" % who], "тест", errors)
	var conds: Array[Dictionary] = Rules.compile_conditions(["trust:%s>=2" % who, "seen:%s.theft" % who], "тест", errors)
	assert_eq(errors, [] as Array[String])
	assert_false(Rules.check([conds[0]]))
	Rules.apply(effects)
	assert_true(Rules.check([conds[0]]), "сдвиг доверия выполнен системой")
	assert_false(Rules.check([conds[1]]))
	Rules.compile_conditions(["trust:nobody>=1", "plan:nobody==x"], "тест", errors)
	assert_eq(errors.size(), 2, "ошибки разбора — от системы")


func test_system_words_still_work() -> void:
	TestKit.reset()
	var errors: Array[String] = []
	var conds: Array[Dictionary] = Rules.compile_conditions(["hungry", "stage>=normal"], "тест", errors)
	var effects: Array[Dictionary] = Rules.compile_effects(["grudge:yon", "eat"], "тест", errors)
	assert_eq(errors, [] as Array[String])
	Rules.check(conds)
	Rules.apply(effects)
	assert_true(Growth.has_grudge("yon", "petty"), "последствие системы выполнено через реестр")
