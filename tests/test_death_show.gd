extends GutTest


func before_each() -> void:
	TestKit.reset()


func test_probe() -> void:
	for p: Dictionary in ArcData.return_points():
		TestKit.start_at(str(p["id"]))
		var line: String = "%s noah %s:" % [p["id"], WorldState.noah_cell()]
		for code: String in ArcData.npc_codes():
			var d: int = Rules.dist(WorldState.person_cell(code), WorldState.noah_cell())
			if d <= 6:
				line += " %s=%d(%s)" % [code, d, WorldState.npcs[code]["out"]]
		gut.p(line)
		# через 4 шага
		TestKit.steps(4)
		line = "  +4:"
		for code: String in ArcData.npc_codes():
			var d: int = Rules.dist(WorldState.person_cell(code), WorldState.noah_cell())
			if d <= 6:
				line += " %s=%d" % [code, d]
		gut.p(line)
	pass_test("probe")
