extends SceneTree
## Запуск из корня проекта с --headless -s tools/bake_fabric.gd -- путь_к_python_с_numpy.
## Геометрия после импорта нужна в том же порядке вершин, что получит игра.
const Map = preload("res://scenes/fabric_map.gd")


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Укажите Python с NumPy после --")
		quit(1)
		return
	for key: String in Map.CUT:
		if args.size() > 1 and key not in args:
			continue
		var file: String = "res://assets/characters/%s/%s_rigged.glb" % [key, key]
		var scene: PackedScene = load(file)
		var model: Node = scene.instantiate()
		var saved: bool = false
		for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if node.skin != null:
				saved = _bake(args[0], key, node)
				break
		model.free()
		if not saved:
			push_error(key)
			quit(1)
			return
	quit()


func _bake(python: String, key: String, node: MeshInstance3D) -> bool:
	var a: Array = node.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var names: Array[String] = []
	for i: int in node.skin.get_bind_count():
		names.append(node.skin.get_bind_name(i))
	var path: String = ProjectSettings.globalize_path("user://fabric.bin")
	var stream: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	stream.store_line(JSON.stringify([names, vertices.size(), a[Mesh.ARRAY_INDEX].size(), key]))
	for slot: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX]:
		stream.store_buffer(a[slot].to_byte_array())
	if node.mesh.get_surface_count() > 1:
		stream.store_buffer(node.mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX].to_byte_array())
	stream.close()
	var output: Array = []
	var status: int = OS.execute(python, [ProjectSettings.globalize_path("res://tools/fabric_weights.py"), path], output, true)
	if status != 0:
		push_error(str(output))
		return false
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.size() != vertices.size() * 32:
		return false
	var patch: Resource = Resource.new()
	patch.set_meta("weights", bytes)
	patch.set_meta("signature", hash([vertices, a[Mesh.ARRAY_BONES], a[Mesh.ARRAY_WEIGHTS], names]))
	print(key, " ", vertices.size())
	return ResourceSaver.save(patch, "res://assets/characters/%s/fabric.res" % key, ResourceSaver.FLAG_COMPRESS) == OK
