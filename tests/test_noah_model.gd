extends GutTest
## Модель Ноя вместо капсулы (вид, не мир): импорт с ретаргетом на профиль гуманоида,
## общая библиотека анимаций, точка глаз на голове, выбор позы по состоянию мира.
## Картинку здесь не видно (рендер-заглушка) — проверки структурные.

const NOAH: String = NoahFigure.NOAH_MODEL
const LIB: String = NoahFigure.HUMANOID_ANIMS
## Кости профиля SkeletonProfileHumanoid, которые нужны всем анимациям.
const PROFILE_BONES: Array[String] = ["Hips", "Spine", "Chest", "Neck", "Head", "LeftUpperArm", "LeftLowerArm",
		"LeftHand", "RightUpperArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes",
		"RightUpperLeg", "RightFoot"]
const LOOPS: Array[StringName] = [&"idle", &"walk", &"run", &"sneak", &"carry"]
const DEATHS: Array[StringName] = [&"death_back", &"death_forward"]
const MIXAMO: Dictionary = {
	"idle": "breathing_idle", "walk": "unarmed_walk_forward", "run": "unarmed_run_forward",
	"sneak": "crouched_walking", "carry": "holding_walk",
	"death_back": "falling_back_death", "death_forward": "falling_forward_death",
}

var _view: WorldView


func before_each() -> void:
	TestKit.reset()


func test_visible_knives_follow_inventory_and_combat() -> void:
	var holder: Node3D = Node3D.new()
	add_child_autofree(holder)
	var fig: NoahFigure = NoahFigure.new()
	var items: Dictionary = WorldState.items.duplicate()
	var combat: Dictionary = WorldState.combat
	WorldState.items["knives"] = 3
	WorldState.combat = {}
	fig.build(holder, null, null)
	assert_false(fig._noah_skeleton.has_node("TravelPouch"))
	assert_false(fig._held_knife.visible)
	assert_false(fig._held_knife.main.visible)
	for node: Node in holder.find_children("*", "", true, false):
		assert_false(node.scene_file_path.get_file() in ["sheathed_knife.glb", "scabbard.glb"])
	WorldState.combat = {"active": true}
	fig._show_knives()
	assert_true(fig._held_knife.visible)
	assert_false(fig._noah_skeleton.has_node("TravelPouch"))
	assert_eq(fig._held_knife.grip, 1.0)
	assert_true(fig._held_knife.main.is_visible_in_tree())
	assert_eq(WorldState.items["knives"], 3)
	WorldState.items["knives"] = 0
	fig._show_knives()
	assert_false(fig._held_knife.visible)
	assert_false(fig._held_knife.main.visible)
	assert_eq(fig._held_knife.grip, 0.0)
	WorldState.combat = combat
	WorldState.items = items


func test_low_guard_keeps_wrist_aligned_and_grip_stable() -> void:
	var holder: Node3D = Node3D.new()
	add_child_autofree(holder)
	var fig: NoahFigure = NoahFigure.new()
	var items: Dictionary = WorldState.items.duplicate()
	var combat: Dictionary = WorldState.combat
	WorldState.items["knives"] = 1
	WorldState.combat = {"active": true}
	fig.build(holder, null, null)
	var sk: Skeleton3D = fig._noah_skeleton
	var wrist: int = sk.find_bone("RightHand")
	for motion: StringName in LOOPS:
		fig._noah_anim.play(motion)
		fig._held_knife.hold_knife(false)
		var grip: Transform3D = Transform3D.IDENTITY
		var previous: Quaternion = Quaternion.IDENTITY
		for i: int in 21:
			var time: float = fig._noah_anim.current_animation_length * i / 21.0
			fig._show_knives()
			sk.reset_bone_poses()
			fig._noah_anim.seek(fposmod(time, fig._noah_anim.current_animation_length), true)
			fig._held_knife._process_modification()
			var hand: Transform3D = sk.get_bone_global_pose(wrist)
			var forearm: Vector3 = hand.origin - sk.get_bone_global_pose(sk.find_bone("RightLowerArm")).origin
			var palm: Vector3 = sk.get_bone_global_pose(sk.find_bone("RightMiddleProximal")).origin - hand.origin
			assert_lt(rad_to_deg(forearm.angle_to(palm)), 26.0, motion)
			var rotation: Quaternion = hand.basis.get_rotation_quaternion()
			if i > 0:
				assert_lt(rad_to_deg(previous.angle_to(rotation)), 65.0, motion)
			previous = rotation
			assert_true(fig._held_knife.main.visible)
			var knife: Transform3D = fig._held_knife.main.transform
			var chest: Transform3D = sk.get_bone_global_pose(sk.find_bone("UpperChest"))
			var local: Vector3 = chest.affine_inverse() * knife.origin
			assert_almost_eq(knife.basis.y.length(), 0.85, 0.0001)
			assert_lt(local.x, -0.13, motion)
			assert_lt(local.y, -0.13, motion)
			assert_gt(knife.basis.y.normalized().dot(chest.basis.z), 0.55, motion)
			if i == 0:
				grip = knife.affine_inverse() * hand
			else:
				var held: Transform3D = knife.affine_inverse() * hand
				assert_lt(held.origin.distance_to(grip.origin), 0.0001)
				assert_gt(held.basis.y.normalized().dot(grip.basis.y.normalized()), 0.9999)
	WorldState.combat = combat
	WorldState.items = items


func _model() -> Node3D:
	var model: Node3D = (load(NOAH) as PackedScene).instantiate() as Node3D
	add_child_autofree(model)
	return model


func _skeleton(root: Node) -> Skeleton3D:
	return root.find_child("GeneralSkeleton", true, false) as Skeleton3D


func _bones_of(anim: Animation) -> Dictionary:
	var out: Dictionary = {}
	for t: int in range(anim.get_track_count()):
		var path: NodePath = anim.track_get_path(t)
		if path.get_subname_count() > 0:
			out[str(path.get_subname(0))] = true
	return out


func _with_view() -> WorldView:
	_view = WorldView.new()
	add_child_autofree(_view)
	return _view


func test_last_knife_reaches_target_once_and_view_does_not_spend_it_again() -> void:
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	WorldState.items["knives"] = 1
	var old_quiet: bool = Combat.no_quiet
	Combat.no_quiet = true
	Combat.start("goblin_ravine")
	var view: WorldView = _with_view()
	var fig: NoahFigure = view.figure
	var player: AnimationPlayer = fig._noah_anim
	World.submit("cthrow:missing,body,auto")
	World.step()
	view.refresh()
	assert_false(view.throwing())
	assert_eq(WorldState.items["knives"], 1)
	World.submit("cthrow:g_archer,body,auto")
	World.step()
	view.refresh()
	assert_eq(WorldState.items["knives"], 0)
	assert_true(view.throwing())
	assert_eq(player.current_animation, "noah_throw")
	var state: String = WorldState.fingerprint()
	fig.pause_throw(true)
	assert_false(player.active)
	fig.pause_throw(false)
	assert_true(player.active)
	assert_false(player.get_animation(player.current_animation).has_marker(&"draw"))
	player.advance(0.1)
	fig._held_knife._process_modification()
	assert_true(fig._held_knife.main.is_visible_in_tree())
	assert_eq(fig._held_knife.grip, 1.0)
	player.advance(fig._held_knife.release_time + 0.08 - player.current_animation_position)
	view.refresh()
	fig._held_knife._process_modification()
	assert_gt(fig._held_knife.main.position.z, 1.0)
	assert_true(view.is_playing())
	player.advance(fig._held_knife.impact_time + 0.02 - player.current_animation_position)
	fig._held_knife._process_modification()
	view._process(0.0)
	assert_false(view.throwing())
	assert_false(fig._held_knife.main.visible)
	assert_eq(WorldState.fingerprint(), state)
	assert_false(_with_view().throwing(), "пересоздание сцены не повторяет старый бросок")
	Combat.no_quiet = old_quiet


func test_ready_knife_stays_visible_and_second_throw_restarts_clip() -> void:
	var fig: NoahFigure = _with_view().figure
	var gear: NoahFigure.HandGear = fig._held_knife
	gear.hold_knife(true)
	fig.throw_knife(4.0, "body", false)
	var player: AnimationPlayer = fig._noah_anim
	assert_eq(player.current_animation_position, 0.0)
	assert_true(gear.main.visible)
	player.advance(0.24)
	gear._process_modification()
	assert_true(gear.main.visible)
	assert_gt(gear.destination.x, 0.3, "промах идёт в сторону")
	fig._noah_anim.seek(1.8, true)
	gear._process_modification()
	assert_false(gear.main.visible)
	fig.throw_knife(3.0, "leg", true)
	assert_true(gear.main.visible)
	assert_eq(player.current_animation_position, 0.0)
	assert_true(fig.before_impact())
	assert_eq(gear.destination, Vector3(0.0, 0.42, 3.0))
	fig.play_noah_death(false)
	assert_false(fig.before_impact())
	assert_false(gear.main.visible)


func test_free_hand_rehearsal_plants_feet_and_skips_chest_pose() -> void:
	var old: bool = NoahFigure.rehearse_throws
	NoahFigure.rehearse_throws = true
	var fig: NoahFigure = _with_view().figure
	var player: AnimationPlayer = fig._noah_anim
	var sk: Skeleton3D = fig._noah_skeleton
	var wrist: int = sk.find_bone("RightHand")
	var elbow: int = sk.find_bone("RightLowerArm")
	var knuckle: int = sk.find_bone("RightMiddleProximal")
	var left: int = sk.find_bone("LeftFoot")
	var right: int = sk.find_bone("RightFoot")
	var times: Array[float] = []
	for key: String in ["noah_throw_close", "noah_throw", "noah_throw_precise"]:
		fig.rehearse(2.0 if key.ends_with("close") else 4.0, "precise" if key.ends_with("precise") else "body")
		assert_eq(player.current_animation, "rehearsal/" + key)
		var clip: Animation = player.get_animation(player.current_animation)
		assert_false(clip.has_marker(&"draw"))
		times.append(clip.get_marker_time(&"release"))
		player.advance(0.10)
		var l: Vector3 = sk.get_bone_global_pose(left).origin
		var r: Vector3 = sk.get_bone_global_pose(right).origin
		var drift: float = 0.0
		var bend: float = 0.0
		var to_chest: float = INF
		var empty: bool = true
		for frame: int in range(7, roundi(clip.length * 60.0)):
			player.advance(1.0 / 60.0)
			fig._held_knife._process_modification()
			empty = empty and not fig._held_knife.main.visible
			var hand: Vector3 = sk.get_bone_global_pose(wrist).origin
			var palm: Vector3 = sk.get_bone_global_pose(knuckle).origin - hand
			var chest: Transform3D = sk.get_bone_global_pose(sk.find_bone("UpperChest"))
			to_chest = minf(to_chest, hand.distance_to(chest * fig._held_knife._vector("chest_m")))
			bend = maxf(bend, palm.angle_to(hand - sk.get_bone_global_pose(elbow).origin))
			drift = maxf(drift, l.distance_to(sk.get_bone_global_pose(left).origin))
			drift = maxf(drift, r.distance_to(sk.get_bone_global_pose(right).origin))
		assert_true(empty, key)
		assert_lt(drift, 0.015, key)
		assert_lt(rad_to_deg(bend), 26.0, key)
		assert_gt(to_chest, 0.12, key)
		player.advance(0.1)
		fig.animate(0.01)
	assert_lt(times[0], times[1])
	assert_lt(times[1] + 0.2, times[2])
	NoahFigure.rehearse_throws = old


func test_three_throws_keep_rehearsed_motion_release_from_hand_and_land_on_time() -> void:
	var fig: NoahFigure = _with_view().figure
	var gear: NoahFigure.HandGear = fig._held_knife
	var player: AnimationPlayer = fig._noah_anim
	var sk: Skeleton3D = fig._noah_skeleton
	var at: Vector3 = fig.noah.position
	var times: Array[float] = []
	for kind: String in ["noah_throw_close", "noah_throw", "noah_throw_precise"]:
		var distance: float = 2.0 if kind.ends_with("close") else 4.0
		fig.throw_knife(distance, "precise" if kind.ends_with("precise") else "body", true)
		assert_eq(player.current_animation, kind)
		var clip: Animation = player.get_animation(kind)
		assert_false(clip.has_marker(&"draw"))
		var source: AnimationLibrary = preload("res://assets/anim/noah_rehearsal.res")
		assert_eq(gear.release_time, source.get_animation(kind).get_marker_time(&"release"))
		assert_eq(player.speed_scale, 1.0)
		times.append(gear.release_time)
		assert_lt(gear.impact_time, clip.length)
		fig.pause_throw(true)
		assert_false(player.active)
		fig.pause_throw(false)
		for tick: int in range(1, roundi(gear.release_time / clip.step) - 2):
			player.seek(clip.step * tick, true)
			gear._process_modification()
			assert_true(gear.main.visible)
			assert_eq(gear.grip, 1.0)
			assert_lt(gear.main.position.distance_to(sk.get_bone_global_pose(sk.find_bone("RightHand")).origin), 0.10)
		player.seek(gear.release_time - 0.001, true)
		gear._process_modification()
		assert_false(fig.released_knife())
		var from: Vector3 = gear.main.position
		var aimed: Vector3 = gear.main.basis.y.normalized()
		assert_lt(from.distance_to(sk.get_bone_global_pose(sk.find_bone("RightHand")).origin), 0.10)
		player.advance(0.002)
		gear._process_modification()
		assert_true(fig.released_knife())
		assert_lt(from.distance_to(gear.main.position), 0.035, "без скачка при выпуске")
		assert_gt(aimed.dot(gear.main.basis.y.normalized()), 0.999, "без рывка клинка при выпуске")
		player.seek(gear.impact_time - 0.001, true)
		gear._process_modification()
		assert_true(fig.before_impact())
		var tip: Vector3 = gear.main.transform * (Vector3.UP * 0.238)
		assert_lt(tip.distance_to(gear.destination), 0.02, "цели первым касается остриё")
		assert_gt(gear.main.position.distance_to(gear.destination), 0.18, "рукоять остаётся снаружи")
		player.advance(0.002)
		gear._process_modification()
		assert_false(gear.main.visible)
		assert_false(fig.before_impact())
		assert_eq(fig.noah.position, at)
	assert_lt(times[0], times[1])
	assert_lt(times[1] + 0.2, times[2])


func test_knife_flies_straight_tip_first_ten_percent_faster_without_spinning() -> void:
	var fig: NoahFigure = _with_view().figure
	var gear: NoahFigure.HandGear = fig._held_knife
	var player: AnimationPlayer = fig._noah_anim
	for distance: float in [2.0, 3.0, 4.0, 8.0]:
		fig.throw_knife(distance, "precise" if distance == 4.0 else "body", true)
		var flight: float = gear.impact_time - gear.release_time
		player.seek(gear.release_time + flight * 0.5, true)
		gear._process_modification()
		var start: Transform3D = gear._flight_pose(0.0)
		var finish: Transform3D = gear._flight_pose(flight)
		assert_lt(start.origin.distance_to(gear._launch.origin), 0.0001)
		var release: Transform3D = player.get_animation(player.current_animation).get_meta("release_transform")
		var previous_duration: float = clampf((distance - release.origin.z) / 9.3 + 0.025, 0.13, 0.65)
		assert_almost_eq(flight * 1.10, previous_duration, 0.00001)
		assert_gt(start.basis.y.dot(start.origin.direction_to(gear.destination)), 0.99999)
		assert_lt((finish * (Vector3.UP * gear._tip)).distance_to(gear.destination), 0.0001)
		for frame: int in 13:
			var u: float = float(frame) / 12.0
			var sample: Transform3D = gear._flight_pose(flight * u)
			assert_true(sample.basis.is_equal_approx(start.basis), "ориентация постоянна до касания")
			assert_lt(sample.origin.distance_to(start.origin.lerp(finish.origin, u)), 0.0001)
			assert_lt(gear._wake._point(flight * u).distance_to(sample.origin), 0.0001)
		assert_eq(gear._wake.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert_null(gear._wake.material_overlay, "эффект не получает штриховку силуэта")
		var pose: Transform3D = gear.main.transform
		player.seek(gear.release_time + flight * 0.1, true)
		gear._process_modification()
		player.seek(gear.release_time + flight * 0.5, true)
		gear._process_modification()
		assert_true(gear.main.transform.is_equal_approx(pose), "положение не зависит от числа кадров")
		player.seek(gear.impact_time + 0.01, true)
		gear._process_modification()
		assert_false(gear.main.visible)


func test_crouched_throw_leaves_the_moving_hand_even_when_frame_skips_release() -> void:
	var fig: NoahFigure = _with_view().figure
	var gear: NoahFigure.HandGear = fig._held_knife
	var player: AnimationPlayer = fig._noah_anim
	var sk: Skeleton3D = fig._noah_skeleton
	fig.throw_knife(8.0, "body", true)
	assert_lt(gear.impact_time, player.current_animation_length)
	player.advance(0.15)
	fig._slump.crouch = 0.6
	player.seek(gear.release_time, true)
	fig._slump._process_modification_with_delta(0.0)
	var expected: Transform3D = gear._palm(sk, "Right", 0.25)
	player.seek(gear.release_time + 0.024, true)
	fig._slump._process_modification_with_delta(0.0)
	gear._process_modification()
	assert_lt(gear._launch.origin.distance_to(expected.origin), 0.003)
	assert_gt(gear._launch.basis.y.dot(expected.origin.direction_to(gear.destination)), 0.999)
	assert_gt(gear.main.position.z, expected.origin.z + 0.1)
	var launch: Transform3D = gear._launch
	fig._slump.crouch = 0.0
	player.advance(0.1)
	gear._process_modification()
	assert_eq(gear._launch, launch, "после выпуска нож больше не следует за рукой")


func test_model_loads_with_profile_skeleton_and_head() -> void:
	var sk: Skeleton3D = _skeleton(_model())
	assert_not_null(sk, "скелет переименован в GeneralSkeleton (BoneMap, make_unique)")
	if sk == null:
		return
	for b: String in PROFILE_BONES:
		assert_gt(sk.find_bone(b), -1, "у модели кость профиля %s" % b)
	assert_eq(sk.find_bone("mixamorig_Head"), -1, "имена Mixamo заменены именами профиля")
	assert_gt(sk.get_bone_global_rest(sk.find_bone("Head")).origin.y, 1.1, "голова наверху, стопы на нуле")


func test_every_animation_is_retargeted_to_profile_and_has_tracks() -> void:
	var lib: AnimationLibrary = load(LIB) as AnimationLibrary
	assert_not_null(lib, "библиотека анимаций")
	var sk: Skeleton3D = _skeleton(_model())
	for anim_name: StringName in NoahFigure.NOAH_ANIMS:
		assert_true(lib.has_animation(anim_name), "в библиотеке «%s»" % anim_name)
		if not lib.has_animation(anim_name):
			continue
		var anim: Animation = lib.get_animation(anim_name)
		assert_gt(anim.get_track_count(), 0, "у «%s» есть дорожки" % anim_name)
		var bones: Dictionary = _bones_of(anim)
		for b: String in PROFILE_BONES:
			assert_true(bones.has(b), "«%s» двигает кость профиля %s" % [anim_name, b])
		for b: String in bones:
			assert_gt(sk.find_bone(b), -1, "кость «%s» из «%s» есть у Ноя" % [b, anim_name])
		var path: String = str(anim.track_get_path(0))
		assert_true(path.begins_with("%GeneralSkeleton:"), "дорожки «%s» — на скелет профиля: %s" % [anim_name, path])
	for anim_name: StringName in LOOPS:
		assert_eq(lib.get_animation(anim_name).loop_mode, Animation.LOOP_LINEAR, "«%s» по кругу" % anim_name)
	for anim_name: StringName in DEATHS:
		assert_eq(lib.get_animation(anim_name).loop_mode, Animation.LOOP_NONE, "«%s» один раз" % anim_name)
		assert_gt(lib.get_animation(anim_name).length, 1.0, "«%s» — падение, не кадр" % anim_name)


func test_mixamo_sources_import_to_the_same_profile_skeleton() -> void:
	for anim_name: String in MIXAMO:
		var path: String = "res://assets/anim/mixamo/%s.fbx" % MIXAMO[anim_name]
		var src: Node = (load(path) as PackedScene).instantiate()
		var sk: Skeleton3D = _skeleton(src)
		assert_not_null(sk, "%s: скелет профиля" % path)
		if sk != null:
			assert_gt(sk.find_bone("Head"), -1, "%s: кость Head" % path)
			assert_gt(sk.find_bone("LeftHand"), -1, "%s: кость LeftHand" % path)
		src.free()


func test_view_uses_model_with_eye_anchor_on_the_head() -> void:
	var view: WorldView = _with_view()
	var model: Node3D = view.noah.get_node_or_null("Model") as Node3D
	assert_not_null(model, "вместо капсулы — модель")
	for ch: Node in view.noah.get_children():
		assert_false(ch is MeshInstance3D, "капсулы и «носа» нет: %s" % ch.name)
	var eye: Node3D = view.noah_eye_anchor()
	assert_not_null(eye, "точка глаз")
	if eye == null or model == null:
		return
	assert_eq(eye.name, &"EyeAnchor")
	var head: BoneAttachment3D = eye.get_parent() as BoneAttachment3D
	assert_not_null(head, "EyeAnchor — на BoneAttachment3D")
	assert_eq(head.bone_name, "Head")
	assert_true(model.is_ancestor_of(head), "кость головы — у модели Ноя")
	var noah_xf: Transform3D = view.noah.global_transform
	var local: Transform3D = noah_xf.affine_inverse() * eye.global_transform
	assert_almost_eq(local.origin.y, NoahFigure.NOAH_EYE_REST.y, 0.05, "на уровне глаз")
	assert_gt(local.origin.z, 0.15, "перед лицом (лицо — +Z узла noah, как «нос»)")
	assert_almost_eq(local.origin.x, 0.0, 0.05, "по середине лица")
	assert_almost_eq((-local.basis.z).dot(Vector3(0, 0, 1)), 1.0, 0.05, "−Z точки — туда, куда смотрит Ной")
	var player: AnimationPlayer = model.get_node("NoahAnim") as AnimationPlayer
	for anim_name: StringName in NoahFigure.NOAH_ANIMS:
		assert_true(player.has_animation(anim_name), "Ною доступна «%s»" % anim_name)
	# Контур paper_post — по глубине и нормалям: материалы должны быть непрозрачными; тень — как у всех.
	var meshes: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	assert_gt(meshes.size(), 0, "меш Ноя")
	for node: Node in meshes:
		var mesh: MeshInstance3D = node as MeshInstance3D
		assert_ne(mesh.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s отбрасывает тень" % mesh.name)
		for s: int in range(mesh.get_surface_override_material_count()):
			var mat: BaseMaterial3D = mesh.get_active_material(s) as BaseMaterial3D
			assert_not_null(mat, "%s: материал %d" % [mesh.name, s])
			if mat != null:
				assert_eq(mat.transparency, BaseMaterial3D.TRANSPARENCY_DISABLED,
						"%s: непрозрачный — пишет глубину для контура" % mesh.name)


## Модель стоит как надо: стопы на нуле, рост около 1,5 м, лицом к +Z (носки впереди пяток, левая
## рука — на +X). Лишние кости авторигера (концевые …4, HeadTop_End, …Toe_End, neutral_bone) без
## пары в профиле — не мешают.
func test_model_stands_on_zero_faces_plus_z() -> void:
	var sk: Skeleton3D = _skeleton(_model())
	if sk == null:
		fail_test("нет скелета")
		return
	var top: int = sk.find_bone("mixamorig_HeadTop_End")
	var head_y: float = sk.get_bone_global_rest(sk.find_bone("Head")).origin.y
	if top >= 0:
		assert_almost_eq(sk.get_bone_global_rest(top).origin.y, 1.5, 0.1, "рост около 1,5 м")
	else:
		assert_between(head_y, 1.1, 1.45, "голова на высоте взрослого роста 1,5 м")
	for side: String in ["Left", "Right"]:
		var foot: Vector3 = sk.get_bone_global_rest(sk.find_bone(side + "Foot")).origin
		var toes: Vector3 = sk.get_bone_global_rest(sk.find_bone(side + "Toes")).origin
		assert_lt(foot.y, 0.2, "%s: стопа у земли" % side)
		assert_gt(toes.z, foot.z, "%s: носок впереди пятки — лицом к +Z" % side)
	assert_gt(sk.get_bone_global_rest(sk.find_bone("LeftUpperArm")).origin.x, 0.0, "левая рука — на +X")


func test_noah_keeps_finger_tracks_and_adjusts_only_his_own_grip() -> void:
	var view: WorldView = _with_view()
	var player: AnimationPlayer = view.noah.get_node("Model/NoahAnim") as AnimationPlayer
	var lib: AnimationLibrary = load(LIB) as AnimationLibrary
	var sk: Skeleton3D = _skeleton(view.noah)
	for anim_name: StringName in NoahFigure.NOAH_ANIMS:
		var clip: Animation = player.get_animation(anim_name)
		var src: Animation = lib.get_animation(anim_name)
		var bones: Dictionary = _bones_of(clip)
		assert_eq(clip.get_track_count(), src.get_track_count())
		assert_eq(bones, _bones_of(src), "«%s»: все дорожки сохранены" % anim_name)
		assert_true(bones.has("LeftHand") and bones.has("Head"), "«%s»: кисть и голова двигаются" % anim_name)
		for side: String in ["Left", "Right"]:
			for finger: String in ["Thumb", "Index", "Middle", "Ring", "Little"]:
				assert_true(bones.has(side + finger + "Proximal"), "%s: %s%s" % [anim_name, side, finger])
	assert_true(_bones_of(lib.get_animation(&"run")).has("LeftIndexProximal"), "общая библиотека не тронута")
	var original: Animation = lib.get_animation(&"death_forward")
	var track: int = original.find_track(^"%GeneralSkeleton:RightThumbMetacarpal", Animation.TYPE_ROTATION_3D)
	assert_gte(track, 0)
	if track < 0:
		return
	var rest: Quaternion = sk.get_bone_rest(sk.find_bone("RightThumbMetacarpal")).basis.get_rotation_quaternion()
	var raw: Quaternion = original.track_get_key_value(track, 0)
	var grip: Quaternion = player.get_animation(&"death_forward").track_get_key_value(track, 0)
	assert_gt(rest.angle_to(raw), 1.0, "общая библиотека сохраняет полный поворот")
	assert_true(grip.is_normalized())
	assert_almost_eq(rad_to_deg(rest.angle_to(grip)), 30.0, 2.0, "у Ноя мягче сгиб у основания")


func test_fingers_move_on_the_actual_skeleton_during_both_falls() -> void:
	var view: WorldView = _with_view()
	var player: AnimationPlayer = view.noah.get_node("Model/NoahAnim") as AnimationPlayer
	var sk: Skeleton3D = _skeleton(view.noah)
	for back: bool in [false, true]:
		view.play_noah_death(back)
		player.advance(0.3)
		for bone: String in ["LeftThumbDistal", "LeftIndexProximal"]:
			var id: int = sk.find_bone(bone)
			player.seek(0.02, true)
			var start: Quaternion = sk.get_bone_pose_rotation(id)
			player.seek(1.35, true)
			var finish: Quaternion = sk.get_bone_pose_rotation(id)
			assert_gt(start.angle_to(finish), 0.1, "%s: %s движется" % [player.current_animation, bone])


func test_right_hand_passes_clear_of_the_eye_during_forward_fall() -> void:
	var view: WorldView = _with_view()
	var sk: Skeleton3D = _skeleton(view.noah)
	var player: AnimationPlayer = view.noah.get_node("Model/NoahAnim") as AnimationPlayer
	view.play_noah_death(false)
	player.advance(0.3)
	var head: Node3D = view.noah_eye_anchor().get_parent_node_3d()
	for t: float in [1.10, 1.16, 1.22]:
		player.seek(t, true)
		# Вручную обновляем крепление в том же кадре, до отложенной обработки скелета.
		head.transform = sk.get_bone_global_pose(sk.find_bone("Head"))
		var knuckle: Vector3 = sk.to_global(sk.get_bone_global_pose(sk.find_bone("RightIndexProximal")).origin)
		var gap: float = view.noah_eye_anchor().global_position.distance_to(knuckle)
		assert_gt(gap, 0.09, "сустав указательного пальца не у объектива, t=%s" % t)


func test_forward_eye_stays_above_floor_and_does_not_drift() -> void:
	var view: WorldView = _with_view()
	var eye: Node3D = view.noah_eye_anchor()
	var rest: Transform3D = eye.transform
	view.play_noah_death(false)
	# Воспроизводим положение крепления в конце падения без ожидания кадра рендера.
	var head: Node3D = eye.get_parent_node_3d()
	head.global_position += Vector3.DOWN * (eye.global_position.y - view.noah.global_position.y + 0.07)
	var first: Transform3D = view.noah_eye_anchor().global_transform
	assert_gt(first.origin.y - view.noah.global_position.y, DeathShow.EYE_NEAR)
	assert_true(first.is_equal_approx(view.noah_eye_anchor().global_transform), "повторное чтение без сдвига")
	view.play_noah_death(true)
	var back: Transform3D = view.noah_eye_anchor().transform
	assert_true(rest.is_equal_approx(back), "при падении назад взгляд следует голове")
	view.play_noah_death(false)
	view.play_noah_death(true)
	assert_true(back.is_equal_approx(view.noah_eye_anchor().transform), "смена падения не накапливает поправки")


func test_back_fall_keeps_original_arms_and_head() -> void:
	var view: WorldView = _with_view()
	var player: AnimationPlayer = view.noah.get_node("Model/NoahAnim") as AnimationPlayer
	var clip: Animation = player.get_animation(&"death_back")
	var src: Animation = (load(LIB) as AnimationLibrary).get_animation(&"death_back")
	for bone: String in ["Head", "Neck", "LeftUpperArm", "LeftLowerArm", "LeftHand",
			"RightUpperArm", "RightLowerArm", "RightHand"]:
		var path: NodePath = NodePath("%GeneralSkeleton:" + bone)
		var a: int = clip.find_track(path, Animation.TYPE_ROTATION_3D)
		var b: int = src.find_track(path, Animation.TYPE_ROTATION_3D)
		assert_gte(mini(a, b), 0, bone)
		if a < 0 or b < 0:
			continue
		assert_eq(clip.track_get_key_count(a), src.track_get_key_count(b), bone)
		for key: int in src.track_get_key_count(b):
			var time: float = src.track_get_key_time(b, key)
			var original: Quaternion = src.rotation_track_interpolate(b, time)
			assert_true(original.is_equal_approx(clip.rotation_track_interpolate(a, time)), bone)


func test_noah_fall_support_and_free_fingers() -> void:
	var view: WorldView = _with_view()
	var fig := view.figure
	var sk: Skeleton3D = fig._noah_skeleton
	var player: AnimationPlayer = fig._noah_anim
	var palms: NoahFigure.NoahPalms
	for modifier: Node in sk.get_children():
		if modifier is NoahFigure.NoahPalms:
			palms = modifier
	assert_not_null(palms)
	if palms == null:
		return
	for clip: String in ["carry", "death_back", "death_forward"]:
		player.play(clip, 0.)
		player.advance(.25)
		for time: float in [.32, .95, 1.4, 1.75, 2.4]:
			if time > player.current_animation_length:
				continue
			player.seek(time, true)
			if clip != "carry":
				fig._fall_floor._process_modification()
				for side: String in ["Left", "Right"]:
					assert_gte(_joint_y(sk, side + "Hand"), .031)
					assert_gte(_joint_y(sk, side + "Foot"), .064)
					assert_gte(_joint_y(sk, side + "Toes"), .045)
			palms._process_modification()
			for side: String in ["Left", "Right"]:
				var root: Vector3 = sk.get_bone_global_pose(sk.find_bone(side + "MiddleProximal")).origin
				var end: Vector3 = sk.get_bone_global_pose(sk.find_bone(side + "MiddleDistal")).origin
				assert_gt(root.distance_to(end), .036, "%s %s %s" % [clip, side, time])


func _joint_y(sk: Skeleton3D, bone: String) -> float:
	return sk.get_bone_global_pose(sk.find_bone(bone)).origin.y


func test_short_show_plays_from_the_start_through_the_last_pose() -> void:
	var view: WorldView = _with_view()
	var player: AnimationPlayer = view.noah.get_node("Model/NoahAnim") as AnimationPlayer
	for back: bool in [true, false]:
		var show: DeathShow = DeathShow.new()
		add_child_autofree(show)
		show.force_show = true
		assert_true(show.begin({"new": false, "cell": [0, 0], "dir": 0, "hit_from": [1 if back else -1, 0]}, view))
		assert_eq(player.current_animation, "death_back" if back else "death_forward")
		assert_almost_eq(player.current_animation_position, 0.0, 0.001)
		var duration: float = DeathShow.dying_seconds()
		assert_lte(player.current_animation_length, duration + 0.001)
		if back:
			var start: Transform3D = view.noah_eye_anchor().transform
			player.seek(player.current_animation_length, true)
			var end: Transform3D = view.noah_eye_anchor().transform
			assert_false(start.is_equal_approx(end))
			assert_true(end.is_equal_approx(view.noah_eye_anchor().transform))
		show.advance(duration)


func test_face_looks_where_the_nose_looked() -> void:
	var view: WorldView = _with_view()
	WorldState.noah_dir = 0  # стоящий Ной повёрнут телом к взгляду (#367)
	view._facing = Vector3(1, 0, 0)
	view._update_noah()
	var eye: Node3D = view.noah_eye_anchor()
	var ahead: Vector3 = eye.global_position - view.noah.global_position
	assert_gt(ahead.x, 0.15, "лицо — по взгляду Ноя")
	assert_almost_eq(ahead.z, 0.0, 0.05)
	assert_almost_eq((-eye.global_transform.basis.z).dot(Vector3(1, 0, 0)), 1.0, 0.05, "взгляд вдоль _facing")


func test_state_to_animation() -> void:
	assert_eq(NoahFigure.noah_anim_for(false, "walk", false, false), &"idle", "стоит")
	assert_eq(NoahFigure.noah_anim_for(false, "run", true, true), &"idle", "стоит — что бы ни нёс")
	assert_eq(NoahFigure.noah_anim_for(true, "walk", false, false), &"walk", "идёт")
	assert_eq(NoahFigure.noah_anim_for(true, "run", false, false), &"run", "бежит")
	assert_eq(NoahFigure.noah_anim_for(true, "walk", true, false), &"sneak", "крадётся")
	assert_eq(NoahFigure.noah_anim_for(true, "run", true, false), &"sneak", "крадётся и бегом — крадком (8 шагов)")
	assert_eq(NoahFigure.noah_anim_for(true, "walk", false, true), &"carry", "с ношей")
	assert_eq(NoahFigure.noah_anim_for(true, "run", false, true), &"carry", "с ношей бегом — с ношей (6 шагов)")
	assert_eq(NoahFigure.noah_anim_for(true, "walk", true, true), &"sneak", "крадётся с ношей — крадком")


func test_heavy_in_hands_is_read_from_items() -> void:
	WorldState.items["hands"] = ""
	assert_false(NoahFigure.noah_carries_heavy(), "пустые руки")
	WorldState.items["hands"] = "bucket_full"
	assert_true(NoahFigure.noah_carries_heavy(), "ведро с водой — heavy")
	WorldState.items["hands"] = "tray"
	assert_false(NoahFigure.noah_carries_heavy(), "поднос — не heavy")


func test_view_follows_world_without_writing_it() -> void:
	var view: WorldView = _with_view()
	var player: AnimationPlayer = view.noah.get_node("Model/NoahAnim") as AnimationPlayer
	var before: String = WorldState.fingerprint()
	view._process(0.016)
	assert_eq(player.current_animation, "idle", "стоит — стойка")
	assert_eq(WorldState.fingerprint(), before, "вид в мир не пишет")
	var cell: Vector2i = WorldState.noah_cell()
	WorldState.path = [Vector2i(cell.x + 1, cell.y)]
	WorldState.gait = "run"
	view._process(0.016)
	assert_eq(player.current_animation, "run", "бежит — бег")
	WorldState.sneak = true
	view._process(0.016)
	assert_eq(player.current_animation, "sneak", "крадётся — крадком")
	WorldState.sneak = false
	WorldState.items["hands"] = "bucket_full"
	view._process(0.016)
	assert_eq(player.current_animation, "carry", "с ношей")
	WorldState.items["hands"] = ""
	WorldState.path = []
	WorldState.gait = "walk"
	view._process(0.016)
	assert_eq(player.current_animation, "idle")


func test_walk_speed_matches_cells() -> void:
	# Скорость шага анимаций измерена по стопам; при скорости фигурки (клетка / шаги мира) коэффициент
	# не уходит в крайности — иначе ноги заметно скользят или мельтешат.
	var view: WorldView = _with_view()
	var cell_m: float = 1.0  # клетка 1×1 м (шапка world_view.gd)
	for anim_name: StringName in [&"walk", &"run", &"sneak", &"carry"]:
		var stride: float = view.figure._stride(anim_name)
		assert_gt(stride, 0.1, "«%s»: опорная стопа уходит назад" % anim_name)
		var steps: int = int(Grid.STEPS_PER_CELL[anim_name])
		var speed: float = cell_m * Clock.STEPS_PER_SECOND / float(steps)
		var k: float = speed / stride
		assert_between(k, 0.3, 4.0, "«%s»: %.2f м/с при шаге анимации %.2f м/с — ×%.2f" % [anim_name, speed, stride, k])
		gut.p("%s: фигурка %.2f м/с, анимация %.2f м/с → скорость ×%.2f" % [anim_name, speed, stride, k])


func test_death_plays_once_and_stops_gait() -> void:
	var view: WorldView = _with_view()
	var player: AnimationPlayer = view.noah.get_node("Model/NoahAnim") as AnimationPlayer
	var length: float = view.play_noah_death(true)
	assert_gt(length, 1.0, "падение назад")
	assert_eq(player.current_animation, "death_back")
	var cell: Vector2i = WorldState.noah_cell()
	WorldState.path = [Vector2i(cell.x + 1, cell.y)]
	view._process(0.016)
	assert_eq(player.current_animation, "death_back", "походка смерть не перебивает")
	assert_gt(view.play_noah_death(false), 1.0, "падение вперёд")
	assert_eq(player.current_animation, "death_forward")


## Вид пересобран посреди боя или после загрузки: первый же кадр — в позе, а не с раскинутыми руками.
func test_the_first_frame_is_already_posed() -> void:
	var view: WorldView = WorldView.new()
	add_child_autofree(view)
	var sk: Skeleton3D = _skeleton(view.noah)
	if sk == null:
		pass_test("модели нет — капсула")
		return
	for side: String in ["Left", "Right"]:
		var shoulder: Vector3 = sk.get_bone_global_pose(sk.find_bone(side + "UpperArm")).origin
		var hand: Vector3 = sk.get_bone_global_pose(sk.find_bone(side + "Hand")).origin
		assert_lt((hand - shoulder).normalized().y, -0.6, side + ": рука опущена")
