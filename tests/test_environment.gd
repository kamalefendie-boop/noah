extends GutTest
## Предметы окружения (решение автора 21.12.2026, #440): огонь можно погасить — темнеет, кто видел,
## идёт глянуть; за низкой преградой пригнувшегося Ноя не видно. Заглушки — data/arc1.


func before_each() -> void:
	TestKit.reset()
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.errand = {}
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"


func _put(who: String, cell: Vector2i, facing: Vector2i) -> Dictionary:
	var n: Dictionary = WorldState.npcs[who]
	n["out"] = ""
	n["x"] = cell.x
	n["y"] = cell.y
	n["path"] = []
	n["goto"] = []
	(n["states"] as Dictionary)["awake"] = 1
	n["dir"] = Rules.dir_towards(cell, facing)
	return n


func _noah(cell: Vector2i) -> void:
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	WorldState.path = [] as Array[Vector2i]


func test_crouching_behind_a_low_obstacle_hides_noah_from_that_side() -> void:
	var pile: Vector2i = Vector2i(35, 8)
	assert_true(Grid.astar.is_point_solid(pile) and not Grid.blocks_sight(pile), "поленница — низкая преграда")
	var hide: Vector2i = pile + Vector2i(1, 0)
	assert_true(Grid.is_walkable(hide))
	_noah(hide)
	_put("patrol_1", pile + Vector2i(-4, 0), hide)
	assert_true(Perception.can_see("patrol_1", "noah"), "стоит во весь рост — видно")
	WorldState.sneak = true
	assert_false(Perception.can_see("patrol_1", "noah"), "пригнулся за поленницей — не видно")
	assert_eq(Perception.danger_at("patrol_1", hide), -1, "конус не красит эту клетку")
	_put("patrol_1", hide + Vector2i(0, 4), hide)
	assert_true(Perception.can_see("patrol_1", "noah"), "сбоку преграды нет — видно")
	_put("patrol_1", pile + Vector2i(0, 1), hide)
	assert_true(Perception.can_see("patrol_1", "noah"), "вплотную — видно")


func _at_night() -> void:
	var s: int = Clock.time_to_step(2, 0, 0)
	while Clock.day_part(s) != "night":
		s += Clock.STEPS_PER_MINUTE * 15
	WorldState.step = s


func test_dousing_a_lantern_makes_it_dark_and_brings_who_saw_it() -> void:
	_at_night()
	var post: Vector2i = Actions.object_cells["lantern_post"]
	assert_eq(Senses.light_at(post), Senses.BRIGHT, "фонарь горит")
	var near: Vector2i = Vector2i(-1, -1)
	for d: Vector2i in WorldState.DIRS:
		if Grid.is_walkable(post + d):
			near = post + d
			break
	_noah(near)
	var watcher: Dictionary = _put("patrol_1", post + Vector2i(-3, 0), post)
	var far: Dictionary = _put("patrol_2", Vector2i(2, 2), Vector2i(2, 3))
	assert_true(Actions.can_start("douse_lantern"), "рядом с фонарём — можно задуть")
	Actions._finish("douse_lantern")
	assert_eq(str(WorldState.objects["lantern_post"]), "out")
	assert_lt(Senses.light_at(post), Senses.BRIGHT, "стало темнее")
	assert_eq(Array(watcher["goto"]).slice(0, 2), [post.x, post.y], "видел огонь — идёт глянуть")
	assert_true(Array(far["goto"]).is_empty(), "далеко и не видел — не заметил")


func test_fire_needs_a_bucket_to_douse() -> void:
	var fire: Vector2i = Actions.object_cells["campfire"]
	for d: Vector2i in WorldState.DIRS:
		if Grid.is_walkable(fire + d):
			_noah(fire + d)
			break
	WorldState.items["hands"] = ""
	assert_false(Actions.can_start("douse_campfire"), "без ведра костёр не залить")
	WorldState.items["hands"] = "bucket"
	assert_true(Actions.can_start("douse_campfire"))
	Actions._finish("douse_campfire")
	assert_eq(str(WorldState.objects["campfire"]), "out")
