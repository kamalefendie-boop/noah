extends GutTest

const Trial := preload("res://scenes/horst_ik/targets.gd")


func test_native_trial_only_for_horst() -> void:
	TestKit.reset()
	var before := WorldState.fingerprint()
	for key: String in ["horst", "knight"]:
		var actor := Node3D.new()
		add_child_autofree(actor)
		var fig := PersonFigure.new()
		var saved := Trial.enabled
		Trial.enabled = true
		var built := fig.build_model(actor, key, 0, true)
		Trial.enabled = saved
		assert_true(built)
		var controller := fig.skeleton.get_node_or_null(^"HorstIK") as Trial
		if key != "horst":
			assert_null(controller)
			continue
		assert_not_null(controller)
		assert_true(fig.draw_weapon())
		fig.show_gear(true)
		var mixer := fig._anim
		var t := mixer.get_animation(mixer.current_animation).get_marker_time(&"grip")
		mixer.seek(t + .04, true)
		fig.equipment.sync_draw()
		await get_tree().process_frame
		await get_tree().process_frame
		for chain: TwoBoneIK3D in [controller.arms, controller.legs]:
			assert_true(chain.active)
			assert_eq(chain.get_setting_count(), 2)
			for i: int in 2:
				var target := chain.get_node(chain.get_target_node(i)) as Marker3D
				assert_true(target.global_transform.is_finite())
				assert_true(chain.get_node(chain.get_pole_node(i)) is Marker3D)
				assert_gt(chain.get_end_bone(i), 0)
				if chain == controller.arms:
					assert_same(target.get_parent(), fig.equipment.main)
		fig.show_gear(false)
		await get_tree().process_frame
		await get_tree().process_frame
		assert_false(controller.arms.active)
	assert_eq(WorldState.fingerprint(), before)
