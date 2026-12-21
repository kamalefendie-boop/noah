extends "res://docs/art/paint-probe/plaza/plaza_capture.gd"
const Horst = preload("res://scenes/levels/paint_probe/horst.gd")
const Sivy = preload("res://scenes/levels/paint_probe/sivy.gd")
const Shell = preload("res://scenes/levels/tent/shell.gd")
const Prop = preload("res://scenes/levels/camp/prop.gd")


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")
	load("res://tests/kit.gd").reset()
	var camp: Node3D = _setup()
	var objects: Dictionary = camp.get("objects")
	for id: String in objects:
		objects[id].hide()
	var floor_node: Node3D = camp.get_node("Floor")
	var env: Environment = camp.get_node("Light").environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("849792")
	for node: Node in floor_node.get_children():
		if node is GeometryInstance3D:
			node.hide()
	root.msaa_3d = Viewport.MSAA_4X
	root.size = Vector2i(1536,1536)
	cam.size = 9.6
	var tent: Prop = objects.captain_pavilion
	Horst.new().furnish(tent,camp.get("fire"))
	tent.get_node("Awning").hide()
	if tent.has_node("Standard"):
		tent.get_node("Standard").hide()
	cam.position = tent.position+cam.basis.z*55.+cam.basis.y*.35
	tent.show()
	tent.track(tent.position+Vector3(10,0,10),cam.basis.z,1.)
	await _shot("horst")
	tent.hide()
	var sivy: Shell = objects.sivy_tent
	var cover := Sivy.new()
	cover.build(sivy)
	sivy.show()
	root.size = Vector2i(1536,1024)
	cam.size = 6.4
	cam.position = sivy.position+cam.basis.z*55.+cam.basis.y*.61
	for part: Node3D in cover.shell.get_children():
		part.visible = !part.name.begins_with("Room")
	await _shot("sivy")
	var plane := PlaneMesh.new()
	plane.size = Vector2(5.,4.)
	var ground := MeshInstance3D.new()
	ground.mesh = plane
	ground.material_override = floor_node.get_node("Land").material_override
	ground.position.y = .009
	sivy.add_child(ground)
	for part: MeshInstance3D in cover.shell.get_children():
		part.visible = !part.name.begins_with("Roof") and !part.name.begins_with("Flap")
		if part.name.begins_with("Fold"):
			var mat := ShaderMaterial.new()
			var shader := Shader.new()
			shader.code = "shader_type spatial;render_mode cull_disabled, unshaded; varying float h;void vertex(){ h=VERTEX.y; }void fragment(){if(h>.4){discard;} ALBEDO=vec3(.22,.12,.06);}"
			mat.shader = shader
			part.material_override = mat
	await _shot("room")
	quit()
