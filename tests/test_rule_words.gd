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
		assert_true(Rules.SYSTEM_CHECKS.has(str(kind)), "условие %s не в SYSTEM_CHECKS" % kind)
	for kind: Variant in Rules._effects:
		assert_true(Rules.SYSTEM_EFFECTS.has(str(kind)), "последствие %s не в SYSTEM_EFFECTS" % kind)


func test_system_words_still_work() -> void:
	TestKit.reset()
	var errors: Array[String] = []
	var conds: Array[Dictionary] = Rules.compile_conditions(["hungry", "stage>=normal"], "тест", errors)
	var effects: Array[Dictionary] = Rules.compile_effects(["grudge:yon", "eat"], "тест", errors)
	assert_eq(errors, [] as Array[String])
	Rules.check(conds)
	Rules.apply(effects)
	assert_true(Growth.has_grudge("yon", "petty"), "последствие системы выполнено через реестр")
