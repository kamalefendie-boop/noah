extends GutTest
## Проверка локального комплекта моделей до назначения персонажей сценам.

const DIRECTORY: String = "res://assets/characters/"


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
