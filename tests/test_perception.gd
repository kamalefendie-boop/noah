extends GutTest
## Восприятие: конус, свет, стены, укрытие, шум, доступ зон, наблюдения и поимки.

var code: String


func before_each() -> void:
	TestKit.reset()
	Senses.instant_notice = true  # здесь проверяются лесенки и места, а не то, как быстро замечают
	code = ArcData.npc_codes()[0]
	# Поставить человека и Ноя в чистое поле, днём.
	WorldState.step = Clock.time_to_step(2, 12, 0)
	_place(code, Vector2i(20, 30), 0)
	WorldState.noah_x = 24
	WorldState.noah_y = 30


func _place(who: String, cell: Vector2i, dir: int) -> void:
	var n: Dictionary = WorldState.npcs[who]
	n["x"] = cell.x
	n["y"] = cell.y
	n["dir"] = dir
	n["path"] = []
	(n["states"] as Dictionary)["awake"] = 1
	var no_entries: Array[Dictionary] = []
	Schedules.entries[who] = no_entries  # стоит на месте, распорядок не уводит
	for other: String in ArcData.npc_codes():
		if other != who:
			WorldState.npcs[other]["out"] = "fled"  # остальных убрать, чтобы не мешали


func test_cone_front_yes_behind_no() -> void:
	assert_true(Perception.can_see(code, "noah"), "впереди (взгляд +x)")
	WorldState.npcs[code]["dir"] = 4
	assert_false(Perception.can_see(code, "noah"), "за спиной не видно ничего")
	WorldState.npcs[code]["dir"] = 2
	assert_false(Perception.can_see(code, "noah"), "сбоку под 90° — вне конуса")


func test_noah_near_sight_excludes_only_the_cell_straight_behind() -> void:
	var here := WorldState.noah_cell()
	for facing: int in 8:
		WorldState.noah_dir = facing
		for offset: Vector2i in WorldState.DIRS:
			assert_eq(Perception.noah_sees_cell(here + offset), offset != -WorldState.DIRS[facing])
	WorldState.noah_dir = 0
	assert_false(Perception.noah_sees_cell(here + Vector2i(0,2)))
	assert_false(Perception.can_see_cell(here,0,here + Vector2i(0,1)))
	Grid.astar.set_point_solid(here + Vector2i.LEFT)
	Grid.astar.set_point_solid(here + Vector2i.UP)
	assert_false(Perception.noah_sees_cell(here + Vector2i(-1,-1)))
	Grid.build()


func test_light_changes_range() -> void:
	WorldState.noah_x = 20 + Senses.view_for(0) + 2
	assert_true(Perception.can_see(code, "noah"), "днём далеко")
	WorldState.step = Clock.time_to_step(2, 23, 0)
	assert_false(Perception.can_see(code, "noah"), "ночью близко")


func test_walls_block() -> void:
	var blocked: Vector2i = ArcData.blocked_cells()[0]
	var from: Vector2i = blocked + Vector2i(-2, 0)
	var to: Vector2i = blocked + Vector2i(2, 0)
	if not Grid.is_walkable(from) or not Grid.is_walkable(to):
		pass_test("нет удобной стены")
		return
	assert_false(Perception.line_clear(from, to))
	assert_true(Perception.line_clear(Vector2i(20, 30), Vector2i(24, 30)))


func test_sleeping_and_hidden() -> void:
	WorldState.hidden = true
	assert_false(Perception.can_see(code, "noah"), "спрятавшегося не видно издалека")
	WorldState.noah_x = 21
	assert_true(Perception.can_see(code, "noah"), "вплотную видно")
	WorldState.hidden = false
	(WorldState.npcs[code]["states"] as Dictionary)["awake"] = 0
	assert_false(Perception.can_see(code, "noah"), "спящий не видит")


func test_noise_turns_people_sneak_is_silent() -> void:
	WorldState.npcs[code]["dir"] = 4
	World.submit("move:24,34")
	World.step()
	assert_eq(WorldState.npc_state(code, "alert"), 0, "далеко — не слышно")
	WorldState.noah_x = 22
	WorldState.noah_y = 30
	WorldState.path.clear()
	World.submit("sneak:on")
	World.submit("move:22,33")
	TestKit.steps(20)
	assert_eq(WorldState.npc_state(code, "alert"), 0, "крадущегося не слышно")
	World.submit("sneak:off")
	World.submit("move:22,28")
	TestKit.steps(10)
	# Чистое поле — Ною тут можно: на его шаги никто не отзывается (решение автора 21.12.2026, #436).
	# Шаги там, где нельзя, — test_stealth_readability.
	assert_eq(WorldState.npc_state(code, "alert"), 0, "шаги там, где можно, — всем всё равно")
	assert_eq(int(WorldState.npcs[code]["dir"]), 4, "не оборачивается")
	Perception.make_noise(Vector2i(22, 29), 4)
	Perception.on_step(WorldState.step)
	assert_eq(WorldState.npc_state(code, "alert"), 1, "другой шум рядом слышно")
	assert_ne(int(WorldState.npcs[code]["dir"]), 4, "повернулся на звук")


func _zone_with(access: String) -> String:
	for z: Variant in Perception.zone_access_data:
		if Perception.zone_access(str(z)) == access:
			return str(z)
	return ""


func test_errand_is_a_pass() -> void:
	var z: String = _zone_with("forbidden")
	var spot: Vector2i = Schedules.spots[z][0]
	WorldState.noah_x = spot.x
	WorldState.noah_y = spot.y
	assert_eq(Perception.noah_access()["access"], "forbidden")
	for e: Dictionary in Errands.errands:
		if e["target"] == z or (e["zones"] as Array).has(z):
			WorldState.errand = {"id": e["id"], "status": "active", "away": 0, "stay": 0}
			assert_eq(Perception.noah_access()["access"], "allowed", "поручение — пропуск")
			return
	pass_test("нет поручения в запретную зону")


## Кто ловит в любом запретном месте (catch_zones «*») и сам, а не доносит.
func _catcher_anywhere() -> String:
	for c: String in ArcData.npc_codes():
		var nd: Dictionary = ArcData.npcs()[c]
		if (nd.get("catch_zones", []) as Array).has("*") and not nd.has("snitch"):
			return c
	return ""


func test_caught_in_forbidden_zone() -> void:
	var who: String = _catcher_anywhere()
	assert_ne(who, "", "есть кто ловит везде")
	var z: String = _zone_with("forbidden")
	var spot: Vector2i = Schedules.spots[z][0]
	WorldState.noah_x = spot.x
	WorldState.noah_y = spot.y
	_place(who, spot + Vector2i(-3, 0), 0)
	if not Perception.can_see(who, "noah"):
		pass_test("из этой точки не видно")
		return
	watch_signals(Perception)
	Perception.on_step(WorldState.step)
	assert_signal_emitted(Perception, "caught")
	assert_eq(int(WorldState.npcs[who]["catches"]), 1)
	assert_gte(WorldState.counter("camp_suspicion"), 1)
	Perception.on_step(WorldState.step + 1)
	assert_eq(int(WorldState.npcs[who]["catches"]), 1, "после поимки — передышка")


func test_who_does_not_catch_there_does_not() -> void:
	# Кто ловит только у себя, в чужом запретном месте Ноя не ловит.
	var z: String = _zone_with("forbidden")
	for c: String in ArcData.npc_codes():
		var cz: Array = ArcData.npcs()[c].get("catch_zones", [])
		if cz.has("*") or cz.has(z) or ArcData.npcs()[c].has("snitch"):
			continue
		var spot: Vector2i = Schedules.spots[z][0]
		WorldState.noah_x = spot.x
		WorldState.noah_y = spot.y
		_place(c, spot + Vector2i(-3, 0), 0)
		if not Perception.can_see(c, "noah"):
			continue
		Perception.on_step(WorldState.step)
		assert_eq(int(WorldState.npcs[c]["catches"]), 0, "%s не ловит в %s" % [c, z])
		return
	pass_test("нет подходящего человека")


func test_second_catch_uses_second_list() -> void:
	# Обычная лесенка: первый раз — подзатыльник, второй — побои (полурана).
	for c: String in ArcData.npc_codes():
		var nd: Dictionary = ArcData.npcs()[c]
		if (nd.get("on_catch", []) as Array).size() >= 2 and not bool(nd.get("own_rules", false)):
			Perception.catch(c, "test", WorldState.step)
			if WorldState.noah_wounds != 0:
				continue
			WorldState.npcs[c]["cooldown"] = 0
			Perception.catch(c, "test", WorldState.step)
			if WorldState.noah_wounds > 0:
				assert_false(LoopManager.has_pending_death(), "%s: за мелкое не убивают сразу" % c)
				return
	fail_test("ни у кого вторая поимка не стоит раны")


func test_standing_in_suspicious_zone_is_observed_passing_is_not() -> void:
	var z: String = _zone_with("suspicious")
	var spot: Vector2i = Schedules.spots[z][0]
	WorldState.noah_x = spot.x
	WorldState.noah_y = spot.y
	_place(code, spot + Vector2i(-2, 0), 0)
	if not Perception.can_see(code, "noah"):
		pass_test("из этой точки не видно")
		return
	WorldState.path = [spot + Vector2i(0, 1)] as Array[Vector2i]
	Perception.on_step(WorldState.step)
	assert_eq(WorldState.observations.size(), 0, "мимо — не подозрительно")
	WorldState.path.clear()
	Perception.on_step(WorldState.step)
	assert_eq(WorldState.observations.size(), 1)
	assert_eq(WorldState.npc_state(code, "alert"), 1, "заметил — насторожен, отдельного подозрения нет")
	Perception.on_step(WorldState.step)
	assert_eq(WorldState.observations.size(), 1, "одно место — одна запись за жизнь")
