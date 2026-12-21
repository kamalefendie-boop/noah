extends "res://docs/art/paint-probe/plaza/plaza_capture.gd"
const AT := {"hitching_rail":Vector2(377,423),"laundry":Vector2(1158,419),"latrine":Vector2(795,810)}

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
	cam.position = CENTER+cam.basis.z*55.
	for key: String in AT:
		var obj: Node3D = objects[key]
		obj.show()
		var uv: Vector2 = AT[key]-Vector2(768,512)
		var point := CENTER+cam.basis.x*uv.x/160.-cam.basis.y*uv.y/160.
		obj.position = point-cam.basis.z*point.y/cam.basis.z.y
		for part: MeshInstance3D in obj.find_children("*","MeshInstance3D",false,false):
			if part.mesh is QuadMesh and part.rotation.x< -1.:
				part.hide()
	await _shot("work")
	quit()
