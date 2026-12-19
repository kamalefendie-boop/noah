extends "res://docs/art/paint-probe/plaza/plaza_capture.gd"
## Квадраты земли примыкают к площади с севера, востока и юга.
const Shell = preload("res://scenes/levels/tent/shell.gd")
const LIFT: float = .24

func _capture() -> void:
	var camp: Node3D = _setup()
	var objects: Dictionary = camp.get("objects")
	for id: String in objects:
		objects[id].hide()
	var floor_node: Node3D = camp.get_node("Floor")
	var env: Environment = camp.get_node("Light").environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("849792")
	floor_node.get_node("Water").hide()
	for j: int in range(-2,3):
		for i: int in range(-1,4):
			if i<=1 and absi(j)<=1:
				continue
			cam.position = CENTER+cam.basis.z*55.+cam.basis.x*i*7.2-cam.basis.y*j*4.8
			await _shot("land_%d_%d"%[i,j])
	for node: Node in floor_node.get_children():
		if node is GeometryInstance3D:
			node.hide()
	root.msaa_3d = Viewport.MSAA_4X
	root.size = Vector2i(1280,1024)
	for index: int in range(1,9):
		var tent: Shell = objects["squad_tent_%d"%index] as Shell
		cam.position = tent.position+cam.basis.z*55.+cam.basis.y*LIFT
		tent.show()
		tent.advance(false,1.)
		await _shot("shell%d"%index)
		tent.advance(true,1.)
		var plane: PlaneMesh = PlaneMesh.new()
		plane.size = Vector2(tent.half_length,tent.half_width)*2.
		var bed: MeshInstance3D = MeshInstance3D.new()
		bed.mesh = plane
		bed.material_override = floor_node.get_node("Land").material_override
		bed.position.y = .009
		tent.add_child(bed)
		await _shot("room%d"%index)
		var entry: Vector3 = tent.to_global(Vector3(tent.half_length*tent.door,0,0))
		print(index," вход ",cam.unproject_position(entry)," мир ",entry)
		tent.hide()
	quit()
