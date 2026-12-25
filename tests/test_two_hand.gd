extends GutTest
## Двуручный топор Сивого (#661): обе ладони на древке, лезвие кромкой по ходу удара, без рывков.
const Pose = preload("res://scenes/cast_pose.gd")
const DT: float = 1. / 60.
var fig: PersonFigure
var mixer: AnimationPlayer
var sk: Skeleton3D
var gear: Node3D


func before_each() -> void:
	TestKit.reset()
	var actor := Node3D.new()
	add_child_autofree(actor)
	fig = PersonFigure.new()
	assert_true(fig.build_model(actor, "sivy"))
	fig.show_gear(true)
	mixer = fig._anim
	mixer.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	WorldView.Motion._install(mixer)
	sk = fig.skeleton
	gear = fig.equipment


func _haft() -> Array[Vector3]:
	var axe: Transform3D = gear.main.transform
	return [axe * Vector3(0., -.29, 0.), axe * Vector3(0., .66, 0.)]


## Насколько левая ладонь отошла от древка.
func _off() -> float:
	var palm: Transform3D = gear._palm(sk, "Left", gear.grip, false)
	var line := _haft()
	return palm.origin.distance_to(Geometry3D.get_closest_point_to_segment(palm.origin, line[0], line[1]))


func test_both_hands_hold_the_haft_in_stance_and_strikes() -> void:
	for clip: String in ["boss_idle", "boss_swing", "alt_boss_swing", "boss_back", "boss_left"]:
		mixer.play("fight/" + clip)
		var off := 0.
		var head := INF
		var body := INF
		var lower := INF
		for i: int in ceili(mixer.current_animation_length * 60.):
			mixer.seek(i * DT, true)
			gear._process_modification()
			var line := _haft()
			off = maxf(off, _off())
			var neck := Pose.point(sk, "Head")
			head = minf(head, neck.distance_to(Geometry3D.get_closest_point_to_segment(neck, line[0], line[1])))
			var near := Geometry3D.get_closest_points_between_segments(line[0], line[1], Pose.point(sk, "Hips"), Pose.point(sk, "UpperChest"))
			body = minf(body, near[0].distance_to(near[1]))
			var shaft := line[0].direction_to(line[1])
			lower = minf(lower, (Pose.point(sk, "RightMiddleProximal") - Pose.point(sk, "LeftMiddleProximal")).dot(shaft))
		assert_lt(off, .06, clip + " — левая ладонь на древке")
		assert_gt(head, .3, clip + " — топор мимо головы")
		assert_gt(body, .2, clip + " — топор не в теле")
		assert_gt(lower, .18, clip + " — левая ниже правой")


func test_edge_leads_the_blow() -> void:
	for clip: String in ["boss_swing", "alt_boss_swing"]:
		mixer.play("fight/" + clip)
		var hit := mixer.get_animation("fight/" + clip).get_marker_time(&"contact")
		mixer.seek(hit - DT, true)
		gear._process_modification()
		var before := _haft()[1]
		mixer.seek(hit, true)
		gear._process_modification()
		var axe: Basis = gear.main.transform.basis.orthonormalized()
		var path := (_haft()[1] - before).slide(axe.y).normalized()
		assert_gt(axe.z.dot(path), .86, clip)


## При ударе спереди левая в записи отпускает древко и возвращается. Ни там, ни на стыках топор не прыгает.
func test_axe_never_jumps_between_clips() -> void:
	var last := Vector3.INF
	for step: Array in [["boss_idle", .5, 0.], ["boss_front", 1.25, .22], ["boss_idle", .5, .22], ["boss_swing", 1.26, .055],
			["boss_idle", .5, .22], ["alt_boss_swing", 1.5, .055], ["boss_idle", .5, .22], ["boss_left", 1.18, .22], ["boss_idle", .5, .22]]:
		mixer.play("fight/" + str(step[0]), step[2])
		var jump := 0.
		for i: int in roundi(float(step[1]) * 60.):
			mixer.advance(DT)
			gear._process_modification()
			var tip := _haft()[1]
			if last != Vector3.INF:
				jump = maxf(jump, tip.distance_to(last))
			last = tip
		assert_lt(jump, .33 if "swing" in str(step[0]) else .18, str(step[0]))
	assert_lt(_off(), .06, "после реакции левая снова на древке")


## Уклон — запись без топора: левая отпускает древко плавно.
func test_other_clips_release_the_left_hand() -> void:
	mixer.play("fight/boss_idle")
	mixer.advance(.3)
	gear._process_modification()
	assert_eq(gear.TwoHand.weight(mixer), 1.)
	mixer.play("fight/" + WorldView.Motion.EVADE_LEFT, .2)
	mixer.advance(DT)
	assert_between(gear.TwoHand.weight(mixer), .9, 1.)
	mixer.advance(.3)
	assert_eq(gear.TwoHand.weight(mixer), 0.)
	mixer.play("fight/boss_idle", .2)
	mixer.advance(DT)
	assert_between(gear.TwoHand.weight(mixer), 0., .1)
	mixer.advance(.3)
	assert_eq(gear.TwoHand.weight(mixer), 1.)


## В уровне кисть крупнее, чем в файле модели (palms/sizes.json). Хват держится и в этом размере, кулаки не заходят друг в друга.
func test_game_sized_hands_hold_the_haft_apart() -> void:
	assert_true(preload("res://palms/scale.gd").install(sk, "sivy", false, true))
	var palm: SkeletonModifier3D = sk.get_node("PalmSize")
	for clip: String in ["boss_idle", "boss_swing", "alt_boss_swing", "boss_back", "boss_left"]:
		mixer.play("fight/" + clip)
		var off := 0.
		var gap := INF
		for i: int in ceili(mixer.current_animation_length * 60.):
			for side: String in ["Right", "Left"]:
				sk.set_bone_pose_scale(sk.find_bone(side + "Hand"), Vector3.ONE)
			mixer.seek(i * DT, true)
			palm._process_modification_with_delta(DT)
			gear._process_modification()
			off = maxf(off, _off())
			var line := _haft()
			var shaft := line[0].direction_to(line[1])
			gap = minf(gap, (Pose.point(sk, "RightLittleProximal") - Pose.point(sk, "LeftIndexProximal")).dot(shaft))
		assert_lt(off, .06, clip + " — левая ладонь на древке")
		assert_gt(gap, .025, clip + " — кулаки рядом, не друг в друге")
