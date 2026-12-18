extends SceneTree
## Снимки и контроль краёв. Путь вывода передаётся после --.

var scene: Node3D
var out: String


func _initialize() -> void:
	call_deferred("_shoot")


func _shoot() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	scene = (load("res://scenes/levels/ground_test.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	root.borderless = true
	root.size = Vector2i(1920,1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	print("GPU ", RenderingServer.get_video_adapter_name(), " viewport ", root.size)
	for i: int in 45:
		await process_frame
	var targets: Dictionary = {"ford":Vector2(84,106), "edge":Vector2(72,66)}
	var water: ShaderMaterial = scene.get_node("Water").material_override
	water.set_shader_parameter("frozen_time", 2.75)
	for key: String in targets:
		for zoom: int in [7,13]:
			await _pair(key + str(zoom), targets[key], zoom)
	water.set_shader_parameter("frozen_time", -1.0)
	for enabled: bool in [false, true]:
		scene.get_node("Print").visible = enabled
		for key: String in targets:
			scene.call("inspect_at",targets[key],13.0)
			for i: int in 12:
				await process_frame
			var start: int = Time.get_ticks_usec()
			for i: int in 90:
				await process_frame
			print(key, " print=", enabled, " fps ", 90000000.0/(Time.get_ticks_usec()-start))
	quit()


func _pair(label: String, pos: Vector2, zoom: int) -> void:
	var layer: CanvasLayer = scene.get_node("Print")
	layer.visible = false
	await _capture(label, pos, zoom)
	layer.visible = true
	await _capture(label + "_print", pos, zoom)
	layer.visible = false


func _capture(label: String, pos: Vector2, zoom: int) -> void:
	scene.call("inspect_at",pos,float(zoom))
	for i: int in 3:
		await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image.save_png(out.path_join(label+".png")) != OK:
		quit(1)
