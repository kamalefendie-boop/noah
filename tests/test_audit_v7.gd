extends GutTest
## Аудит Fable 14 декабря, В7 (#113): последствие away у человека, который уже идёт на шум,
## перекладывает путь к новой цели; спящего не отправляет.


func before_each() -> void:
	TestKit.reset()


func _away(who: String) -> void:
	var errors: Array[String] = []
	Rules.apply(Rules.compile_effects(["away:%s,forest_edge,15" % who], "test", errors))
	assert_eq(errors, [] as Array[String])


func test_away_reroutes_someone_heading_to_noise() -> void:
	var yon: Dictionary = WorldState.npcs["yon"]
	yon["goto"] = [0, 0, WorldState.step + 600]
	yon["entry"] = -2  # уже идёт на шум
	_away("yon")
	var spot: Vector2i = Schedules.spots["forest_edge"][0]
	assert_eq([int(yon["goto"][0]), int(yon["goto"][1])], [spot.x, spot.y])
	assert_eq(int(yon["entry"]), -3, "путь будет проложен заново")


func test_away_does_not_send_a_sleeper() -> void:
	WorldState.set_npc_state("yon", "awake", 0)
	WorldState.npcs["yon"]["goto"] = []
	_away("yon")
	assert_eq(WorldState.npcs["yon"]["goto"], [], "спящий не идёт «во сне»")
