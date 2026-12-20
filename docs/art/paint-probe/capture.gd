extends SceneTree

const OUT: String = "res://docs/art/paint-probe/"
const CENTER: Vector2 = Vector2(97.45,95.35)
const SIZE: Vector2i = Vector2i(1536,1024)
const DENSITY: float = 160.
const IDS: Array[String] = ["cart_3","cheval_2","cart_2"]


func _initialize() -> void:
	call_deferred("_shoot")


func _save(key: String) -> void:
	for i: int in 5:
		await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	print(key," ",img.get_size())
	if img.get_size()!=SIZE or img.save_png(OUT+key+".png")!=OK:
		quit(1)


func _shoot() -> void:
	root.borderless = true
	root.size = SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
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
	floor_node.call("inspect_at",CENTER,7.)
	var cam: Camera3D = floor_node.get_node("Camera3D")
	cam.rotation_degrees = Vector3(-50,45,0)
	cam.size = SIZE.y/DENSITY
	print(cam.unproject_position(cam.position+cam.basis.x-cam.basis.z*55.))
	var objects: Dictionary = camp.get("objects")
	for id: String in objects:
		objects[id].hide()
	await _save("ground-3d")
	for id: String in IDS:
		objects[id].show()
	await _save("frame-3d")
	for item: Node in floor_node.get_children():
		if item is GeometryInstance3D:
			item.hide()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("849792")
	await _save("isolated-3d")
	env.background_color = Color.BLACK
	for i: int in IDS.size():
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = [Color.RED,Color.GREEN,Color.BLUE][i]
		for mesh: MeshInstance3D in objects[IDS[i]].find_children("*","MeshInstance3D",true,false):
			mesh.material_override = mat
	await _save("ids")
	quit()
