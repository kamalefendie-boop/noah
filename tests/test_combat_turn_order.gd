extends GutTest
## Очередь хода не зависит от порядка ключей после загрузки (аудит К1, #111).

const FIGHT: String = "test_turn_order"


func before_each() -> void:
	TestKit.reset()
	WorldState.step = Clock.time_to_step(2, 12, 0)
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"


func after_each() -> void:
	Combat.combats.erase(FIGHT)
	WorldState.combat = {}


func _goblin(id: String, cell: Array) -> Dictionary:
	return {"id": id, "name": id, "kind": "goblin", "cell": cell, "dir": 4, "armor": "none",
			"wounds_max": 3, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1}


## Два врага на равной дистанции, в файле боя — не по алфавиту.
func _start() -> Dictionary:
	WorldState.noah_wounds = 0
	WorldState.noah_x = 9
	WorldState.noah_y = 18
	WorldState.noah_dir = 0
	WorldState.noah_heading = 0
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "enemy",
			"units": [_goblin("zz", [13, 18]), _goblin("aa", [5, 18])], "ours": [] as Array[String],
			"on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	return WorldState.combat


func test_equal_distance_keeps_entry_order() -> void:
	var c: Dictionary = _start()
	var order: Array[String] = Combat._turn_order(c)
	assert_lt(order.find("zz"), order.find("aa"), "равные по дистанции — в порядке файла боя")


func test_order_survives_json_round_trip() -> void:
	var c: Dictionary = _start()
	var before: Array[String] = Combat._turn_order(c)
	# Сохранение пишет ключи по алфавиту: «aa» окажется раньше «zz».
	var loaded: Dictionary = Combat.normalize(JSON.parse_string(JSON.stringify(c, "", true)))
	assert_eq(Combat._turn_order(loaded), before, "после загрузки очередь та же")


func test_old_save_without_order_gets_numbers() -> void:
	var c: Dictionary = _start()
	var raw: Dictionary = JSON.parse_string(JSON.stringify(c))
	for uid: Variant in raw["units"]:
		(raw["units"][uid] as Dictionary).erase("order")
	var loaded: Dictionary = Combat.normalize(raw)
	var seen: Dictionary = {}
	for uid: Variant in loaded["units"]:
		var n: int = int(loaded["units"][uid]["order"])
		assert_true(n >= 0 and not seen.has(n), "у каждого бойца свой номер")
		seen[n] = true


func test_order_is_not_in_fingerprint() -> void:
	var c: Dictionary = _start()
	var fp: String = Combat._fp(c)
	for uid: Variant in c["units"]:
		c["units"][uid]["order"] = int(c["units"][uid]["order"]) + 7
	assert_eq(Combat._fp(c), fp, "отпечаток хода не зависит от номера вступления")
