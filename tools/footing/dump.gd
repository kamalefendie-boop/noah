extends Node
## Снимает твёрдые формы лагеря для footing.py: треугольники в мировых осях и проходимые клетки.
## Лес берётся из каркаса, по которому он нарисован: листы с прозрачным полем шире самих брёвен.
## Запуск — README.md рядом.
const Frame = preload("res://scenes/levels/forest/frame.gd")
const LOW := .10
const HIGH := 1.75


class MainCamp extends "res://scenes/exploration/exploration.gd":
	func _ready() -> void:
		_show_start()


func _ready() -> void:
	var out := OS.get_environment("FOOTING_OUT")
	TestKit.reset(12345, true)
	var game := MainCamp.new()
	add_child(game)
	for child: Node in game.get_children():
		if child is StartMenu:
			child.chosen.emit(true)
	Clock.running = false
	for i: int in 20:
		await get_tree().process_frame
	var view: WorldView = game._view
	var people: Array[Node] = [view.noah]
	for group: Dictionary in [view._people, view._units]:
		for id: String in group:
			people.append(group[id].node)
	var file := FileAccess.open(out + "/tris.bin", FileAccess.WRITE)
	var names: Array[Dictionary] = []
	var total := 0
	for node: GeometryInstance3D in view.find_children("*", "GeometryInstance3D", true, false):
		if people.any(func(p: Node) -> bool: return p == node or p.is_ancestor_of(node)):
			continue
		var mesh: Mesh = null
		var places: Array[Transform3D] = []
		if node is MeshInstance3D:
			mesh = (node as MeshInstance3D).mesh
			places.append(node.global_transform)
		elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
			var many: MultiMesh = (node as MultiMeshInstance3D).multimesh
			mesh = many.mesh
			for i: int in many.instance_count:
				places.append(node.global_transform * many.get_instance_transform(i))
		if mesh == null or places.is_empty():
			continue
		var path := str(view.get_path_to(node))
		var kind := mesh.resource_path.get_file().left(2).to_int() if path.contains("Forest") else -1
		if kind >= 10 and kind < 16:
			mesh = Frame.new().build(kind)
		var corners := _corners(mesh)
		var first := total
		for place: Transform3D in places:
			var at := place * corners
			var keep := PackedVector3Array()
			for k: int in range(0, at.size() - 2, 3):
				var ys := Vector3(at[k].y, at[k + 1].y, at[k + 2].y)
				if ys[ys.max_axis_index()] > LOW and ys[ys.min_axis_index()] < HIGH:
					keep.append_array(at.slice(k, k + 3))
			file.store_buffer(keep.to_byte_array())
			total += keep.size() / 3
		if total > first:
			names.append({"path": path, "kind": kind, "first": first, "count": total - first, "layers": node.layers})
	file.close()
	var walk: Array = []
	for y: int in ArcData.map_size().y:
		for x: int in ArcData.map_size().x:
			if Grid.is_walkable(Vector2i(x, y)):
				walk.append([x, y])
	# Уже закрытые этим же расчётом клетки решаются заново.
	for cell: Vector2i in Footing.world_closed():
		walk.append([cell.x, cell.y])
	var rooms: Dictionary = ArcData.map()["rooms"]
	FileAccess.open(out + "/scene.json", FileAccess.WRITE).store_string(JSON.stringify({"names": names, "walk": walk,
			"size": [ArcData.map_size().x, ArcData.map_size().y], "noah": [WorldState.noah_x, WorldState.noah_y],
			"rooms": rooms}))
	print("Снято форм: %d, треугольников: %d, клеток: %d" % [names.size(), total, walk.size()])
	get_tree().quit()


static func _corners(mesh: Mesh) -> PackedVector3Array:
	var out := PackedVector3Array()
	for surface: int in mesh.get_surface_count():
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arrays := mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if arrays[Mesh.ARRAY_INDEX] == null or (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			out.append_array(points)
		else:
			for i: int in arrays[Mesh.ARRAY_INDEX]:
				out.append(points[i])
	return out
