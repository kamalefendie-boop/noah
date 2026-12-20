extends "res://docs/art/paint-probe/plaza/plaza_capture.gd"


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
	for row: int in range(-2,6):
		cam.position = CENTER+cam.basis.z*55.+cam.basis.x*4*7.2-cam.basis.y*row*4.8
		await _shot("land_4_%d"%row)
	quit()
