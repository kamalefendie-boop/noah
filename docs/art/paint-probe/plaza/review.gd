extends SceneTree

var camp: Node3D
var out: String


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	out = OS.get_cmdline_user_args()[0].path_join("stills")
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920,1080)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	print("GPU ",RenderingServer.get_video_adapter_name()," viewport ",root.size)
	camp = (load("res://scenes/levels/paint_probe/plaza.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(camp)
	camp.set_process(false)
	var player: AnimationPlayer = camp.get("player")
	player.pause()
	player.seek(.35,true)
	var water: ShaderMaterial = camp.get_node("Floor/Water").material_override
	water.set_shader_parameter("frozen_time",2.75)
	camp.get_node("Names").hide()
	camp.call("set_phase",.17)
	for zoom: int in [7,11,13]:
		camp.call("inspect",Vector2(68.1,87.55),zoom)
		for enabled: bool in [false,true]:
			camp.call("set_painted",enabled)
			for i: int in 36:
				await process_frame
			var samples: Array[float] = []
			for run: int in 3:
				var start: int = Time.get_ticks_usec()
				for i: int in 120:
					await process_frame
				samples.append(120000000./(Time.get_ticks_usec()-start))
			samples.sort()
			print(zoom," ink=",enabled," median FPS ",samples[1]," samples ",samples)
	await _frame("01-original",Vector2(68.1,87.55),13.,false)
	await _frame("02-square",Vector2(68.1,87.55),13.)
	await _frame("03-crossing",Vector2(67.96,87.25),11.)
	await _frame("04-hearth",Vector2(68.45,88.56),7.)
	await _frame("05-spit",Vector2(71.15,84.38),7.)
	await _frame("06-raven",Vector2(63.85,88.95),7.)
	await _frame("07-mill-path",Vector2(64.68,91.38),7.)
	await _frame("horst",Vector2(56.15,83.15),8.)
	await _frame("canopy",Vector2(59.3,85.2),10.)
	camp.get_node("Noah").hide()
	camp.get_node("Receiver").hide()
	var objects: Dictionary = camp.get("objects")
	for id: String in objects:
		objects[id].hide()
	await _frame("08-ground",Vector2(68.1,87.55),13.)
	quit()


func _frame(key: String, point: Vector2, zoom: float, painted: bool=true) -> void:
	camp.call("inspect",point,zoom)
	camp.call("set_painted",painted)
	for i: int in 5:
		await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	assert(img.get_size()==Vector2i(1920,1080))
	var quality: float = .954
	var bytes: PackedByteArray = img.save_jpg_to_buffer(quality)
	while bytes.size()>=990000 and quality>.6:
		quality-=.02
		bytes = img.save_jpg_to_buffer(quality)
	var dest: FileAccess = FileAccess.open(out.path_join(key+".jpg"),FileAccess.WRITE)
	dest.store_buffer(bytes)
	print(key," ",bytes.size())
