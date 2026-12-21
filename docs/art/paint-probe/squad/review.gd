extends SceneTree

var camp: Node3D
var out: String


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	out = OS.get_cmdline_user_args()[0].path_join("squadshots")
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
	for zoom: int in ([] if OS.get_cmdline_user_args().has('quick') else [13]):
		camp.call("inspect",Vector2(68.5,80.8),zoom)
		camp.get_node("Floor").call("inspect_at",Vector2(67.5,79.3),zoom)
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
	await _frame("01-frame",Vector2(68.5,80.8),13.,false)
	await _frame("02-north",Vector2(68.5,80.8),13.)
	await _frame("03-door",Vector2(69.15,76.8),7.)
	await _frame("04-beds",Vector2(63.3,79.7),7.)
	await _frame("05-east",Vector2(77.1,79.1),11.)
	await _frame("06-inner",Vector2(79.4,75),7.)
	await _frame("07-trail",Vector2(86.8,84.8),7.)
	await _frame("08-south",Vector2(75.3,91.2),13.)
	quit()


func _frame(key: String, point: Vector2, zoom: float, painted: bool=true) -> void:
	camp.call("inspect",point,zoom)
	camp.call("set_painted",painted)
	if key in ["01-frame","02-north"]:
		camp.get_node("Floor").call("inspect_at",Vector2(67.5,79.3),zoom)
	elif key=="03-door":
		camp.get_node("Floor").call("inspect_at",Vector2(67.,75.8),zoom)
	elif key=="07-trail":
		camp.get_node("Floor").call("inspect_at",Vector2(87.8,83.5),zoom)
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
