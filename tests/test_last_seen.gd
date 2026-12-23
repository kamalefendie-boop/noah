extends GutTest
## Призрачный силуэт бойца, пропавшего из виду (отыгрыш автора 23.12.2026).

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


func test_ghost_marks_the_last_seen_place_and_goes_away() -> void:
	var uid: String = _seen_enemy()
	assert_ne(uid, "", "есть враг на виду")
	view._update_units()
	assert_false(view.last_seen.ghost_shown(uid), "врага видно — призрака нет")
	var print_before: String = WorldState.fingerprint()
	var u: Dictionary = WorldState.combat["units"][uid]
	var was: Vector2i = Vector2i(int(u["x"]), int(u["y"]))
	_face(uid, false)
	assert_false(Combat.noah_sees(uid))
	view._update_units()
	assert_true(view.last_seen.ghost_shown(uid), "отвернулся — остался силуэт")
	assert_eq(view.last_seen.spots[uid]["at"], was)
	# Враг ушёл за спиной: силуэт стоит на прежнем месте и нового не выдаёт.
	var x: int = int(u["x"])
	u["x"] = x + 1
	view._update_units()
	assert_eq(view.last_seen.spots[uid]["at"], was)
	# Ной смотрит на прежнее место, а там пусто.
	var y: int = int(u["y"])
	u["x"] = 1
	u["y"] = 1
	WorldState.noah_dir = Rules.dir_towards(CombatGrid.noah(), was)
	WorldState.noah_heading = WorldState.noah_dir
	view._update_units()
	assert_false(view.last_seen.ghost_shown(uid), "место на виду и пустое — силуэт пропал")
	u["x"] = x
	u["y"] = y
	_face(uid, true)
	assert_eq(WorldState.fingerprint(), print_before, "мир от показа не меняется")


func test_never_seen_enemy_leaves_no_ghost_and_end_of_fight_clears() -> void:
	var uid: String = _enemy()
	assert_ne(uid, "")
	view.last_seen.clear()
	_face(uid, false)
	view._update_units()
	assert_false(view.last_seen.ghost_shown(uid), "не видел — не знает, где стоит")
	_seen_enemy()
	view._update_units()
	assert_false(view.last_seen.spots.is_empty())
	WorldState.combat = {}
	view._update_units()
	assert_true(view.last_seen.spots.is_empty())
