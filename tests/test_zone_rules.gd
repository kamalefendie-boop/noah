extends GutTest
## Места лагеря (решение автора 21.12.2026, #438): ночью лагерь подозрителен, кроме места, где спит
## Ной; хозяин дома — строже; ноша по делу — мягче (не ночью и не в тревогу); тревога — подозрительное
## становится запретным; дозорные ловят и в подозрительном. Заглушки — data/arc1/zones.json.


func before_each() -> void:
	TestKit.reset()
	_at_part("noon")
	WorldState.errand = {}
	WorldState.items["hands"] = ""
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"


## Первый шаг второго дня, когда идёт эта часть дня.
func _at_part(part: String) -> void:
	var s: int = Clock.time_to_step(2, 0, 0)
	while Clock.day_part(s) != part:
		s += Clock.STEPS_PER_MINUTE * 15
	WorldState.step = s


func _cell(zone: String) -> Vector2i:
	var r: Rect2i = Rules.ctx()["zone_rects"][zone]
	return r.position


func _put(who: String, cell: Vector2i) -> void:
	var n: Dictionary = WorldState.npcs[who]
	n["out"] = ""
	n["x"] = cell.x
	n["y"] = cell.y
	n["path"] = []
	(n["states"] as Dictionary)["awake"] = 1


## Клетка лагеря вне всех других мест (только «camp»).
func _open_camp() -> Vector2i:
	var r: Rect2i = Rules.ctx()["zone_rects"]["camp"]
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			var c: Vector2i = Vector2i(x, y)
			var only: bool = true
			for z: Variant in Perception.zone_access_data:
				if str(z) != "camp" and Rules.in_zone(c, str(z)):
					only = false
					break
			if only and Grid.is_walkable(c):
				return c
	return Vector2i(-1, -1)


func test_night_camp_is_suspicious_but_noahs_bed_and_bounds_stay() -> void:
	var open: Vector2i = _open_camp()
	assert_ne(open, Vector2i(-1, -1))
	assert_eq(Perception.access_at(open), "allowed", "днём лагерь открыт")
	_at_part("night")
	assert_eq(Perception.access_at(open), "suspicious", "ночью — подозрительно")
	assert_eq(Perception.access_at(_cell("kitchen_tent")), "allowed", "где Ной спит — можно и ночью")
	assert_eq(Perception.access_at(_cell("captain_tent")), "forbidden", "запретное остаётся запретным")
	_at_part("deep_night")
	assert_eq(Perception.access_at(open), "suspicious")


func test_owner_at_home_makes_his_tent_stricter() -> void:
	var tent: Vector2i = _cell("sivy_tent")
	assert_eq(Perception.access_at(tent), "suspicious", "хозяина нет")
	_put("sivy", tent)
	assert_eq(Perception.access_at(tent), "forbidden", "хозяин дома")
	WorldState.npcs["sivy"]["x"] = 2
	WorldState.npcs["sivy"]["y"] = 2
	assert_eq(Perception.access_at(tent), "suspicious", "ушёл — снова только подозрительно")


func test_carried_work_is_a_pass_by_day_only() -> void:
	var tent: Vector2i = _cell("sivy_tent")
	WorldState.items["hands"] = "tray"
	assert_eq(Perception.access_at(tent), "allowed", "с подносом пускают")
	_put("sivy", tent)
	assert_eq(Perception.access_at(tent), "suspicious", "хозяин дома: с подносом — зайти и выйти")
	WorldState.items["hands"] = "stone"
	assert_eq(Perception.access_at(tent), "forbidden", "камень — не дело")
	WorldState.items["hands"] = "tray"
	_at_part("night")
	assert_eq(Perception.access_at(tent), "forbidden", "ночью дел нет — ноша не пропускает")
	assert_true(Rules.check(Rules.compile_world_conditions(["hands:tray"], "тест", [] as Array[String])))


func test_alarm_makes_the_camp_strict_for_a_while() -> void:
	var tent: Vector2i = _cell("sivy_tent")
	WorldState.items["hands"] = "tray"
	WorldState.murders.append({"who": "hilda", "x": 2, "y": 2, "step": WorldState.step, "killed": true,
			"witnesses": [], "found": true, "report_at": -1, "found_at": WorldState.step})
	assert_true(Witnesses.alarm_on())
	assert_true(Rules.check(Rules.compile_world_conditions(["alarm:body"], "тест", [] as Array[String])))
	assert_eq(Perception.access_at(tent), "forbidden", "тревога: подозрительное — запретно, ноша не пропускает")
	assert_eq(Perception.access_at(_open_camp()), "allowed", "открытое днём остаётся открытым")
	WorldState.step += Witnesses.murder_alarm_steps
	assert_false(Witnesses.alarm_on(), "тревога прошла")
	assert_eq(Perception.access_at(tent), "allowed")


func test_found_at_survives_snapshot() -> void:
	WorldState.murders.append({"who": "hilda", "x": 2, "y": 2, "step": 5, "killed": true,
			"witnesses": [], "found": true, "report_at": -1, "found_at": 77})
	var snap: Dictionary = JSON.parse_string(JSON.stringify(WorldState.snapshot()))
	WorldState.restore(snap)
	assert_eq(int(WorldState.murders[-1]["found_at"]), 77)


func test_patrol_catches_who_stands_in_the_night_camp() -> void:
	_at_part("night")
	var open: Vector2i = _open_camp()
	WorldState.noah_x = open.x
	WorldState.noah_y = open.y
	WorldState.path = [] as Array[Vector2i]
	_put("patrol_1", open + Vector2i(0, -2))
	WorldState.npcs["patrol_1"]["dir"] = Rules.dir_towards(open + Vector2i(0, -2), open)
	assert_true(Perception.can_see("patrol_1", "noah"), "вблизи видно и ночью")
	assert_eq(Perception.danger_at("patrol_1", open), Perception.DANGER_CATCH, "стоит — поймает")
	WorldState.path.assign([open + Vector2i(1, 0)])
	assert_eq(Perception.danger_at("patrol_1", open), Perception.DANGER_NOTICE, "идёт мимо — только приглядится")


func test_zones_now_match_access_for_the_border() -> void:
	_at_part("night")
	var all: Array[Dictionary] = Perception.zones_now()
	assert_eq(all.size(), Perception.zone_access_data.size())
	for z: Dictionary in all:
		assert_eq(str(z["access"]), Perception.zone_access(str(z["zone"])))
		if str(z["zone"]) == "kitchen_tent":
			assert_true(bool(z["refuge"]))
