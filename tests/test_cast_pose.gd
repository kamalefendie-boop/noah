extends GutTest

const Scavenger = preload("res://scenes/cast_scavenger.gd")
const Pose = preload("res://scenes/cast_pose.gd")
const Cast = preload("res://scenes/cast_preview.gd")
const MODEL: String = Cast.DIRECTORY + "goblin_scavenger/goblin_scavenger_rigged.glb"


func test_crawl_shares_rotation_without_moving_palms() -> void:
	var actor: Node3D = (load(MODEL) as PackedScene).instantiate() as Node3D
	add_child_autofree(actor)
	var sk: Skeleton3D = actor.get_node("%GeneralSkeleton") as Skeleton3D
	var mixer: AnimationPlayer = AnimationPlayer.new()
	actor.add_child(mixer)
	mixer.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var skill: Scavenger = Scavenger.new()
	sk.add_child(skill)
	skill.setup(sk, mixer)
	for step: int in 24:
		var time: float = mixer.current_animation_length * step / 24.0
		mixer.seek(time, true)
		var palms: Dictionary[int, Transform3D] = {}
		for side: String in ["Left", "Right"]:
			var hand: int = sk.find_bone(side + "Hand")
			palms[hand] = sk.get_bone_global_pose(hand)
		skill.sample(time)
		for hand: int in palms:
			var pose: Transform3D = sk.get_bone_global_pose(hand)
			assert_lt(pose.origin.distance_to(palms[hand].origin), 0.0001)
			assert_lt(pose.basis.get_rotation_quaternion().angle_to(palms[hand].basis.get_rotation_quaternion()), 0.002)
			var rotation: Quaternion = sk.get_bone_pose_rotation(hand)
			var rest: Quaternion = sk.get_bone_rest(hand).basis.get_rotation_quaternion()
			assert_lt(rad_to_deg(rotation.angle_to(rest)), 80.0)


func test_crawl_support_and_stone_release() -> void:
	var actor: Node3D = (load(MODEL) as PackedScene).instantiate() as Node3D
	add_child_autofree(actor)
	var sk: Skeleton3D = actor.get_node("%GeneralSkeleton") as Skeleton3D
	var mixer: AnimationPlayer = AnimationPlayer.new()
	actor.add_child(mixer)
	mixer.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var skill: Scavenger = Scavenger.new()
	sk.add_child(skill)
	skill.setup(sk, mixer)
	var mesh: MeshInstance3D = actor.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var bind: Array[Transform3D] = []
	var ids: Array[int] = []
	for j: int in mesh.skin.get_bind_count():
		ids.append(sk.find_bone(mesh.skin.get_bind_name(j)))
		bind.append(mesh.skin.get_bind_pose(j))
	var hands: Array = mesh.mesh.surface_get_arrays(1)
	var claws: Array = mesh.mesh.surface_get_arrays(2)
	var low: float = 10.0
	var high: float = -10.0
	var raised: Vector2 = Vector2.ZERO
	for n: int in 39:
		skill.sample(mixer.current_animation_length * n / 39.0)
		var transforms: Array[Transform3D] = []
		for j: int in ids.size():
			transforms.append(sk.get_bone_global_pose(ids[j]) * bind[j])
		# Включаем каждую вершину кисти вплоть до стыка с предплечьем.
		var height: Vector2 = _minimum(hands, transforms).min(_minimum(claws, transforms))
		low = minf(low, minf(height.x, height.y))
		high = maxf(high, minf(height.x, height.y))
		raised = raised.max(height)
	assert_gte(low, -0.001, "Пальцы и когти над поверхностью")
	assert_lt(high, 0.012, "Хотя бы одна ладонь на земле")
	assert_gt(minf(raised.x, raised.y), 0.055, "Обе руки делают шаг")
	mixer.play("skill/throw")
	skill.sample(skill.release_time - 0.001)
	assert_true(skill.stone.visible)
	var before: Vector3 = skill.stone.position
	skill.sample(skill.release_time)
	assert_lt(before.distance_to(skill.stone.position), 0.02)
	skill.sample(skill.release_time + 0.1)
	assert_gt(skill.stone.position.z - before.z, 0.5)
	mixer.play("skill/rush")
	skill.sample(1.5)
	assert_false(skill.stone.visible)
	assert_gt(Pose.point(sk, "Hips").z, 0.12)


## Проверяем высоту кожи после деформации, включая кончики когтей.
func _minimum(arrays: Array, transforms: Array[Transform3D]) -> Vector2:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var height: Vector2 = Vector2.ONE * 10.0
	for i: int in vertices.size():
		var y: float = 0.0
		for j: int in range(4 * i, 4 * i + 4):
			if weights[j] > 0.0001:
				y += weights[j] * (transforms[bones[j]] * vertices[i]).y
		var side: int = 0 if vertices[i].x > 0.0 else 1
		height[side] = minf(height[side], y)
	return height

