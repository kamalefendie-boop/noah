extends GutTest
## Эффекты тушью (#179): атласы и описание проверяются, вариант — от ключа, без графики эффектов нет.


func test_data_and_atlases() -> void:
	assert_eq(InkFx.check(), [] as Array[String])


func test_frames_match_the_atlas_width() -> void:
	assert_eq(InkFx.frames_of("fx_blood_splash_a"), 8)
	assert_eq(InkFx.frames_of("fx_blood_pool_a"), 6)
	assert_eq(InkFx.frames_of("fx_oil_puddle_a"), 1)


func test_variant_is_deterministic() -> void:
	var a: int = InkFx.pick("blood_splash", "combat:3:hit:2")
	assert_eq(InkFx.pick("blood_splash", "combat:3:hit:2"), a, "тот же ключ — тот же вариант")
	assert_between(a, 0, 2)
	var seen: Dictionary = {}
	for i: int in range(30):
		seen[InkFx.pick("blood_splash", "k%d" % i)] = true
	assert_eq(seen.size(), 3, "все три варианта встречаются")
	assert_eq(InkFx.pick("blunt_hit", "x"), 0, "один вариант")


func test_headless_shows_nothing() -> void:
	var root: Node3D = Node3D.new()
	add_child_autofree(root)
	assert_false(InkFx.can_show())
	assert_null(InkFx.fly(root, "blood_splash", Vector3.ZERO, Vector3.RIGHT, "k"))
	assert_null(InkFx.ground(root, "blood_pool", Vector3.ZERO, "k"))
	assert_eq(root.get_child_count(), 0)


func test_bad_data_is_reported() -> void:
	var d: Dictionary = ArcData.load_json(InkFx.FILE)
	d["effects"]["bad"] = {"files": ["fx_nothing"], "kind": "flying", "color": "green"}
	ArcData.overlay[InkFx.FILE] = d
	assert_eq(InkFx.check().size(), 3)
	ArcData.overlay.erase(InkFx.FILE)
	InkFx.check()


# --- исход удара для показа (#179) -----------------------------------------------------

const FIGHT: String = "test_fx_fight"


func _fight(units: Array) -> Dictionary:
	TestKit.reset()
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"
	WorldState.noah_x = 20
	WorldState.noah_y = 30
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "units": units,
			"ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	Combat.showing = true
	Combat.show_events.clear()
	return WorldState.combat


func _unit(id: String, cell: Array, side: String, armor: String) -> Dictionary:
	var u: Dictionary = {"id": id, "name": id, "kind": "human", "cell": cell, "dir": 4, "armor": armor,
			"wounds_max": 2, "ai": "melee", "reach": 1, "power": 2, "cause": "goblin_blade"}
	if side != "":
		u["side"] = side
	return u


func _last_hit() -> Dictionary:
	for i: int in range(Combat.show_events.size() - 1, -1, -1):
		if str(Combat.show_events[i]["k"]) == "hit":
			return Combat.show_events[i]
	return {}


func test_hit_event_carries_the_outcome() -> void:
	var c: Dictionary = _fight([_unit("m", [10, 18], "ours", "none"), _unit("g", [11, 18], "", "plate")])
	CombatStrikes.strike(c, "m", "g")
	assert_eq(str(_last_hit().get("fx", "")), "armor", "латы держат")
	c["units"]["g"]["armor"] = "none"
	CombatStrikes.strike(c, "m", "g")
	assert_eq(str(_last_hit().get("fx", "")), "blood")
	assert_false(bool(_last_hit().get("killed", false)))
	CombatStrikes.strike(c, "m", "g")
	assert_true(bool(_last_hit().get("killed", false)), "убит — лужа крови")
	Combat.combats.erase(FIGHT)
	WorldState.combat = {}
	Combat.showing = false


## Шаг 3 (#179): пыль из-под ног — только на бегу, по соседней клетке и вне боя; пыль падения — летящая.
func test_run_dust_only_when_running_out_of_combat() -> void:
	var run: int = int(Grid.STEPS_PER_CELL["run"])
	var walk: int = int(Grid.STEPS_PER_CELL["walk"])
	assert_true(WorldView.run_dust_due(Vector2i(3, 3), Vector2i(4, 4), run, false))
	assert_false(WorldView.run_dust_due(Vector2i(3, 3), Vector2i(4, 4), walk, false), "шагом — без пыли")
	assert_false(WorldView.run_dust_due(Vector2i(3, 3), Vector2i(4, 4), run, true), "в бою — своя подача")
	assert_false(WorldView.run_dust_due(Vector2i(3, 3), Vector2i(9, 9), run, false), "откат или прыжок — не шаг")
	assert_false(WorldView.run_dust_due(Vector2i(-1, -1), Vector2i(4, 4), run, false), "первая клетка вида")
	for id: String in ["dust_run", "dust_fall"]:
		assert_eq(str(InkFx.effect(id).get("kind", "")), "fly", id)


## Шаг 4 (#179): по воде — всплеск вместо пыли; раненый оставляет капли крови через клетку.
func test_water_and_blood_under_feet() -> void:
	var run: int = int(Grid.STEPS_PER_CELL["run"])
	var walk: int = int(Grid.STEPS_PER_CELL["walk"])
	assert_eq(WorldView.step_fx(Vector2i(3, 3), Vector2i(4, 3), walk, false, "water", 0), ["water_splash"] as Array[String])
	assert_eq(WorldView.step_fx(Vector2i(3, 3), Vector2i(4, 3), run, false, "water", 0), ["water_splash"] as Array[String],
			"по воде — не пыль")
	assert_eq(WorldView.step_fx(Vector2i(3, 3), Vector2i(4, 3), walk, true, "water", 0), ["water_splash"] as Array[String],
			"и в бою")
	assert_eq(WorldView.step_fx(Vector2i(4, 4), Vector2i(5, 4), walk, false, "grass", 2), ["blood_drip"] as Array[String])
	assert_eq(WorldView.step_fx(Vector2i(4, 5), Vector2i(5, 5), walk, false, "grass", 2), [] as Array[String], "через клетку")
	assert_eq(WorldView.step_fx(Vector2i(4, 4), Vector2i(5, 4), walk, false, "grass", 0), [] as Array[String], "цел — без крови")
	assert_eq(WorldView.step_fx(Vector2i(4, 4), Vector2i(9, 4), walk, false, "water", 2), [] as Array[String], "не шаг")
	assert_eq(str(InkFx.effect("water_splash").get("kind", "")), "fly")
	assert_eq(str(InkFx.effect("blood_drip").get("kind", "")), "ground")


func test_paper_motion_keeps_weapon_frames_sharp() -> void:
	for id:String in ["arrow_streak","blunt_hit","blood_splash","swing_trail","armor_hold"]:
		assert_eq(InkFx.family(id),0)
	assert_eq(InkFx.family("dust_run"),InkFx.family("dust_fall"))
	assert_ne(InkFx.family("dust_run"),0)
	assert_ne(InkFx.family("water_splash"),InkFx.family("breath_loop"))
