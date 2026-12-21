extends SceneTree

const PARTS: Array[String] = ["squad_tent_6","drivers_tent","convoy_tent_1","convoy_tent_2","cart_1","cart_2","cheval_1","inside"]
var cam: Camera3D
var out: String

func _initialize() -> void:
	call_deferred("_run")

func _save(key: String) -> void:
	for i: int in 3:
		await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img.save_png(out.path_join(key+".png"))!=OK:
		quit(1)
	print(key,img.get_size())

func _run() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	root.borderless = true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280,1024)
	root.msaa_3d = Viewport.MSAA_4X
	var camp: Node3D = (load("res://scenes/levels/camp_test.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(camp)
	camp.set_process(false)
	for key: String in ["Names","Noah","Receiver","Floor/Print"]:
		camp.get_node(key).hide()
	var light: DirectionalLight3D = camp.get_node("Sun")
	light.shadow_enabled = false
	light.light_energy = .8
	light.look_at(Vector3(.2,-1.,.9),Vector3.UP)
	var env: Environment = camp.get_node("Light").environment
	env.ambient_light_energy = .96
	env.ambient_light_color = Color("fffaf3")
	var floor_node: Node3D = camp.get_node("Floor")
	cam = floor_node.get_node("Camera3D")
	cam.rotation_degrees = Vector3(-50,45,0)
	cam.size = 6.4
	var objects: Dictionary = camp.get("objects")
	for id: String in objects:
		objects[id].hide()
	for item: Node in floor_node.get_children():
		if item is GeometryInstance3D:
			item.hide()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("849792")
	for id: String in PARTS:
		var node: Node3D = objects["squad_tent_6" if id=="inside" else id]
		node.show()
		cam.position = node.position+cam.basis.z*55.+cam.basis.y*.24
		if id=="inside":
			node.call("advance",true,1.)
			floor_node.get_node("Land").show()
		await _save(id)
		node.hide()
	for item: Node in floor_node.get_children():
		if item is GeometryInstance3D:
			item.show()
	root.size = Vector2i(1536,1024)
	root.msaa_3d = Viewport.MSAA_DISABLED
	for j: int in 6:
		for i: int in 6:
			cam.position = Vector3(94.,0,91.)+cam.basis.z*55.+cam.basis.x*(i-2.5)*7.2-cam.basis.y*(j-2.5)*4.8
			await _save("floor%d%d" % [i,j])
	quit()
