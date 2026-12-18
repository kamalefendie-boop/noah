extends GutTest
## Проверка локального комплекта моделей до назначения персонажей сценам.

const DIRECTORY: String = "res://assets/characters/"


func test_reserve_clips_target_humanoid_bones() -> void:
	var lib: AnimationLibrary = load("res://assets/anim/reserve/mixamo.res") as AnimationLibrary
	assert_not_null(lib)
	if lib == null:
		return
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/anim/reserve/clips.json"))
	assert_eq(lib.get_animation_list().size(), index.size())
	for key: StringName in [&"pick_up_object", &"shooting_arrow", &"get_up_back", &"bayonet_stab"]:
		assert_true(lib.has_animation(key), str(key))
	for key: StringName in lib.get_animation_list():
		assert_true(index.has(str(key)), str(key))
		var clip: Animation = lib.get_animation(key)
		assert_gt(clip.length, 0.0, str(key))
		for bone: String in ["Hips", "Head", "LeftHand", "RightHand"]:
			var path: NodePath = NodePath("%GeneralSkeleton:" + bone)
			assert_gt(clip.find_track(path, Animation.TYPE_ROTATION_3D), -1, str(key) + " " + bone)


func test_cast_uses_the_same_animation_profile() -> void:
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY + "models.json"))
	var clips: AnimationLibrary = load(NoahFigure.HUMANOID_ANIMS) as AnimationLibrary
	var required: Dictionary = {}
	for clip: StringName in clips.get_animation_list():
		var anim: Animation = clips.get_animation(clip)
		for track: int in anim.get_track_count():
			var path: NodePath = anim.track_get_path(track)
			if path.get_subname_count() == 1 and path.get_name(0) == &"%GeneralSkeleton":
				required[path.get_subname(0)] = true
	assert_true(required.has(&"Hips"))
	assert_true(required.has(&"LeftHand"))
	for entry: Dictionary in catalog:
		var label: String = entry["name"]
		assert_true(entry["rigged"], label)
		if not entry["rigged"]:
			continue
		var packed: PackedScene = load(DIRECTORY + str(entry["file"])) as PackedScene
		assert_not_null(packed, label)
		if packed == null:
			continue
		var actor: Node = packed.instantiate()
		var sk: Skeleton3D = actor.get_node_or_null("%GeneralSkeleton") as Skeleton3D
		assert_not_null(sk, label)
		if sk != null:
			for bone: StringName in required:
				assert_gt(sk.find_bone(bone), -1, label + " " + str(bone))
			for side: String in ["Left", "Right"]:
				for digit: String in ["Thumb", "Index", "Middle", "Ring", "Little"]:
					var tip: String = side + digit + "Distal"
					assert_gt(sk.find_bone(tip), -1, label + " " + tip)
		actor.free()


func test_character_imports_and_pending_rigs() -> void:
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY + "models.json"))
	var files: Dictionary = {}
	for entry: Dictionary in catalog:
		var path: String = DIRECTORY + str(entry["file"])
		assert_false(files.has(path), path)
		files[path] = true
		if not entry["rigged"]:
			# Сырые модели без рига лежат только у автора (needs_rig в .gitignore), в репозитории их нет.
			assert_true(path.ends_with("_unrigged.glb"), path)
			assert_false(FileAccess.file_exists(path + ".import"), path)
			continue
		assert_true(FileAccess.file_exists(path), path)
		var scene: PackedScene = load(path) as PackedScene
		assert_not_null(scene, path)
		if scene == null:
			continue
		var model: Node = scene.instantiate()
		var skeleton: Skeleton3D = model.get_node_or_null("%GeneralSkeleton") as Skeleton3D
		assert_not_null(skeleton, path)
		if skeleton != null:
			for bone: String in ["Head", "Hips", "LeftHand", "RightHand", "LeftFoot", "RightFoot"]:
				assert_gt(skeleton.find_bone(bone), -1, path + " " + bone)
			var meshes: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
			assert_gt(meshes.size(), 0, path)
			for node: Node in meshes:
				var mesh: MeshInstance3D = node as MeshInstance3D
				assert_not_null(mesh.skin, path)
				assert_eq(mesh.get_node_or_null(mesh.skeleton), skeleton, path)
		model.free()
	assert_gt(files.size(), 0)
