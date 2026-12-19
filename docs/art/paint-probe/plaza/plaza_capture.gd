extends SceneTree

const CENTER: Vector3 = Vector3(68.5,0,88.1)
const PLATES: Array[Dictionary] = [
	{"big_fire":Vector2(532,530),"small_fire":Vector2(1245,542)},
	{"weapon_rack":Vector2(465,655),"woodpile":Vector2(1110,505)}]
var out: String
var cam: Camera3D

func _initialize() -> void:
	call_deferred("_capture")

func _shot(key: String) -> void:
	for i: int in 4:
		await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img.save_png(out.path_join(key+".png"))!=OK:
		quit(1)
	print(key," ",img.get_size())

func _setup() -> Node3D:
	out = OS.get_cmdline_user_args()[0]
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1536,1024)
	var camp: Node3D = (load("res://scenes/levels/camp_test.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(camp)
	camp.set_process(false)
	for key: String in ["Names","Noah","Receiver","Floor/Print"]:
		camp.get_node(key).hide()
	var light: DirectionalLight3D = camp.get_node("Sun")
	light.shadow_enabled = false
	light.light_energy = .83
	light.look_at(Vector3(.2,-1.,.9),Vector3.UP)
	var env: Environment = camp.get_node("Light").environment
	env.ambient_light_energy = .96
	env.ambient_light_color = Color("fffaf3")
	var world: Node3D = camp.get_node("Floor")
	cam = world.get_node("Camera3D")
	cam.rotation_degrees = Vector3(-50,45,0)
	cam.size = 6.4
	return camp

func _capture() -> void:
	var camp: Node3D = _setup()
	var world: Node3D = camp.get_node("Floor")
	var env: Environment = camp.get_node("Light").environment
	var objects: Dictionary = camp.get("objects")
	var hearth: RefCounted = load("res://scenes/levels/paint_probe/hearth.gd").new()
	hearth.call("rebuild",objects)
	for whole: bool in [true,false]:
		if not whole:
			for id: String in objects:
				objects[id].hide()
		for j: int in 3:
			for i: int in 3:
				cam.position = CENTER+cam.basis.z*55.+cam.basis.x*(i-1)*7.2-cam.basis.y*(j-1)*4.8
				await _shot(("view" if whole else "soil")+"%d%d" % [i,j])
	for node: Node in world.get_children():
		if node is GeometryInstance3D:
			node.hide()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("849792")
	root.msaa_3d = Viewport.MSAA_4X
	cam.position = CENTER+cam.basis.z*55.
	for index: int in PLATES.size():
		var plate: Dictionary = PLATES[index]
		for id: String in plate:
			var pos: Vector2 = plate[id]-Vector2(768,512)
			var point: Vector3 = CENTER+cam.basis.x*pos.x/160.-cam.basis.y*pos.y/160.
			objects[id].position = point-cam.basis.z*(point.y/cam.basis.z.y)
			objects[id].show()
		await _shot("props%d" % index)
		for id: String in plate:
			objects[id].hide()
	quit()
