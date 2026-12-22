extends GutTest
## Проверяем переходы на штатных скелетах, включая итоговую позу модификаторов.


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	WorldState.combat = {}


func test_throw_starts_in_the_visible_guard() -> void:
	var view := WorldView.new()
	add_child_autofree(view)
	view.set_process(false)
	var fig := view.figure
	var gear := fig._held_knife
	var mixer := fig._noah_anim
	var sk := fig._noah_skeleton
	WorldState.items.knives = 4
	WorldState.combat = {"noah":true}
	for key: String in ["noah_throw","noah_throw_close","noah_throw_precise"]:
		mixer.play("idle", 0.)
		fig.animate(0.)
		for i: int in 51:
			mixer.advance(1./60.)
		assert_eq(mixer.current_animation, "fight/" + WorldView.Motion.GUARD)
		gear._process_modification()
		var before := gear.main.transform.orthonormalized()
		var wrist := sk.find_bone("RightHand")
		var hand := sk.get_bone_global_pose(wrist).origin
		fig.throw_knife(1.4 if key.ends_with("close") else 3., "precise" if key.ends_with("precise") else "body", false)
		assert_eq(mixer.current_animation, key)
		var clip := mixer.get_animation(key)
		assert_eq(gear.release_time, clip.get_marker_time(&"release"))
		var after := gear.main.transform.orthonormalized()
		assert_lt(before.basis.get_rotation_quaternion().angle_to(after.basis.get_rotation_quaternion()), deg_to_rad(10.), key)
		assert_lt(hand.distance_to(sk.get_bone_global_pose(wrist).origin), .03, key)


func test_draw_blends_wrist_and_secondary_item_before_grip() -> void:
	for role: String in ["archer","goblin_archer","knight"]:
		var actor := Node3D.new()
		add_child(actor)
		var fig := PersonFigure.new()
		assert_true(fig.build_model(actor, role, 0, true), role)
		fig.show_gear(false)
		fig._anim.advance(.65)
		assert_true(fig.draw_weapon())
		var gear := fig.equipment
		var sk := fig.skeleton
		var id := sk.find_bone("LeftHand")
		var before := sk.get_bone_pose_rotation(id)
		gear._process_modification()
		assert_lt(before.angle_to(sk.get_bone_pose_rotation(id)), deg_to_rad(3.), role)
		assert_false(gear._accessories.is_empty())
		for at: float in [0., .18, .32]:
			fig._anim.seek(at, true)
			gear.sync_draw()
			for mesh: GeometryInstance3D in gear._accessories:
				assert_eq(mesh.visible, at > 0., role)
				assert_almost_eq(mesh.transparency, 1. - smoothstep(.06,.30,at), .001, role)
		actor.free()


func test_run_does_not_pull_the_raised_foot_back_to_the_previous_stride() -> void:
	var actor := Node3D.new()
	add_child(actor)
	var fig := PersonFigure.new()
	assert_true(fig.build_model(actor, "goblin_scavenger", 8, true, "goblin_scavenger"))
	fig.show_gear(false)
	fig.settle()
	var sk := fig.skeleton
	var knee := sk.find_bone("RightLowerLeg")
	var last := Quaternion.IDENTITY
	var peak := 0.
	for i: int in 193:
		actor.position.z += (0. if i < 50 else (1.72 if i < 187 else 4.65)) / 60.
		fig.animate(1./60., false, false)
		fig._anim.advance(1./60.)
		if fig._ground.active:
			fig._ground._process_modification()
		var q := sk.get_bone_pose_rotation(knee)
		if i >= 187 and i < 190:
			peak = maxf(peak, last.angle_to(q))
		last = q
	assert_eq(fig._anim.current_animation,"run")
	assert_lt(peak, deg_to_rad(40.))
	actor.free()


func test_sleep_releases_elbow_before_modifier_stops() -> void:
	var actor := Node3D.new()
	add_child(actor)
	var fig := PersonFigure.new()
	assert_true(fig.build_model(actor, "archer", 16, true, "archer"))
	fig.show_gear(false)
	var sk := fig.skeleton
	var routine := preload("res://scenes/levels/camp_motion.gd").new()
	routine.attach(sk, 16)
	routine.mode = "sleep"
	routine.clips.bed_slot = 2
	routine.clips.time = 10.77
	routine.active = true
	routine.pose_weight = .005
	var id := sk.find_bone("LeftLowerArm")
	var before := sk.get_bone_pose_rotation(id)
	routine._process_modification()
	assert_lt(before.angle_to(sk.get_bone_pose_rotation(id)), deg_to_rad(2.))
	actor.free()
