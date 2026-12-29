extends GutTest
## Проверяем переходы на штатных скелетах, включая итоговую позу модификаторов.


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	WorldState.combat = {}


func test_noah_guard_keeps_mixamo_knife_idle_from_hips_to_hands() -> void:
	var view := WorldView.new()
	add_child_autofree(view)
	view.set_process(false)
	WorldState.items.knives = 4
	WorldState.combat = {"noah":true}
	var fig := view.figure
	var mixer := fig._noah_anim
	fig.animate(0.)
	var guard := mixer.get_animation(mixer.current_animation)
	var raw := PersonFigure.Style.WEAPONS.get_animation("knife_idle")
	assert_eq(guard.length, raw.length)
	assert_eq(guard.get_meta(&"source", ""), "knife_idle")
	var sk := fig._noah_skeleton
	for bone: String in ["Hips", "Spine", "Head", "LeftHand", "RightHand"]:
		var id := sk.find_bone(bone)
		var error := 0.
		for i: int in 30:
			var t := raw.length * i / 30.
			var a := NoahFigure.bone_pose_at(raw, sk, id, t)
			var b := NoahFigure.bone_pose_at(guard, sk, id, t)
			error = maxf(error, a.basis.get_rotation_quaternion().angle_to(b.basis.get_rotation_quaternion()))
		assert_lt(rad_to_deg(error), .1, bone)


func test_attack_recovery_keeps_arms_out_of_bind_pose() -> void:
	var view := WorldView.new()
	add_child_autofree(view)
	view.set_process(false)
	WorldState.items.knives = 4
	WorldState.combat = {"noah":true}
	for role: String in PersonFigure.Style.data.balance:
		var hero := role == "noah"
		var node := view.noah if hero else Node3D.new()
		var fig := PersonFigure.new()
		if not hero:
			view.add_child(node)
			assert_true(fig.build_model(node, role, 0, true, role), role)
			fig.show_gear(true)
		var sk := view.figure._noah_skeleton if hero else fig.skeleton
		var mixer := view.figure._noah_anim if hero else fig._anim
		var weapon := "" if hero or fig.equipment == null else fig.equipment.weapon
		var bow := weapon in ["bow", "shortbow"]
		var data := {"node":node, "figure":fig}
		if hero:
			data.figure = view.figure
		WorldView.Motion.ready(mixer, bow, weapon)
		mixer.advance(.55)
		var guard := mixer.current_animation
		var attacks := [WorldView.Motion.SLASH]
		if hero:
			attacks = [WorldView.Motion.STABBING, WorldView.Motion.STAB, WorldView.Motion.CUT]
		elif bow:
			attacks = [WorldView.Motion.SHOT]
		elif weapon in ["hunter", "thrower"]:
			attacks = [WorldView.Motion.STAB, WorldView.Motion.CUT]
		elif weapon == "spear":
			attacks = [WorldView.Motion.SPEAR]
		elif weapon == "heavy_axe":
			attacks = [WorldView.Motion.CHOP]
		elif weapon == "":
			attacks = [WorldView.Motion.PUNCH]
		for attack: String in attacks.duplicate():
			if mixer.has_animation("fight/alt_" + attack):
				attacks.append("alt_" + attack)
			if mixer.has_animation("fight/close_" + attack):
				attacks.append("close_" + attack)
		var closest := INF
		for attack: String in attacks:
			var clip := attack.trim_prefix("alt_").trim_prefix("close_")
			WorldView.Motion.play(data, clip, 1., attack.begins_with("alt_"), attack.begins_with("close_"))
			assert_true(WorldView.Motion.acting(mixer), role + "/" + attack)
			for i: int in 48:
				if not WorldView.Motion.acting(mixer):
					WorldView.Motion.ready(mixer, bow, weapon)
				mixer.advance(1./30.)
				if i < 27:
					continue
				var angle := 0.
				for bone: String in ["LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm"]:
					var id := sk.find_bone(bone)
					var bind := sk.get_bone_rest(id).basis.get_rotation_quaternion()
					angle = maxf(angle, bind.angle_to(sk.get_bone_pose_rotation(id)))
				closest = minf(closest, angle)
			assert_eq(mixer.current_animation, guard, role + "/" + attack)
		assert_gt(rad_to_deg(closest), 5., role)
		if not hero:
			node.free()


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
