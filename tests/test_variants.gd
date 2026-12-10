extends GutTest
## Варианты мира (тест 14): выбор от зерна, снимки для сочетаний, кэш. В данных демо у каждой
## переменной один вариант (ревью избыточности B3) — механизм проверяется на подмене (TestKit.two_variants).


func before_each() -> void:
	TestKit.reset()


func test_choice_is_a_function_of_the_seed() -> void:
	TestKit.two_variants()
	assert_eq(Variants.choose(42), Variants.choose(42))
	var seen: Dictionary = {}
	for s: int in range(40):
		seen[Variants.choose(s)["watch_mood"]] = true
	assert_eq(seen.size(), 2, "за 40 прохождений встречаются оба варианта")
	assert_eq(str(Variants.defaults()["watch_mood"]), "calm")
	assert_true(Variants.is_default({"watch_mood": "calm", "wine_cache": "ford"}), "тайник со снимками не связан")
	assert_true(Variants.is_default({}))
	assert_false(Variants.is_default({"watch_mood": "drunk"}))


func test_snapshots_for_a_combination_are_deterministic() -> void:
	TestKit.two_variants()
	var drunk: Dictionary = {"watch_mood": "drunk"}
	var a: Dictionary = SnapshotBuilder.build_preserving(drunk)
	var b: Dictionary = SnapshotBuilder.build_preserving(drunk)
	assert_eq(a["errors"], [])
	var sa: Dictionary = a["snapshots"]
	var sb: Dictionary = b["snapshots"]
	for p: Variant in sa:
		assert_eq((sa[p] as Dictionary)["fingerprint"], (sb[p] as Dictionary)["fingerprint"], "дважды — один отпечаток: %s" % p)
	# Вариант срабатывает в d1 21:00: первая точка та же, вторая — другая.
	assert_eq((sa["rp1"] as Dictionary)["fingerprint"], ArcData.snapshot("rp1")["fingerprint"])
	assert_ne((sa["rp2"] as Dictionary)["fingerprint"], ArcData.snapshot("rp2")["fingerprint"])


func test_build_preserving_keeps_the_game() -> void:
	TestKit.two_variants()
	Head.facts.append("woodpile_hideout")
	TestKit.steps(30)
	var head: Dictionary = Head.to_dict()
	var fp: String = WorldState.fingerprint()
	SnapshotBuilder.build_preserving({"watch_mood": "drunk"})
	assert_eq(Head.to_dict(), head)
	assert_eq(WorldState.fingerprint(), fp)


func test_death_returns_into_the_variant_world() -> void:
	TestKit.two_variants()
	Head.variants = {"watch_mood": "drunk"}
	Snapshots.prepare(Head.variants)
	var expected: Dictionary = Snapshots.for_point("rp2")
	TestKit.start_at("rp2")
	assert_eq(WorldState.fingerprint(), str(expected["fingerprint"]))
	assert_eq(int(WorldState.npc_state("sivy", "drunk")), int(((expected["npcs"] as Dictionary)["sivy"] as Dictionary)["states"]["drunk"]))


func test_new_game_picks_variants_from_the_seed() -> void:
	TestKit.two_variants()
	LoopManager.new_game(5)
	assert_eq(Head.variants, Variants.choose(5))


func test_demo_has_one_variant_per_variable() -> void:
	var vars: Dictionary = ArcData.variants()
	assert_false(vars.is_empty())
	for n: Variant in vars:
		assert_eq(((vars[n] as Dictionary)["options"] as Array).size(), 1, "в демо один вариант: %s" % n)
	for s: int in range(20):
		assert_true(Variants.is_default(Variants.choose(s)), "любое зерно — мир по умолчанию")
