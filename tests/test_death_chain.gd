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
