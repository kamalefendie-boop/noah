extends GutTest
## Обыск без поимки — «покажи карманы» (решение автора 15.12; #297).

const WHO: String = "yon"
const ZONE: String = "kitchen_tent"


func before_each() -> void:
	TestKit.reset()
	var catches: Dictionary = ArcData.load_json("catches.json")
	catches["search"] = {"traits": ["punishes", "hates_thieves"], "knows_acts": ["theft"],
			"cooldown_minutes": 60, "give_up_minutes": 30, "refuse_trust": -1}
	var npcs: Dictionary = ArcData.load_json("npcs.json")
	var character: Dictionary = (npcs[WHO] as Dictionary).get("character", {})
	# У черты нужно проявление в мире (Faces): то же, что у «злит: безделье» Йона.
	character["punishes"] = {"shows": ["state:yon.mood==angry"]}
	character["hates_thieves"] = {"shows": ["state:yon.mood==angry"]}
	(npcs[WHO] as Dictionary)["character"] = character
	ArcData.overlay["catches.json"] = catches
	ArcData.overlay["npcs.json"] = npcs
	World.load_arc()
	Faces._traits_cache = {}
	Senses.instant_notice = true
	WorldState.step = Clock.time_to_step(2, 13, 0)
	WorldState.items["hands"] = ""
	WorldState.errand = {}
	var none: Array[Dictionary] = []
	for code: String in ArcData.npc_codes():
		WorldState.npcs[code]["out"] = "gone"
		Schedules.entries[code] = none.duplicate()
	var spot: Vector2i = Schedules.spots[ZONE][0]
	WorldState.noah_x = spot.x
	WorldState.noah_y = spot.y
	WorldState.path.clear()


func after_each() -> void:
	ArcData.overlay = {}
	World.load_arc()
	Faces._traits_cache = {}
	Catches.interactive = false


func _put(code: String, cell: Vector2i, dir: int) -> void:
	var n: Dictionary = WorldState.npcs[code]
	n["out"] = ""
	n["x"] = cell.x
	n["y"] = cell.y
	n["dir"] = dir
	n["path"] = []
	n["goto"] = []
	n["cooldown"] = 0
	(n["states"] as Dictionary)["awake"] = 1


## Поставить человека в distance клетках от Ноя лицом к нему.
func _facing(code: String, distance: int) -> bool:
	var at: Vector2i = WorldState.noah_cell()
	for d: int in range(8):
		var cell: Vector2i = at - WorldState.DIRS[d] * distance
		if Grid.is_walkable(cell):
			_put(code, cell, d)
			if Perception.can_see(code, "noah"):
				return true
	return false


func _open_offer() -> void:
	Catches.interactive = true
	FacesState.of().knows_noah[WHO] = ["theft"]
	assert_true(_facing(WHO, 1), "стоит рядом и видит Ноя")
	Searches.on_minute(WorldState.step)
	assert_eq(SearchesState.of().by, WHO, "знает о краже — идёт")
	Searches.on_step(WorldState.step)
	assert_true(Catches.offer_open() and Catches.is_search(), "рядом — окно обыска")


func test_strict_needs_all_traits() -> void:
	assert_true(Searches.enabled())
	assert_true(Searches.strict(WHO), "наказывает и злится на кражу")
	assert_false(Searches.strict("sivy"), "без этих черт — не обыскивает")


func test_no_reason_no_search() -> void:
	assert_true(_facing(WHO, 1))
	Searches.on_minute(WorldState.step)
	assert_eq(SearchesState.of().by, "", "не знает, не на виду, место не подозрительное")


func test_knows_theft_walks_up_and_names_reason() -> void:
	_open_offer()
	assert_eq(Catches.offer_line(WHO), Searches.line("knows"), "называет повод")
	var ids: Array[String] = []
	for o: Dictionary in Catches.options():
		ids.append(str(o["id"]))
	assert_eq(ids, ["show", "refuse"] as Array[String], "вина нет — показать или нет")


func test_show_finds_theft_one_step_no_catch() -> void:
	WorldState.give_item("coins")
	_open_offer()
	Catches.answer("show", WorldState.step)
	assert_false(Catches.offer_open())
	assert_false(WorldState.has_item("coins"), "чужое отобрали")
	assert_eq(int(WorldState.npcs[WHO]["catches"]), 1, "кража — одна ступень, сама поимка не считается")
	assert_gt(int(SearchesState.of().rest[WHO]), WorldState.step, "отдыхает")


func test_show_clean_nothing_happens() -> void:
	_open_offer()
	Catches.answer("show", WorldState.step)
	assert_eq(int(WorldState.npcs[WHO]["catches"]), 0, "пусто в карманах — ничего не было")
	Searches.on_minute(WorldState.step)
	assert_eq(SearchesState.of().by, "", "отдыхает — снова не идёт")


func test_refuse_is_a_catch_and_costs_trust() -> void:
	var trust: int = Relations.value(WHO, Relations.NOAH, "trust")
	_open_offer()
	Catches.answer("refuse", WorldState.step)
	assert_eq(int(WorldState.npcs[WHO]["catches"]), 1, "отказ — как поимка")
	assert_lt(Relations.value(WHO, Relations.NOAH, "trust"), trust + 1, "доверие не выросло")


func test_bribe_with_wine() -> void:
	WorldState.items["hands"] = "wine_jug"
	_open_offer()
	var ids: Array[String] = []
	for o: Dictionary in Catches.options():
		ids.append(str(o["id"]))
	assert_true(ids.has("give"), "берёт вино — можно откупиться")
	Catches.answer("give", WorldState.step)
	assert_false(WorldState.has_item("wine_jug"))
	assert_eq(int(WorldState.npcs[WHO]["catches"]), 0)


func test_suspicious_zone_is_a_reason() -> void:
	var catches: Dictionary = ArcData.load_json("catches.json")
	(catches["search"] as Dictionary)["zones"] = [ZONE]
	ArcData.overlay["catches.json"] = catches
	var errors: Array[String] = []
	Searches.load_arc(errors)
	assert_eq(errors, [] as Array[String])
	assert_eq(Searches.reason(WHO), "zone", "Ной в подозрительном месте")


func test_gives_up_when_too_long() -> void:
	FacesState.of().knows_noah[WHO] = ["theft"]
	assert_true(_facing(WHO, 3))
	Searches.on_minute(WorldState.step)
	assert_eq(SearchesState.of().by, WHO)
	Searches.on_step(SearchesState.of().until + 1)
	assert_eq(SearchesState.of().by, "", "не дошёл — бросил")
	assert_true(SearchesState.of().rest.has(WHO))


func test_without_player_shows_pockets() -> void:
	WorldState.give_item("coins")
	FacesState.of().knows_noah[WHO] = ["theft"]
	assert_true(_facing(WHO, 1))
	Searches.on_minute(WorldState.step)
	Searches.on_step(WorldState.step)
	assert_false(Catches.offer_open(), "тесты и пути: окно не ждёт игрока")
	assert_false(WorldState.has_item("coins"), "показал — отобрали")


func test_bad_data_is_reported() -> void:
	var catches: Dictionary = ArcData.load_json("catches.json")
	catches["search"] = {"traits": ["no_such_trait"], "knows_acts": ["no_act"], "zones": ["no_zone"], "oops": 1}
	ArcData.overlay["catches.json"] = catches
	var errors: Array[String] = []
	Searches.load_arc(errors)
	var all: String = ", ".join(errors)
	for bit: String in ["no_such_trait", "no_act", "no_zone", "oops"]:
		assert_true(all.contains(bit), bit)


func test_snapshot_round_trip() -> void:
	var st: SearchesState = SearchesState.of()
	st.by = WHO
	st.why = "knows"
	st.until = 123
	st.rest = {"sivy": 77}
	var out: Dictionary = {}
	st.snapshot_into(out)
	var back: SearchesState = SearchesState.new()
	back.restore_from(JSON.parse_string(JSON.stringify(out)))
	assert_eq(back.by, WHO)
	assert_eq(back.why, "knows")
	assert_eq(back.until, 123)
	assert_eq(int(back.rest["sivy"]), 77)
