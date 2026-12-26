extends GutTest
## Экран боя (#646): «Конец хода» под курсором показывает, кто достанет; знак «открыт»; последние силы — красным.
const Camp = preload("res://scenes/exploration/exploration.gd")
const FIGHT: String = "test_warn"

var _camp: Camp
var _screen: SubViewport
var _panel: FightPanel


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true
	assert_true(LoopManager.save())
	_screen = SubViewport.new()
	_screen.size = Vector2i(1152, 648)
	_screen.own_world_3d = true
	add_child_autofree(_screen)
	_camp = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Camp
	_screen.add_child(_camp)
	Clock.running = false
	for code: String in WorldState.npcs:
		WorldState.npcs[code]["out"] = "gone"
	WorldState.noah_x = 10
	WorldState.noah_y = 18
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	WorldState.items["knives"] = 4
	var unit: Dictionary = {"id": "g", "name": "g", "kind": "goblin", "cell": [8, 18], "dir": 0, "armor": "none",
			"wounds_max": 3, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1, "moves": 3}
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "units": [unit],
			"ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	_camp.set_process(false)
	_camp._update_player_view()
	_panel = _camp.fight_panel


func after_each() -> void:
	await wait_process_frames(2)
	Combat.combats.erase(FIGHT)
	Clock.running = false
	LoopManager.booted = false
	TestKit.reset()


func test_end_turn_tells_who_reaches_and_changes_nothing() -> void:
	var c: Dictionary = WorldState.combat
	Combat.place_unit(c, "g", CombatGrid.noah() + Vector2i.LEFT * 2)
	var before: String = WorldState.fingerprint()
	var got: Array[Dictionary] = _panel.warnings.ending()
	assert_eq(got.size(), 1)
	assert_eq(str(got[0]["answer"]), BattleReach.DODGE)
	c["noah_force"] = 0
	assert_eq(str(_panel.warnings.ending()[0]["answer"]), BattleReach.NONE, "ответ пересчитан под новые силы")
	c["noah_force"] = CombatForce.FULL
	assert_eq(WorldState.fingerprint(), before)


func test_open_sign_stands_while_he_is_open() -> void:
	var c: Dictionary = WorldState.combat
	Combat.place_unit(c, "g", CombatGrid.noah() + Vector2i.LEFT * 2)
	assert_eq(FightWarnings.open_ones(), [] as Array[String])
	CombatOpen.expose(c, "g", "missed")
	assert_eq(FightWarnings.open_ones(), ["g"] as Array[String])
	c["noah_force"] = 0
	assert_eq(FightWarnings.open_ones(), ["g", Combat.NOAH] as Array[String], "Ной без сил тоже открыт")
	CombatOpen.clear(c, "g")
	Combat.place_unit(c, "g", CombatGrid.noah() + Vector2i.RIGHT * 2)
	CombatOpen.expose(c, "g", "missed")
	assert_false(FightWarnings.open_ones().has("g"), "о том, кого не видно, молчит")


func test_last_forces_warn_on_the_portrait() -> void:
	assert_false(_panel.spends_last())
	_camp._noah_face.warned = true
	_camp._update_player_view()
	assert_false(_camp._noah_face.warned, "трат нет — рамка снята")
