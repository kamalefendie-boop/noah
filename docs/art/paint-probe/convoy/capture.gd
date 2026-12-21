extends "res://docs/art/paint-probe/plaza/plaza_capture.gd"
const Shell = preload("res://scenes/levels/tent/shell.gd")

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
	for col: int in range(-1,4):
		for row: int in range(3,6):
			cam.position = CENTER+cam.basis.z*55.+cam.basis.x*col*7.2-cam.basis.y*row*4.8
			await _shot("land_%d_%d"%[col,row])
	for node: Node in floor_node.get_children():
		if node is GeometryInstance3D:
			node.hide()
	root.msaa_3d = Viewport.MSAA_4X
	for key: String in ["sivy_tent","convoy_tent_1","convoy_tent_2","drivers_tent"]:
		root.size = Vector2i(1536 if key=="sivy_tent" else 1280,1024)
		var tent: Shell = objects[key] as Shell
		cam.position = tent.position+cam.basis.z*55.+cam.basis.y*.24
		tent.show()
		tent.advance(false,1.)
		await _shot(key)
		tent.advance(true,1.)
		var plane := PlaneMesh.new()
		plane.size = Vector2(tent.half_length,tent.half_width)*2.
		var bed := MeshInstance3D.new()
		bed.mesh = plane
		bed.material_override = floor_node.get_node("Land").material_override
		bed.position.y = .009
		tent.add_child(bed)
		await _shot(key+"_in")
		print("Door ",cam.unproject_position(tent.to_global(Vector3(tent.half_length*tent.door,0,0))))
		tent.hide()
	quit()
