extends GutTest
## Скорость шага мира (#255): кэши не меняют поведения.


func before_each() -> void:
	TestKit.reset()


func test_traits_cache_follows_the_playthrough() -> void:
	var kinds: Array = ArcData.nameless().keys()
	if kinds.is_empty():
		pass_test("в заглушках нет безымянных")
		return
	var kind: String = str(kinds[0])
	for seed_value: int in [1, 2, 3, 7]:
		Head.playthrough_seed = seed_value
		assert_eq(Faces.traits_of(kind), Faces.rolled(kind, seed_value), "черты вида — от зерна прохождения")


func test_far_away_is_never_seen() -> void:
	var who: String = ArcData.npc_codes()[0]
	var c: Vector2i = WorldState.noah_cell()
	WorldState.npcs[who]["x"] = c.x + Senses.max_view() + 1
	WorldState.npcs[who]["y"] = c.y
	assert_false(Perception.can_see("noah", who))
	assert_false(Perception.can_see(who, "noah"))
