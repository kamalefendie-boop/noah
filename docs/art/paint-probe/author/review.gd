extends SceneTree

var camp: Node3D
var out: String


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")
	load("res://tests/kit.gd").reset()
	out = OS.get_cmdline_user_args()[0].path_join("shots")
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920,1080)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	print("GPU ",RenderingServer.get_video_adapter_name()," viewport ",root.size)

	var path := "res://scenes/levels/combined_camp.tscn"
	if not ResourceLoader.exists(path):
		path = "res://scenes/levels/paint_probe/plaza.tscn"
	print("Scene ",path)
	camp = (load(path) as PackedScene).instantiate() as Node3D
	root.add_child(camp)
	camp.set_process(false)
	var player: AnimationPlayer = camp.get("player")
	player.pause()
	player.seek(.35,true)
	var water: ShaderMaterial = camp.get_node("Floor/Water").material_override
	water.set_shader_parameter("frozen_time",2.75)
	camp.get_node("Names").hide()
	camp.call("set_phase",.17)
	if OS.get_cmdline_user_args().has("mat"):
		await _frame("06-sivy",Vector2(86.92,85.63),Vector2(82.74,84.3),7.)
		await _frame("07-room",Vector2(83.56,86.54),Vector2(82.74,84.3),7.)
		quit()
		return
	for zoom: int in ([] if OS.get_cmdline_user_args().has('quick') else [13]):
		camp.call("inspect",Vector2(85.48,114.52),zoom)
		camp.get_node("Floor").call("inspect_at",Vector2(84.3,107.8),zoom)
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
	await _frame("01-roof",Vector2(62.48,101.95),Vector2(56.1,96.2),7.)
	await _frame("02-mill",Vector2(62.48,101.95),Vector2(55.94,96.88),13.)
	await _frame("03-square",Vector2(66.3,92.4),Vector2(61.6,92.9),13.)
	await _frame("04-horst",Vector2(60.8,85.),Vector2(54.28,81.33),7.)
	await _frame("05-hill",Vector2(60.8,85.),Vector2(54.6,81.72),13.)
	await _frame("06-sivy",Vector2(86.92,85.63),Vector2(82.74,84.3),7.)
	await _frame("07-room",Vector2(83.56,86.54),Vector2(82.74,84.3),7.)
	await _frame("08-oak",Vector2(85.48,114.52),Vector2(84.3,107.8),13.)
	if OS.get_cmdline_user_args().has("check"):
		await _frame("inside",Vector2(55.6,82.3),Vector2(55.2,82.4),7.)
		await _frame("mill-room",Vector2(54.6,97.85),Vector2(54.55,95.42),13.)
		await _frame("tree",Vector2(85.48,114.52),Vector2(81.26,113.8),7.)
		for part: MeshInstance3D in camp.get("pavilion").get_node("Standard").get_children():
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		await _frame("no_standard_shadow",Vector2(60.8,85.),Vector2(54.6,81.72),13.)
	quit()


func _frame(key: String, point: Vector2, center: Vector2, zoom: float) -> void:
	camp.call("inspect",point,zoom)
	camp.call("set_painted",true)
	camp.get_node("Floor").call("inspect_at",center,zoom)
	if camp.has_node("Forest"):
		camp.get_node("Forest").call("_process",1.)
	for i: int in 12:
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
