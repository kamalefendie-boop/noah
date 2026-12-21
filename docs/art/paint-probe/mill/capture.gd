extends "res://docs/art/paint-probe/plaza/plaza_capture.gd"
## Сетка площади. Аргументы после -- это каталог кадров и пары столбец,строка.
## Например, -2,0 — у колеса. На каждом проходе камера остаётся на месте.

func _capture() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("Укажите каталог и один или несколько квадратов X,Y")
		quit(1)
		return
	var camp: Node3D = _setup()
	camp.call("set_phase",0.)
	var objects: Dictionary = camp.get("objects")
	var mill: Node3D = objects.mill
	var kitchen: Node3D = objects.kitchen
	var wheel: Node3D = objects.mill_wheel
	var parts: Array[Node3D] = [mill.get("gear"),mill.get("pinion"),mill.get("runner"),wheel.get("rotor")]
	var static_meshes: Array[Node3D] = []
	for building: Node3D in [mill,kitchen]:
		for child: Node in building.get_children():
			if child is GeometryInstance3D:
				static_meshes.append(child)
	var floor_nodes: Array[Node3D] = []
	for child: Node in camp.get_node("Floor").get_children():
		if child is GeometryInstance3D and child.visible:
			floor_nodes.append(child)
	var env: Environment = camp.get_node("Light").environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("849792")
	root.msaa_3d = Viewport.MSAA_4X
	for cell: String in args.slice(1):
		var xy: PackedStringArray = cell.split(",")
		if xy.size()!=2 or not xy[0].is_valid_int() or not xy[1].is_valid_int():
			push_error("Неверные координаты " + cell)
			quit(1)
			return
		cam.position = CENTER+cam.basis.z*55.+cam.basis.x*int(xy[0])*7.2-cam.basis.y*int(xy[1])*4.8
		for layer: String in ["view","soil","shell","inside","drive"]:
			for id: String in objects:
				objects[id].visible = layer=="view" or (layer!="soil" and id in ["mill","kitchen","mill_wheel"])
			for node: Node3D in floor_nodes:
				node.visible = layer in ["view","soil"]
			for node: Node3D in static_meshes:
				node.visible = layer!="drive"
			for node: Node3D in parts:
				node.visible = layer in ["view","drive"]
			wheel.get_node("Foam").visible = layer=="view"
			for building: Node3D in [mill,kitchen]:
				for mat: ShaderMaterial in building.get("surfaces"):
					mat.set_shader_parameter("inside",float(layer in ["inside","drive"]))
			await _shot(layer+"_"+cell)
	quit()
