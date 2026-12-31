extends GutTest

const Preview = preload("res://scenes/cast_preview.gd")
const Equipment = preload("res://scenes/cast_equipment.gd")
const Pose = preload("res://scenes/cast_pose.gd")


func _bend(sk: Skeleton3D, side: String) -> float:
	var hand: Vector3 = Pose.point(sk, side + "Hand")
	var forearm: Vector3 = hand - Pose.point(sk, side + "LowerArm")
	return rad_to_deg(forearm.angle_to(Pose.point(sk, side + "MiddleProximal") - hand))


func _check_swing(preview: Preview, key: String) -> void:
	var sk: Skeleton3D = preview.skeleton
	var head: int = sk.find_bone("Head")
	var lift: float = -90.0
	var wrist: float = 0.0
	for frame: int in 48:
		sk.reset_bone_poses()
		Equipment.combat_pose(preview.mixer, sk, frame / 12.0)
		preview.equipment._process_modification()
		var axes: Basis = sk.get_bone_global_pose(head).basis * sk.get_bone_global_rest(head).basis.inverse()
		lift = maxf(lift, rad_to_deg(asin((axes * Vector3.BACK).normalized().y)))
		wrist = maxf(wrist, _bend(sk, "Left"))
	assert_lte(lift, 9.1, key + " — подбородок при замахе")
	# Сивый держит топор обеими руками (#661), у остальных левая свободна.
	assert_lte(wrist, 44.1 if key == "sivy" else 27.1, key + " — левая кисть")


func test_scavenger_jaw_follows_head() -> void:
	var model: PackedScene = load(Preview.DIRECTORY + "goblin_scavenger/goblin_scavenger_rigged.glb") as PackedScene
	var actor: Node = model.instantiate()
	add_child_autofree(actor)
	var mesh: MeshInstance3D = actor.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var arrays: Array = mesh.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var stride: int = roundi(float(bones.size()) / points.size())
	var checked: int = 0
	var loose: int = 0
	# Область под носом в исходной позе, где раньше подбородок тянулся за грудью.
	for i: int in points.size():
		var p: Vector3 = points[i]
		if absf(p.x) > 0.19 or p.y < 0.94 or p.y > 1.035 or p.z < 0.30:
			continue
		checked += 1
		for j: int in range(i * stride, (i + 1) * stride):
			if weights[j] > 0.001 and mesh.skin.get_bind_name(bones[j]) != &"Head":
				loose += 1
	assert_gt(checked, 50)
	assert_eq(loose, 0)


## При сгибании обе стороны стыка должны двигаться и освещаться одинаково.
func _check_wrists(mesh: MeshInstance3D, key: String) -> void:
	var body: Array = mesh.mesh.surface_get_arrays(0)
	var hand: Array = mesh.mesh.surface_get_arrays(1)
	var points: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	var skin: PackedVector3Array = hand[Mesh.ARRAY_VERTEX]
	var index: Dictionary[Vector3, int] = {}
	for i: int in points.size():
		index[points[i]] = i
	var shared: Dictionary[StringName, int] = {}
	var errors: int = 0
	for j: int in skin.size():
		var i: int = index.get(skin[j], -1)
		if i < 0:
			continue
		var normal: Vector3 = body[Mesh.ARRAY_NORMAL][i]
		if normal.dot(hand[Mesh.ARRAY_NORMAL][j]) < 0.999:
			errors += 1
		for k: int in 4:
			var w: float = hand[Mesh.ARRAY_WEIGHTS][4 * j + k]
			var bone: int = hand[Mesh.ARRAY_BONES][4 * j + k]
			if not is_equal_approx(w, body[Mesh.ARRAY_WEIGHTS][4 * i + k]):
				errors += 1
			if w > 0.0 and bone != body[Mesh.ARRAY_BONES][4 * i + k]:
				errors += 1
			if w > 0.99:
				var bind: StringName = mesh.skin.get_bind_name(bone)
				shared[bind] = shared.get(bind, 0) + 1
	assert_eq(errors, 0, key + " — нормали и веса запястий")
	for side: StringName in [&"LeftLowerArm", &"RightLowerArm"]:
		assert_gt(int(shared.get(side, 0)), 20, key + " — " + str(side))


## Измеряем кожу после деформации, а не расстояние от рукояти до костей.
func _check_knife(mesh: MeshInstance3D, sk: Skeleton3D, knife: Node3D) -> void:
	var arrays: Array = mesh.mesh.surface_get_arrays(1)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var transforms: Array[Transform3D] = []
	var digits: Array[String] = []
	for j: int in mesh.skin.get_bind_count():
		var name_in_skin: StringName = mesh.skin.get_bind_name(j)
		var joint: Transform3D = sk.get_bone_global_pose(sk.find_bone(name_in_skin))
		transforms.append(knife.transform.affine_inverse() * joint * mesh.skin.get_bind_pose(j))
		var finger: String = ""
		for digit: String in ["Index", "Middle", "Ring", "Little", "Thumb"]:
			if String(name_in_skin).begins_with("Right" + digit):
				finger = digit
		digits.append(finger)
	var nearest: Dictionary[String, float] = {}
	for v: int in points.size():
		var point: Vector3 = Vector3.ZERO
		var strongest: int = v * 4
		for j: int in range(v * 4, v * 4 + 4):
			point += weights[j] * (transforms[bones[j]] * points[v])
			if weights[j] > weights[strongest]:
				strongest = j
		var digit: String = digits[bones[strongest]]
		if digit.is_empty() or absf(point.y) > 0.055:
			continue
		# Полуоси овальной рукояти метательного ножа на участке хвата.
		var distance: float = Vector2(point.x / 0.0093, point.z / 0.021).length()
		nearest[digit] = minf(nearest.get(digit, INF), distance)
	assert_eq(nearest.size(), 5)
	for digit: String in nearest:
		assert_between(nearest[digit], 0.85, 1.16, "Ной — касание рукояти " + digit)


func test_catalog_poses_and_equipment() -> void:
	var preview: Preview = Preview.new()
	add_child_autofree(preview)
	preview.set_process(false)
	var roles: Dictionary = {}
	var heights: Dictionary = {}
	var weapons: Dictionary = {
		"archer": "bow", "goblin_archer": "shortbow", "beggar": "axe",
		"horst": "sword", "sivy": "heavy_axe", "knight": "sword", "noah": "thrower",
	}
	var claws: int = 0
	for i: int in preview.catalog.size():
		preview.show_model(i)
		var key: String = str(preview.catalog[i]["file"]).get_base_dir()
		roles[key] = true
		var mesh: MeshInstance3D = preview.actor.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		if key in ["noah", "goblin"]:
			heights[key] = mesh.mesh.get_aabb().size.y
		if key.begins_with("goblin"):
			assert_eq(mesh.mesh.get_surface_count(), 3, key)
			var arrays: Array = mesh.mesh.surface_get_arrays(2)
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var tips: Dictionary = {}
			for j: int in bones.size():
				if weights[j] > 0.99:
					tips[mesh.skin.get_bind_name(bones[j])] = true
			for side: String in ["Left", "Right"]:
				for digit: String in ["Thumb", "Index", "Middle", "Ring", "Little"]:
					assert_true(tips.has(StringName(side + digit + "Distal")), key + side + digit)
			claws += 1
		else:
			assert_eq(mesh.mesh.get_surface_count(), 2, key)
		_check_wrists(mesh, key)
		preview._process(0.35)
		await get_tree().process_frame
		assert_true(preview.mixer.is_playing(), key)
		if weapons.has(key):
			assert_not_null(preview.equipment, key)
			assert_eq(preview.equipment.weapon, weapons[key], key)
		if preview.equipment != null:
			var gear: Equipment = preview.equipment
			gear._process_modification()
			var side_held: String = "Left" if gear.is_bow() else "Right"
			assert_eq(gear._poses.get(side_held, {}).get("item"), gear.weapon, key)
			for side: String in gear._poses:
				assert_eq(gear._targets[side].size(), 15, key + side)
				var handle: Node3D = gear.offhand if side == "Left" and gear.offhand != null else gear.main
				var across: Vector3 = Pose.axes(preview.skeleton, side).x
				assert_gt(absf(across.dot(handle.transform.basis.y.normalized())), 0.999, key + side)
			if key == "noah":
				assert_almost_eq(gear.main.scale.x, 0.85, 0.0001)
				_check_knife(mesh, preview.skeleton, gear.main)
			elif key == "shchuka":
				assert_almost_eq(gear.main.scale.x, 1.0, 0.0001)
			assert_true(gear.main.transform.is_finite(), key)
			assert_gt(gear.main.position.length(), 0.1, key)
			if key == "yon":
				gear._process_modification()
				var thumb: Vector3 = Pose.point(preview.skeleton, "RightThumbDistal")
				var local: Vector3 = gear.main.transform.affine_inverse() * thumb
				var distance: float = Vector2(local.x, local.z).length()
				assert_lt(distance, 0.042, "Большой палец не оттопырен")
				assert_gt(distance, 0.018, "Сустав не провалился в рукоять")
			if key in ["goblin_chief", "beggar", "horst", "sivy"]:
				_check_swing(preview, key)
			if key == "knight":
				assert_not_null(gear.offhand)
				var sk: Skeleton3D = preview.skeleton
				var hip: int = sk.find_bone("Hips")
				var rest: Vector3 = sk.get_bone_global_rest(hip).origin
				var peak: float = 0.0
				for frame: int in 120:
					Equipment.combat_pose(preview.mixer, sk, frame / 30.0)
					peak = maxf(peak, sk.get_bone_global_pose(hip).origin.distance_to(rest))
				assert_lt(peak, 0.3, "Латник не взлетает при ударе")
			if gear.is_bow():
				var quiver: String = "reed_quiver.glb" if key == "goblin_archer" else "quiver.glb"
				assert_eq(gear.quiver.scene_file_path.get_file(), quiver, key)
				preview.clock = 3.0
				preview._process(0.0)
				await get_tree().process_frame
				assert_true(gear.arrow.visible)
				assert_eq(gear.strings.size(), 2)
				assert_true(gear.arrow.transform.is_finite())
				gear._process_modification()
				assert_lte(_bend(preview.skeleton, "Right"), 49.1, key + " — натяжение лука")
				if key == "goblin_archer":
					var head: Vector3 = Pose.point(preview.skeleton, "Head")
					for joint: String in ["RightHand", "RightMiddleIntermediate"]:
						assert_gt(Pose.point(preview.skeleton, joint).distance_to(head), 0.19, "Пальцы вне капюшона")
				preview._process(0.55)
				await get_tree().process_frame
				assert_false(gear.arrow.visible)
	assert_true(roles.has("archer"))
	assert_true(roles.has("goblin"))
	assert_true(roles.has("goblin_scavenger"))
	assert_eq(claws, 4)
	assert_gt(heights["goblin"], heights["noah"])
	assert_lt(heights["goblin"], heights["noah"] * 1.05)



func test_horns_bowstrings_and_quiver_keep_their_ink_and_colour() -> void:
	var gear := preload("res://burin/gear.gd")
	for key: String in ["goblin","goblin_archer","goblin_scavenger","goblin_chief","archer"]:
		var actor := Node3D.new()
		add_child_autofree(actor)
		var fig := PersonFigure.new()
		assert_true(fig.build_model(actor,key,0,true))
		var details: Array[Dictionary] = []
		for part: MeshInstance3D in fig.model.find_children("*","MeshInstance3D",true,false):
			if part.mesh == null: continue
			for i: int in part.mesh.get_surface_count():
				var original := part.get_active_material(i) as StandardMaterial3D
				if original != null and original.resource_name.trim_suffix(" | engraving") in ["Horn","Linen","Wire","Ink"]:
					details.append({"part":part,"index":i,"base":original})
		assert_gt(details.size(),0,key)
		gear.install(fig.model)
		for item: Dictionary in details:
			var mat := item.part.get_active_material(item.index) as ShaderMaterial
			assert_not_null(mat,key)
			if mat == null: continue
			assert_eq(mat.shader,preload("res://burin/gear.gdshader"))
			assert_eq(mat.get_shader_parameter("gear_tint"),item.base.albedo_color)
			assert_false(mat.get_shader_parameter("gear_iron"))
