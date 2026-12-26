extends GutTest
## Строка-цепочка причины смерти (#121): звенья шага смерти — в запись смерти, словами — в альбоме.


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	TestKit.reset()


func test_data_words() -> void:
	assert_eq(DeathChain.check(), [] as Array[String])


func test_links_of_the_death_step_go_into_the_record() -> void:
	DeathChain.note("caught", "yon")  # звено прошлого шага — не в счёт
	WorldState.step += 1
	DeathChain.note("reported", "laska")
	DeathChain.note("caught", "horst")
	DeathMark.mark("debug", DeathMark.NO_CELL, "horst")
	World.step()
	var d: Dictionary = Head.deaths[0]
	assert_eq(d.get("chain"), [["reported", "laska"], ["caught", "horst"]])
	var text: String = DeathChain.words(d)
	assert_true(text.begins_with("%s донёс → %s поймал → «" % [ArcData.npc_name("laska"), ArcData.npc_name("horst")]), text)
	var copy: Dictionary = JSON.parse_string(JSON.stringify(Head.to_dict()))
	Head.from_dict(copy)
	assert_eq(Head.deaths[0].get("chain"), [["reported", "laska"], ["caught", "horst"]], "переживает сохранение")


func test_death_without_links_has_no_chain() -> void:
	LoopManager.die("debug", WorldState.noah_cell())
	World.step()
	assert_false(Head.deaths[0].has("chain"))
	assert_eq(DeathChain.words(Head.deaths[0]), "")


func test_album_shows_the_chain() -> void:
	DeathChain.note("caught", "horst")
	DeathMark.mark("debug", DeathMark.NO_CELL, "horst")
	World.step()
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	hud.show_journal_page("Смерти")
	var line: Label = hud.death_album.find_child("chain", true, false) as Label
	assert_not_null(line)
	assert_eq(line.text, DeathChain.words(Head.deaths[0]))


## Почему удар в бою стал смертельным (#646): звенья о самом Ное, имени в них нет.
func test_fight_reasons_read_as_a_line() -> void:
	WorldState.step += 1
	DeathChain.note("spent", Combat.NOAH)
	DeathChain.note("exposed", Combat.NOAH)
	DeathMark.mark("debug", DeathMark.NO_CELL, "horst")
	World.step()
	var d: Dictionary = Head.deaths[0]
	assert_true(DeathChain.words(d).begins_with("сил не осталось → открылся → «"), DeathChain.words(d))
	assert_eq(DeathChain.how(d), "Сил не осталось, открылся. ", "фразой — с большой буквы")


func test_the_fight_itself_leaves_the_reason() -> void:
	for case: Array in [[0, 4, ["spent", "exposed"]], [1, 4, ["tired"]], [6, 0, ["back"]]]:
		TestKit.reset()
		Head.combat_memory = {}
		var unit: Dictionary = {"id": "g", "name": "g", "kind": "goblin", "cell": [8, 18], "dir": 0, "armor": "none",
				"wounds_max": 3, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1, "moves": 3}
		Combat.combats["test_why"] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "units": [unit],
				"ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
		for code: String in WorldState.npcs:
			WorldState.npcs[code]["out"] = "gone"
		WorldState.noah_x = 10
		WorldState.noah_y = 18
		Combat.start("test_why")
		var c: Dictionary = WorldState.combat
		var me: Vector2i = CombatGrid.noah()
		Combat.place_unit(c, "g", me + Vector2i.LEFT)
		WorldState.noah_heading = int(case[1])  # 4 — лицом на запад, к врагу; 0 — спиной
		WorldState.noah_dir = int(case[1])
		c["noah_force"] = int(case[0])
		WorldState.noah_wounds = Combat.NOAH_WOUNDS_MAX - 1
		CombatStrikes.land(c, "g", Combat.NOAH)
		assert_eq(DeathChain.take(WorldState.step).map(func(l: Array) -> String: return l[0]), case[2])
		Combat.combats.erase("test_why")
