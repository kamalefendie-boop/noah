extends GutTest
const Sight = preload("res://scenes/foresight.gd")
const Motion = preload("res://scenes/combat_motion.gd")
const ID := "test_memory_edge"
const FOE := "sentry"
var fight: Dictionary


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true
	WorldState.noah_x = 9
	WorldState.noah_y = 18
	WorldState.noah_dir = 0
	WorldState.noah_heading = 0
	Combat.combats[ID] = {"label":"Показ", "zone":"camp", "attacker":"noah",
			"subdivision":1, "round_steps":16, "ours":[] as Array[String],
			"on_win":[] as Array[Dictionary], "on_flee":[] as Array[Dictionary],
			"units":[{"id":FOE, "name":"Страж", "cell":[10,18], "dir":4, "kind":"goblin",
					"wounds_max":3, "armor":"none", "ai":"melee", "side":"enemy", "cause":"goblin_arrow"}]}
	Combat.start(ID)
	fight = WorldState.combat
	CombatDodge.ask(fight, FOE)


func after_each() -> void:
	Combat.no_quiet = false
	TestKit.reset()


func test_only_a_blow_already_known_at_the_question() -> void:
	assert_false(Sight.remembered(fight, FOE))
	CombatDodge.learn(fight, FOE)
	assert_false(Sight.remembered(fight, FOE), "просто увидел в этой жизни")
	Head.total_lives += 1
	var before := fight.duplicate(true)
	var memory := Head.combat_memory.duplicate(true)
	assert_true(Sight.remembered(fight, FOE))
	assert_eq(fight, before)
	assert_eq(Head.combat_memory, memory)
	assert_false(Sight.remembered(fight, "another"))
	fight.phase = "noah"
	assert_false(Sight.remembered(fight, FOE))
	assert_false(Sight.remembered({}, FOE))


func test_wounding_blow_is_known_now_but_does_not_reveal_other_swings() -> void:
	CombatDodge.learn(fight, FOE, true)
	assert_true(Sight.remembered(fight, FOE))
	fight.units[FOE].blows = ["sweep"]
	assert_false(Sight.remembered(fight, FOE))
	CombatDodge.learn(fight, FOE, true)
	assert_true(Sight.remembered(fight, FOE))
	fight.units[FOE].blows = ["lunge"]
	assert_false(Sight.remembered(fight, FOE))


func test_smoke_on_either_end_and_archers_hide_the_projection() -> void:
	CombatDodge.learn(fight, FOE, true)
	fight.smoke = [[9,18,9]]
	assert_false(Sight.remembered(fight, FOE))
	fight.smoke = [[10,18,9]]
	assert_false(Sight.remembered(fight, FOE))
	fight.smoke = []
	assert_true(Sight.remembered(fight, FOE))
	fight.units[FOE].ai = "ranged"
	assert_false(Sight.remembered(fight, FOE))


func test_no_focus_on_hidden_attackers_side_hits_or_turns() -> void:
	var lane := Motion.new()
	lane.contact = .37
	lane.attacker = Node3D.new()
	lane.victim = Node3D.new()
	add_child_autofree(lane.attacker)
	add_child_autofree(lane.victim)
	lane.event = {"k":"hit", "fx":"armor", "who":FOE, "target":Combat.NOAH}
	assert_true(Sight.in_focus(lane))
	lane.attacker.hide()
	assert_false(Sight.in_focus(lane))
	lane.attacker.show()
	lane.victim.hide()
	assert_false(Sight.in_focus(lane))
	lane.victim.show()
	lane.event.at_hit = true
	assert_false(Sight.in_focus(lane))
	lane.event = {"k":"face"}
	assert_false(Sight.in_focus(lane))
	lane.event = {"k":"hit", "fx":"push", "who":FOE, "target":Combat.NOAH}
	assert_false(Sight.in_focus(lane))


func test_clear_cancels_ink_at_once_and_restores_the_view() -> void:
	var screen := Sight.new()
	add_child_autofree(screen)
	screen._canvas()
	assert_eq(screen._paper.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	screen._weight = .5
	screen._shock = 1.0
	screen._asked = fight.blow
	screen.clear()
	assert_eq(screen._weight, 0.0)
	assert_eq(screen._shock, 0.0)
	assert_false(screen._paper.visible)
	assert_false(screen._print.visible)
	assert_false(screen._fill.visible)
	assert_true(screen._asked.is_empty())



func test_shadow_borrows_the_mesh_but_not_the_bones_and_cannot_hit() -> void:
	var sight := Sight.new()
	add_child_autofree(sight)
	for key: String in ["knight", "sivy", "goblin_chief", "spearman", "goblin", "horst", "beggar", "shchuka"]:
		var source := Node3D.new()
		add_child(source)
		var live := PersonFigure.new()
		assert_true(live.build_model(source, key, 0, true), key)
		live.show_gear(true)
		Motion.ready(live._anim, false, live.equipment.weapon)
		live._anim.advance(.31)
		sight._shadow = Node3D.new()
		sight.add_child(sight._shadow)
		sight._copy = PersonFigure.new()
		assert_true(sight._borrow(live), key)
		var impression := sight._copy
		assert_ne(impression.skeleton, live.skeleton, key)
		assert_eq(impression.skeleton.get_bone_count(), live.skeleton.get_bone_count())
		assert_eq(impression._anim.get_animation_library(&"fight"), live._anim.get_animation_library(&"fight"))
		assert_eq(impression.model.get_node(^"%GeneralSkeleton"), impression.skeleton)
		assert_gt(impression.equipment.main.get_child_count(), 0, key)
		var before := live._anim.current_animation_position
		var pos := live.skeleton.get_bone_pose_position(0)
		impression.skeleton.set_bone_pose_position(0, pos + Vector3.UP)
		Motion.ready(impression._anim, false, impression.equipment.weapon)
		impression._anim.advance(.18)
		assert_eq(live._anim.current_animation_position, before)
		assert_eq(live.skeleton.get_bone_pose_position(0), pos)
		assert_true(CombatDodge.is_asking())
		sight._drop()
		source.free()



func test_removed_actor_during_dissolve_is_not_a_visible_target() -> void:
	var actor := Node3D.new()
	add_child(actor)
	assert_true(Sight._seen(actor))
	actor.free()
	assert_false(Sight._seen(actor))
