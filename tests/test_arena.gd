extends GutTest
## Пробные бои (#528): каждый собирается без ошибок, играется до конца и повторяется одинаково.

const LIMIT: int = 60


func before_each() -> void:
	TestKit.reset(12345, true)


func after_each() -> void:
	Combat.no_quiet = false
	TestKit.reset()


func _start(id: String) -> void:
	assert_eq(ArenaSession.set_up(id), [] as Array[String], id)
	ArenaSession.begin(id)


## Простой игрок: бьёт ножом, кого достанет, иначе бросает, иначе подходит к ближнему.
func _bot() -> void:
	var c: Dictionary = WorldState.combat
	var foes: Array[String] = []
	for uid: String in Combat.unit_ids(c):
		if Combat.active(c, uid) and Combat.opponents(c, Combat.NOAH, uid):
			foes.append(uid)
	for uid: String in foes:
		if Combat.can_stab(uid):
			World.submit("cstab:" + uid)
			World.submit("cend")
			return
	for uid: String in foes:
		if Combat.can_throw(uid):
			World.submit("cthrow:%s,body,hit" % uid)
			World.submit("cend")
			return
	var best: Vector2i = CombatGrid.noah(c)
	var near: int = 9999
	for cell: Vector2i in CombatNoah.noah_reach():
		for uid: String in foes:
			var d: Vector2i = (Combat.pos(c, uid) - cell).abs()
			if maxi(d.x, d.y) < near:
				near = maxi(d.x, d.y)
				best = cell
	World.submit("cmove:%d,%d" % [best.x, best.y])
	World.submit("cend")


func _play(id: String) -> String:
	_start(id)
	if not Combat.is_active():
		var q: Dictionary = WorldState.quiet_combat
		CombatFatigue.resume(q, Combat.NOAH, "")
	var turns: int = 0
	var guard: int = 0
	var life: int = Head.life
	while Combat.is_active() and Head.life == life and turns < LIMIT and guard < 40000:
		if Combat.is_grab():
			World.submit("cgrab:free")
		elif CombatDodge.is_asking():
			World.submit("cdodge:no")
		elif Combat.is_noah_turn():
			turns += 1
			_bot()
		World.step()
		guard += 1
	var end: String = "смерть" if Head.life != life else ("идёт" if Combat.is_active() else "конец")
	return "%s, ходов %d, ран %d, %s" % [end, turns, WorldState.noah_wounds, WorldState.fingerprint().substr(0, 10)]


func test_every_fight_plays_to_the_end_and_repeats() -> void:
	assert_gt(ArenaSession.fights().size(), 5)
	for f: Dictionary in ArenaSession.fights():
		var id: String = str(f["id"])
		var first: String = _play(id)
		gut.p("%s: %s" % [id, first])
		assert_false(first.begins_with("идёт"), id)
		assert_eq(_play(id), first, id + " — повтор")


func test_only_the_quiet_fight_starts_unnoticed() -> void:
	for f: Dictionary in ArenaSession.fights():
		_start(str(f["id"]))
		assert_eq(Combat.is_active(), not bool(f.get("quiet", false)), str(f["id"]))
		var at: Vector2i = WorldState.noah_cell()
		assert_eq(at, Vector2i(int(f["noah"][0]), int(f["noah"][1])), "Ной на своей клетке")


func test_leaving_returns_the_players_files() -> void:
	ArenaSession.enter(TestKit.run_path("arena/"))
	assert_string_contains(LoopManager.save_path, "arena")
	_start("duel")
	ArenaSession.leave()
	assert_eq(LoopManager.save_path, LoopManager.DEFAULT_SAVE_PATH)
	assert_eq(Outcomes.gift_path, Outcomes.DEFAULT_GIFT_PATH)
	assert_false(Combat.combats.has("duel"))
	assert_false(Combat.no_quiet)


func test_leave_arena_keeps_the_draft_profile() -> void:
	var save := LoopManager.save_path
	var gift := Outcomes.gift_path
	LoopManager.save_path = "user://draft.json"
	ArenaSession.enter(TestKit.run_path("arena/"))
	ArenaSession.leave()
	assert_eq(LoopManager.save_path, "user://draft.json")
	assert_eq(Outcomes.gift_path, "user://draft_memory.json")
	LoopManager.reset(save)
	Outcomes.reset(gift)


func test_the_list_fits_the_smallest_window() -> void:
	var menu: ArenaMenu = ArenaMenu.new()
	add_child_autofree(menu)
	menu.show_list()
	await wait_process_frames(3)
	assert_eq(menu.buttons.size(), ArenaSession.fights().size())
	assert_lte(menu._list.size.y, 700.0, "список и «В главное меню» помещаются в 720 точек")


func test_arena_waits_for_last_contact_and_does_not_stage_the_eye_camera() -> void:
	_start("duel")
	var view := WorldView.new()
	add_child_autofree(view)
	var stage := preload("res://scenes/arena/arena.gd").new()
	autofree(stage)
	# Стенд обходит _prepare_scene(). До создания слоя меню не держит бесхозный узел.
	assert_null(stage._intent)
	stage._intent = CombatIntent.new()
	stage.add_child(stage._intent)
	stage._view = view
	var events: Array[String] = []
	view.contact_shown.connect(func(who: String, target: String, kind: String, _at: Vector3) -> void:
		events.append(who + "/" + target + "/" + kind))
	var hit := {"k":"hit", "who":"a_duel", "target":Combat.NOAH, "fx":"blood"}
	Combat.show_events.assign([hit])
	stage._on_death_presenting({"by":"a_duel", "way":"blade", "cell":[60,85], "hit_from":[65,84]})
	assert_true(view.held)
	assert_false(view.figure._noah_dying)
	assert_false(hit.has("killed"))
	assert_gt(view.motion.contact, 0.)
	stage._process(view.motion.contact - .005)
	assert_true(events.is_empty())
	stage._process(.01)
	assert_true(view.figure._noah_dying)
	stage._process(2.)
	assert_eq(events, ["a_duel/noah/blood"] as Array[String])
	assert_null(stage._finisher)
	Combat.show_events.clear()
