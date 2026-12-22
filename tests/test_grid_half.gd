extends GutTest
## Клеток на метр — одной константой (#463): дальности в метрах, быстрые карты света и опасности
## совпадают с расчётом по каждой клетке.


func before_each() -> void:
	TestKit.reset(1, true)


func test_metres_round_up_to_the_next_metre() -> void:
	var was: int = Grid.per_metre
	Grid.per_metre = 2
	assert_eq(Grid.metres(Vector2i.ZERO, Vector2i(2, 1)), 1)
	assert_eq(Grid.metres(Vector2i.ZERO, Vector2i(3, 0)), 2)
	assert_eq([Grid.steps_per_cell("run"), Grid.steps_per_cell("walk"), Grid.steps_per_cell("carry"),
			Grid.steps_per_cell("sneak")], [1, 2, 3, 4], "скорость в метрах прежняя")
	Grid.per_metre = 1
	assert_eq(Grid.metres(Vector2i.ZERO, Vector2i(3, 0)), 3)
	Grid.per_metre = was


func test_light_cache_matches_every_cell() -> void:
	WorldState.step = Clock.parse_time("d2 22:30")
	Senses._rebuild_cache(Senses._light_key())
	var wrong: int = 0
	for y: int in range(Senses._h):
		for x: int in range(Senses._w):
			var cell: Vector2i = Vector2i(x, y)
			var level: int = Senses.DARK
			for z: Variant in Perception.zone_access_data:
				if Perception.zone_lit(str(z)) and Rules.in_zone(cell, str(z)):
					level = Senses.BRIGHT
			for l: Dictionary in Senses.lights:
				if level < Senses.BRIGHT and Rules.check(l["if"]):
					level = maxi(level, Senses._from_source(l["cell"], [l["bright"], l["dim"]], cell))
			if Senses._cache[y * Senses._w + x] != level:
				wrong += 1
	assert_eq(wrong, 0)


func test_danger_map_matches_every_cell() -> void:
	for at: String in ["d2 12:00", "d2 22:30"]:
		WorldState.step = Clock.parse_time(at)
		for who: String in ArcData.npc_codes():
			Perception._danger_key = []
			var fast: Dictionary = Perception.danger_map(who)
			var slow: Dictionary = {}
			var origin: Vector2i = WorldState.person_cell(who)
			var area: Rect2i = Rect2i(origin, Vector2i.ONE).grow(Grid.cells(Senses.max_view()))
			area = Grid.astar.region.intersection(area)
			for y: int in range(area.position.y, area.end.y):
				for x: int in range(area.position.x, area.end.x):
					var d: int = Perception.danger_at(who, Vector2i(x, y))
					if d >= 0:
						slow[Vector2i(x, y)] = d
			assert_eq(fast, slow, "%s %s" % [who, at])
