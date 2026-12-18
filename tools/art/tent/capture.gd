extends SceneTree
## godot_console -s res://tools/art/tent/capture.gd -- <папка>
const POSES: Dictionary = {
	"front": Vector3(.29,0,2.52),
	"behind": Vector3(-2.37,0,-.46),
	"inside": Vector3(.16,0,.03),
	"door": Vector3(2.32,0,-.33)
}


func _initialize() -> void:
	call_deferred("_shoot")


func _shoot() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	root.borderless = true
	root.size = Vector2i(1920,1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var scene: Node3D = (load("res://scenes/levels/tent_test.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	scene.set_process(false)
	print("GPU ", RenderingServer.get_video_adapter_name(), " viewport ",root.size)
	for i: int in 15:
		await process_frame
	var player: AnimationPlayer = scene.get_node("Noah/Model/NoahAnim") as AnimationPlayer
	player.pause()
	# Одинаковая фаза стойки при сравнении разных запусков.
	player.seek(.35,true)
	var layer: CanvasLayer = scene.get_node("Floor/Print")
	for key: String in POSES:
		scene.call("place",POSES[key])
		for zoom: int in [7,13]:
			scene.get_node("Floor/Camera3D").size = zoom
			for ink: bool in [false,true]:
				layer.visible = ink
				for i: int in 4:
					await RenderingServer.frame_post_draw
				var img: Image = root.get_texture().get_image()
				var fname: String = "%s%d%s.png" % [key,zoom,"_print" if ink else ""]
				if img.save_png(out.path_join(fname)) != OK:
					quit(1)
					return
				print(fname)
				if key == "behind" and zoom==7 and not ink:
					await RenderingServer.frame_post_draw
					if img.get_data() != root.get_texture().get_image().get_data():
						push_error("Неподвижный кадр за торцом изменился")
						quit(1)
						return
	quit()
