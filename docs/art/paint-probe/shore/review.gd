extends SceneTree

var camp: Node3D
var out: String


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	out = OS.get_cmdline_user_args()[0].path_join("shoreview")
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
	if OS.get_cmdline_user_args().has("overview"):
		await _frame("01-plaza",Vector2(68.1,87.55),13.)
		await _frame("02-mill",Vector2(62.48,101.95),13.)
		await _frame("03-squad",Vector2(68.5,80.8),13.)
		await _frame("04-horst",Vector2(56.2,83.8),11.)
		await _frame("01-oak",Vector2(87.6,100.17),7.)
		await _frame("02-bank",Vector2(87.6,100.17),13.)
		await _frame("07-wall",Vector2(56,76.43),13.)
		await _frame("08-edge",Vector2(95.6,77.1),13.)
		await _frame("09-round",Vector2(60.8,85),13.)
		await _frame("10-beds",Vector2(63.3,79.7),7.)
		await _frame("11-wagons",Vector2(89.45,88.25),13.)
		if OS.get_cmdline_user_args().has("shadow"):
			var oak: Node3D = camp.get("ford_tree")
			for part: MeshInstance3D in oak.get_node("Suspension/Beggar").find_children("*","MeshInstance3D",true,false):
				print("Cast shadow ",part.cast_shadow)
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			await _frame("no-shadow",Vector2(87.6,100.17),7.)
		quit()
		return
	await _frame("01-wall",Vector2(56,76.43),13.)
	await _frame("02-sivy",Vector2(80.25,87.6),11.)
	await _frame("04-convoy",Vector2(89.45,88.25),13.)
	await _frame("09-east",Vector2(95.6,77.1),13.)
	if camp.has_node("Grass") and OS.get_cmdline_user_args().has("layers"):
		var grass: Node3D = camp.get_node("Grass")
		var cam := root.get_camera_3d()
		var count := 0
		for field: MultiMeshInstance3D in grass.get_children():
			if field.name=="GrassContact":
				continue
			for j: int in field.multimesh.instance_count:
				var p := field.multimesh.get_instance_transform(j).origin
				if cam.is_position_in_frustum(p):
					count += 1
		print("Grass #410 in frustum at 03 ",count," / ",grass.get("total"))
		grass.hide()
		await _frame("east-flat",Vector2(95.6,77.1),13.)
		grass.show()
		camp.get_node("Floor/Details").hide()
		await _frame("east-live",Vector2(95.6,77.1),13.)
		camp.get_node("Floor/Details").show()
	await _frame("10-cloak",Vector2(52.4,79.7),7.)
	await _frame("11-trail",Vector2(75.6,70.6),11.)
	await _frame("01-oak",Vector2(87.6,100.17),7.)
	await _frame("02-bank",Vector2(87.6,100.17),13.)
	await _frame("03-ford",Vector2(83.,103.8),11.)
	await _frame("04-behind",Vector2(84.8,98.),7.)
	if OS.get_cmdline_user_args().has("figure"):
		await _frame("12-figure",Vector2(84.61,100.42),7.)
	await _frame("05-wagons",Vector2(77.8,98.5),12.)
	await _frame("06-line",Vector2(91.2,100.3),7.)
	await _frame("07-hitch",Vector2(88.65,77.4),7.)
	await _frame("08-ditch",Vector2(100.1,98.),7.)
	quit()


func _frame(key: String, point: Vector2, zoom: float, painted: bool=true) -> void:
	camp.call("inspect",point,zoom)
	camp.call("set_painted",painted)
	if key in ["01-oak","02-bank","04-behind","12-figure","no-shadow"]:
		camp.get_node("Floor").call("inspect_at",Vector2(84.9,98.1),zoom)
	elif key=="02-mill":
		camp.get_node("Floor").call("inspect_at",Vector2(55.95,96.7),zoom)
	elif key=="03-squad":
		camp.get_node("Floor").call("inspect_at",Vector2(67.5,79.3),zoom)
	elif key in ["04-horst","09-round"]:
		camp.get_node("Floor").call("inspect_at",Vector2(56.15,82.6),zoom)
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
	elif key=="02-sivy":
		camp.get_node("Floor").call("inspect_at",Vector2(82.36,85.17),zoom)
	elif key in ["01-wall","07-wall"]:
		camp.get_node("Floor").call("inspect_at",Vector2(54.2,76.4),zoom)
	elif key in ["04-convoy","11-wagons"]:
		camp.get_node("Floor").call("inspect_at",Vector2(91.4,88.8),zoom)
	elif key in ["08-edge","09-east","east-live","east-flat"]:
		camp.get_node("Floor").call("inspect_at",Vector2(98.4,78.6),zoom)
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
