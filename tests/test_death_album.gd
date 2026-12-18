extends GutTest
## Альбом смертей (#121): страница журнала — каждая смерть арки с кадром, днём, строкой и убийцей.


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	TestKit.reset()


func _texts(n: Node) -> Array[String]:
	var out: Array[String] = []
	for l: Node in n.find_children("*", "Label", true, false):
		out.append((l as Label).text)
	return out


func test_album_lists_deaths_newest_first_with_day_and_killer() -> void:
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	hud.show_journal_page("Смерти")
	assert_true(hud.death_album.visible)
	assert_true(_texts(hud.death_album).has(DeathAlbum.EMPTY))
	DeathMark.mark("debug", DeathMark.NO_CELL, "sivy")
	World.step()
	LoopManager.die("debug", WorldState.noah_cell())
	World.step()
	assert_eq(DeathAlbum.entries(), [2, 1] as Array[int], "новые первыми")
	hud.show_journal_page("Смерти")
	var card: Node = hud.death_album.find_child("death_1", true, false)
	assert_not_null(card)
	var texts: Array[String] = _texts(card)
	assert_true(texts.has(DeathAlbum.when_words(int(Head.deaths[0]["step"]))))
	assert_true(texts.has(DeathAlbum.BY_LINE % ArcData.npc_name("sivy")))
	assert_true(texts.has(LifeWords.death_line(Head.deaths[0])))


func test_when_words() -> void:
	assert_eq(DeathAlbum.when_words(0).get_slice(" ", 0), "первый")
	assert_eq(DeathAlbum.when_words(Clock.STEPS_PER_DAY * 11 + 1).get_slice(" ", 0), "12-й")
