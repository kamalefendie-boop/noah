extends GutTest
## Призрачный силуэт бойца, пропавшего из виду: стоит там, где боец на самом деле (#513).

var view: WorldView


func before_each() -> void:
	TestKit.reset()
	WorldState.step = Clock.time_to_step(2, 12, 0)
	Combat.no_quiet = true
	Head.life = 3
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.items["knives"] = 4
	Combat.start("goblin_ravine")
	view = WorldView.new()
	add_child_autofree(view)


func after_each() -> void:
	WorldState.combat = {}


func _enemy() -> String:
	for uid: String in WorldState.combat["units"]:
		if Combat.active(WorldState.combat, uid) and Combat.opponents(WorldState.combat, uid, Combat.NOAH) \
				and str(WorldState.combat["units"][uid].get("npc", "")) == "":
			return uid
	return ""


## Поставить бойца перед Ноем и повернуть Ноя к нему или спиной.
func _face(uid: String, front: bool) -> void:
	var me: Vector2i = CombatGrid.noah()
	var u: Dictionary = WorldState.combat["units"][uid]
	WorldState.noah_dir = Rules.dir_towards(me, Vector2i(int(u["x"]), int(u["y"])))
	if not front:
		WorldState.noah_dir = (WorldState.noah_dir + 4) % 8
	WorldState.noah_heading = WorldState.noah_dir


func _seen_enemy() -> String:
	for uid: String in WorldState.combat["units"]:
		if not Combat.opponents(WorldState.combat, uid, Combat.NOAH):
			continue
		_face(uid, true)
		if Combat.noah_sees(uid):
			return uid
	return ""


func test_ghost_follows_the_real_place_of_an_unseen_enemy() -> void:
	var uid: String = _seen_enemy()
	assert_ne(uid, "", "есть враг на виду")
	view._update_units()
	assert_false(view.ghosts.ghost_shown(uid), "врага видно — призрака нет")
	var print_before: String = WorldState.fingerprint()
	var u: Dictionary = WorldState.combat["units"][uid]
	_face(uid, false)
	assert_false(Combat.noah_sees(uid))
	view._update_units()
	assert_true(view.ghosts.ghost_shown(uid), "отвернулся — остался силуэт")
	# Враг перешёл за спиной: силуэт идёт за ним.
	var x: int = int(u["x"])
	u["x"] = x + 1
	view._update_units()
	view.ghosts._process(5.0)
	var node: Node3D = view.ghosts.spots[uid]["node"]
	assert_true(node.position.is_equal_approx(CombatGrid.center(Vector2i(x + 1, int(u["y"])))), "силуэт на настоящем месте")
	assert_false(Combat.noah_sees(uid), "целью от этого не становится")
	u["x"] = x
	_face(uid, true)
	view._update_units()
	assert_false(view.ghosts.ghost_shown(uid), "снова на виду — силуэта нет")
	assert_eq(WorldState.fingerprint(), print_before, "мир от показа не меняется")


func test_never_seen_enemy_leaves_no_ghost_and_end_of_fight_clears() -> void:
	var uid: String = _enemy()
	assert_ne(uid, "")
	view.ghosts.clear()
	_face(uid, false)
	view._update_units()
	assert_false(view.ghosts.ghost_shown(uid), "не видел — не знает, где стоит")
	_seen_enemy()
	view._update_units()
	assert_false(view.ghosts.spots.is_empty())
	WorldState.combat = {}
	view._update_units()
	assert_true(view.ghosts.spots.is_empty())


## Силуэт — подсказка игроку, в воспоминание Ноя он не попадает (#522).
func test_ghost_is_not_seen_by_noahs_own_eyes() -> void:
	var uid: String = _seen_enemy()
	view._update_units()
	_face(uid, false)
	view._update_units()
	assert_true(view.ghosts.ghost_shown(uid))
	for part: Node in (view.ghosts.spots[uid]["node"] as Node).find_children("*", "MeshInstance3D", true, false):
		assert_eq((part as MeshInstance3D).layers, 1 << (WorldView.DARK_LAYER - 1))
