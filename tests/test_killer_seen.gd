extends GutTest
## Петля, подача (#121): камера держит убийцу, Ной узнаёт его в новой жизни, имя на карточке.

const MainScene = preload("res://scenes/main.gd")


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	TestKit.reset()


func test_death_info_has_the_killer_cell() -> void:
	var at: Vector2i = WorldState.person_cell("sivy")
	var got: Dictionary = {}
	var cb: Callable = func(info: Dictionary) -> void:
		got.merge(info)
	LoopManager.death_presenting.connect(cb)
	DeathMark.mark("debug", DeathMark.NO_CELL, "sivy")
	World.step()
	LoopManager.death_presenting.disconnect(cb)
	assert_eq(str(got.get("by", "")), "sivy")
	assert_eq(got.get("by_cell"), [at.x, at.y], "где стоял убийца в миг смерти")


func test_no_killer_cell_without_a_person() -> void:
	var got: Dictionary = {}
	var cb: Callable = func(info: Dictionary) -> void:
		got.merge(info)
	LoopManager.death_presenting.connect(cb)
	LoopManager.die("debug", WorldState.noah_cell())
	World.step()
	LoopManager.death_presenting.disconnect(cb)
	assert_eq(got.get("by_cell"), [], "не человек — камера на Ное")


func test_killer_is_recognized_and_marked_on_the_card() -> void:
	assert_eq(MainScene.killer_to_recognize(), "", "Ной ещё не умирал")
	DeathMark.mark("debug", DeathMark.NO_CELL, "sivy")
	World.step()
	assert_eq(MainScene.killer_to_recognize(), "sivy")
	assert_true(PeoplePage.is_killer("sivy"))
	assert_false(PeoplePage.is_killer("yon"))
	assert_ne(Thoughts.killer_seen_text("Сивый"), "")
	WorldState.npcs["sivy"]["out"] = "dead"
	assert_eq(MainScene.killer_to_recognize(), "", "убийцы нет в лагере — узнавать некого")

