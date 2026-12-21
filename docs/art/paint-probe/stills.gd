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
	camp = (load("res://scenes/levels/paint_probe/east.tscn") as PackedScene).instantiate() as Node3D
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
		camp.call("inspect",Vector2(95.1,89.3),zoom)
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
	await _compare("size7",Vector2(96.42,97.93),7.)
	await _compare("size11",Vector2(95.1,89.3),11.)
	await _compare("size13",Vector2(94.7,86.4),13.)
	await _compare("inside",Vector2(88.2,82.7),7.)
	await _compare("behind",Vector2(96.86,96.4),7.)
	await _compare("bank",Vector2(94.7,101.85),9.)
	await _compare("olive",Vector2(91.2,97.9),7.)
	# Стык x=3521, y=2816. Показываем его без мешей поверх земли.
	camp.call("inspect",Vector2(95.654,93.777),7.)
	camp.get_node("Noah").hide()
	var objects: Dictionary = camp.get("objects")
	for key: String in ["squad_tent_6","drivers_tent","convoy_tent_1","convoy_tent_2","cart_1","cart_2","cart_3","cheval_1","cheval_2"]:
		objects[key].hide()
	camp.get_node("Receiver").hide()
	await _save("seam")
	quit()


func _compare(key: String, point: Vector2, zoom: float) -> void:
	camp.call("inspect",point,zoom)
	var pair: Image = Image.create_empty(3840,1080,false,Image.FORMAT_RGB8)
	for enabled: bool in [false,true]:
		camp.call("set_painted",enabled)
		var view: Image = await _save(key+("-ink" if enabled else "-3d"))
		pair.blit_rect(view,Rect2i(0,0,1920,1080),Vector2i(1920*int(enabled),0))
	pair.save_jpg(out.path_join(key+".jpg"),.97)


func _save(key: String) -> Image:
	for i: int in 5:
		await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if img.save_png(out.path_join(key+".png"))!=OK:
		quit(1)
	return img
