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
	for key: String in ["mill","kitchen"]:
		var building: Node3D = objects[key]
		building.show()
		for node: Node in building.get_children():
			if node is MeshInstance3D:
				if node.material_override is StandardMaterial3D:
					node.hide()
					continue
				var mat := ShaderMaterial.new()
				var shader := Shader.new()
				var test := "h>=3.199" if key=="mill" else ("true" if node.name.begins_with("pine") or node.name.begins_with("boards") else "false")
				shader.code = "shader_type spatial;render_mode unshaded,cull_disabled;varying float h;void vertex(){h=(MODEL_MATRIX*vec4(VERTEX,1.)).y;}void fragment(){ALBEDO="+test+"?vec3(1.,0.,0.):vec3(.12,.06,.02);}"
				mat.shader = shader
				node.material_override = mat
			elif node is Node3D:
				node.hide()
		if key=="mill":
			for j: int in 3:
				for i: int in 2:
					cam.position = CENTER+cam.basis.z*55.+(cam.basis.x*(768+1344*i-4144)-cam.basis.y*(512+768*j-1848))/160.
					await _shot("mill%d%d"%[i,j])
		else:
			root.size = Vector2i(1728,1152)
			cam.size = 7.2
			cam.position = CENTER+cam.basis.z*55.+(cam.basis.x*(-1744)-cam.basis.y*288)/160.
			await _shot("kitchen")
		building.hide()
	quit()
