extends SceneTree

var camp: Node3D
var out: String


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	out = OS.get_cmdline_user_args()[0].path_join("fordshots")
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
		camp.call("inspect",Vector2(87.6,100.17),zoom)
		camp.get_node("Floor").call("inspect_at",Vector2(84.9,98.1),zoom)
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
	await _frame("01-oak",Vector2(87.6,100.17),7.)
	await _frame("02-bank",Vector2(87.6,100.17),13.)
	await _frame("03-ford",Vector2(83.,103.8),11.)
	await _frame("04-behind",Vector2(84.8,98.),7.)
	await _frame("05-wagons",Vector2(77.8,98.5),12.)
	await _frame("06-line",Vector2(91.2,100.3),7.)
	await _frame("07-hitch",Vector2(88.65,77.4),7.)
	await _frame("08-ditch",Vector2(100.1,98.),7.)
	quit()


func _frame(key: String, point: Vector2, zoom: float, painted: bool=true) -> void:
	camp.call("inspect",point,zoom)
	camp.call("set_painted",painted)
	if key in ["01-oak","02-bank","04-behind"]:
		camp.get_node("Floor").call("inspect_at",Vector2(84.9,98.1),zoom)
	elif key=="03-ford":
		camp.get_node("Floor").call("inspect_at",Vector2(83.4,100.3),zoom)
	elif key=="05-wagons":
		camp.get_node("Floor").call("inspect_at",Vector2(76.2,100.2),zoom)
	elif key=="06-line":
		camp.get_node("Floor").call("inspect_at",Vector2(90.87,101.85),zoom)
	elif key=="07-hitch":
		camp.get_node("Floor").call("inspect_at",Vector2(88.5,76.),zoom)
	elif key=="08-ditch":
		camp.get_node("Floor").call("inspect_at",Vector2(100.65,97.6),zoom)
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
