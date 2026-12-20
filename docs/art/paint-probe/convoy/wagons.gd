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
	for node: Node in floor_node.get_children():
		if node is GeometryInstance3D:
			node.hide()
	root.msaa_3d = Viewport.MSAA_4X
	root.size = Vector2i(1280,1024)
	for key: String in ["cart_2","cart_4","cart_5"]:
		var vehicle: Node3D = objects[key]
		cam.position = vehicle.position+cam.basis.z*55.+cam.basis.y*.24
		vehicle.show()
		await _shot(key)
		vehicle.hide()
	quit()
