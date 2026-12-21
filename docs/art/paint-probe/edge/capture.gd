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
	for i: int in range(-2,2):
		cam.position = CENTER+cam.basis.z*55.+cam.basis.x*i*7.2+cam.basis.y*19.2
		await _shot("land_%d_-4"%i)
	for col: int in range(1,4):
		cam.position = CENTER+cam.basis.z*55.+cam.basis.x*col*7.2+cam.basis.y*14.4
		await _shot("land_%d_-3"%col)
	for node: Node in floor_node.get_children():
		if node is GeometryInstance3D:
			node.hide()
	root.msaa_3d = Viewport.MSAA_4X
	for key: String in ["palisade","trail_chevals","log_pile","clearing_stumps"]:
		var item: Node3D = objects[key]
		item.show()
		for part: MeshInstance3D in item.find_children("*","MeshInstance3D",false,false):
			if part.mesh is QuadMesh and key!="palisade":
				part.hide()
		cam.position = item.position+cam.basis.z*55.+cam.basis.y*.5
		if key=="palisade":
			for col: int in 2:
				cam.position = item.position+cam.basis.z*55.+cam.basis.y*(.5-.8*col)+cam.basis.x*(col-.5)*7.2
				await _shot("wall%d"%col)
		elif key=="trail_chevals":
			await _shot(key)
		else:
			if key=="log_pile":
				cam.position-=cam.basis.x*2.35
				objects.clearing_stumps.position = item.position-cam.basis.x*4.85
			else:
				cam.position+=cam.basis.x*2.5
				objects.log_pile.show()
				await _shot("timber")
		item.hide()
	objects.log_pile.hide()
	root.size = Vector2i(1280,1024)
	var tent: Shell = objects.healer_tent as Shell
	cam.position = tent.position+cam.basis.z*55.+cam.basis.y*.24
	tent.show()
	tent.advance(false,1.)
	await _shot("healer")
	tent.advance(true,1.)
	var plane := PlaneMesh.new()
	plane.size = Vector2(tent.half_length,tent.half_width)*2.
	var bed := MeshInstance3D.new()
	bed.mesh = plane
	bed.material_override = floor_node.get_node("Land").material_override
	bed.position.y = .009
	tent.add_child(bed)
	await _shot("ward")
	print("Door ",cam.unproject_position(tent.to_global(Vector3(tent.half_length*tent.door,0,0))))
	quit()
