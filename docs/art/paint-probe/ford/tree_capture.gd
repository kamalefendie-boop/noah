extends "res://docs/art/paint-probe/plaza/plaza_capture.gd"
const FordTree = preload("res://scenes/levels/paint_probe/ford_tree.gd")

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
	var tree := FordTree.new()
	camp.add_child(tree)
	tree.position = CENTER
	tree.build()
	tree.tips.hide()
	tree.pivot.position.x = FordTree.FIGURE
	cam.position = CENTER+cam.basis.z*55.+cam.basis.y*FordTree.LIFT-cam.basis.x*FordTree.SHIFT
	await _shot("tree")
	quit()
