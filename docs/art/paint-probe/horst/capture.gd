extends "res://docs/art/paint-probe/plaza/plaza_capture.gd"
const Horst = preload("res://scenes/levels/paint_probe/horst.gd")
const Prop = preload("res://scenes/levels/camp/prop.gd")

func _capture() -> void:
	var camp: Node3D = _setup()
	var objects: Dictionary = camp.get("objects")
	var tent: Prop = objects.captain_pavilion
	Horst.new().furnish(tent,camp.get("fire"))
	for id: String in objects:
		objects[id].hide()
	var floor_node: Node3D = camp.get_node("Floor")
	var env: Environment = camp.get_node("Light").environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("849792")
	floor_node.get_node("Water").hide()
	for j: int in [-2,-3]:
		for i: int in range(-3,1 if j==-3 else -1):
			cam.position = CENTER+cam.basis.z*55.+cam.basis.x*i*7.2-cam.basis.y*j*4.8
			await _shot("land_%d_%d"%[i,j])
	for node: Node in floor_node.get_children():
		if node is GeometryInstance3D:
			node.hide()
	root.msaa_3d = Viewport.MSAA_4X
	root.size = Vector2i(1536,1536)
	cam.size = 9.6
	cam.position = tent.position+cam.basis.z*55.+cam.basis.y*.35
	tent.show()
	tent.track(tent.position+Vector3(10,0,10),cam.basis.z,1.)
	await _shot("outside")
	tent.track(tent.position,cam.basis.z,1.)
	var disk := CylinderMesh.new()
	disk.height = .006
	disk.top_radius = 3.47
	disk.bottom_radius = 3.47
	disk.radial_segments = 96
	var ground := MeshInstance3D.new()
	ground.mesh = disk
	ground.material_override = floor_node.get_node("Land").material_override
	ground.position.y = .007
	tent.add_child(ground)
	await _shot("inside")
	quit()
