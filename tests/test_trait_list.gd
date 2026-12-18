extends GutTest
## Один список черт (решение автора 17.12, #281): боевые черты описаны в traits.json → combat рядом с
## чертами людей; черта характера с боевой записью действует и в бою. Слово fear больше не значит
## четыре вещи: рычаг — threaten, крепость духа — nerve, облегчение — threaten (старые имена читаются).


func before_each() -> void:
	TestKit.reset()


func test_every_code_trait_is_described() -> void:
	var described: Dictionary = ArcData.traits_catalog().get("combat", {})
	for t: String in Combat.TRAITS:
		assert_true(described.has(t), "traits.json → combat: %s" % t)
		assert_ne(str((described.get(t, {}) as Dictionary).get("does", "")), "", "%s — что делает в бою" % t)


func test_character_trait_works_in_combat() -> void:
	var npcs: Dictionary = ArcData.npcs().duplicate(true)
	var who: String = ArcData.npc_codes()[0]
	(npcs[who] as Dictionary)["traits"] = []
	(npcs[who] as Dictionary)["character"] = {"superstitious": {"shows": ["state:%s.awake==1" % who]}, "drinks": {}}
	ArcData.overlay["npcs.json"] = npcs
	ArcData.clear_cache()
	var traits: Array = Combat.npc_traits(who)
	assert_true(traits.has("superstitious"), "суеверный и в бою")
	assert_false(traits.has("drinks"), "черта без боевой записи в бою ничего не делает")


func test_nerve_reads_old_name() -> void:
	var npcs: Dictionary = ArcData.npcs().duplicate(true)
	var codes: Array = ArcData.npc_codes()
	(npcs[codes[0]] as Dictionary).erase("nerve")
	(npcs[codes[0]] as Dictionary)["fear"] = "strong"
	(npcs[codes[1]] as Dictionary).erase("fear")
	(npcs[codes[1]] as Dictionary)["nerve"] = "strong"
	ArcData.overlay["npcs.json"] = npcs
	ArcData.clear_cache()
	assert_eq(Dialogues.nerve(codes[0]), "strong", "старое поле fear")
	assert_eq(Dialogues.nerve(codes[1]), "strong", "новое поле nerve")


func test_old_lever_tag_is_threaten() -> void:
	var errors: Array[String] = []
	var parsed: Dictionary = DialogueScript.parse(
			"# who: shchuka\n~ start\nЩука: Ну?\n- Пугнуть. [#fear] [ID:t_old] => END\n- Уйти. [ID:t_go] => END\n",
			"t.dialogue", errors)
	assert_eq(errors, [] as Array[String])
	assert_eq(str(((parsed["nodes"]["start"] as Dictionary)["options"] as Array)[0]["type"]), "threaten")


func test_relief_old_name_is_threaten() -> void:
	assert_true(Growth.relief.has("threaten"))
	assert_false(Growth.relief.has("fear"))
