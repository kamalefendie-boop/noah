extends SceneTree
## godot_console -s res://tools/art/camp/capture.gd -- <папка>
const SQUARE: Vector2 = Vector2(70.9,86.2)
const VIEWS: Dictionary = {
	"square": SQUARE,
	"squad": Vector2(72.0,76.8),
	"wagons": Vector2(94.6,92.45),
	"mill": Vector2(62.9,101.95),
	"between": Vector2(64.55,77.55)
}

var scene: Node3D
var out: String


func _initialize() -> void:
	call_deferred("_shoot")


func _shoot() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	root.borderless = true
	root.size = Vector2i(1920,1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	print("GPU ",RenderingServer.get_video_adapter_name()," viewport ",root.size)
	scene = (load("res://scenes/levels/camp_test.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	scene.set_process(false)
	var player: AnimationPlayer = scene.get_node("Noah/Model/NoahAnim")
	player.pause()
	player.seek(.35,true)
	var water: ShaderMaterial = scene.get_node("Floor/Water").material_override
	water.set_shader_parameter("frozen_time",2.75)
	var labels: Control = scene.get_node("Names/Captions")
	var paper: CanvasLayer = scene.get_node("Floor/Print")
	scene.call("overview")
	for i: int in 18:
		await process_frame
	await _pair("plan_names",paper)
	labels.hide()
	await _pair("plan",paper)
	for key: String in VIEWS:
		scene.call("inspect",VIEWS[key],7. if key=="between" else 13.)
		for tent: Node3D in scene.get("tents"):
			if tent.call("contains",scene.get_node("Noah").position):
				push_error("Ной оказался внутри палатки при съёмке "+key)
		await _pair(key,paper)
	for key: String in ["healer","sivy"]:
		var tent: Node3D = scene.get_node(key+"_tent")
		var p: Vector3 = tent.to_global(Vector3(.22,0,.45 if key=="healer" else .18))
		scene.call("inspect",Vector2(p.x,p.z),7.)
		await _pair(key,paper)
	if "quick" not in OS.get_cmdline_user_args():
		scene.call("inspect",SQUARE,13.)
		water.set_shader_parameter("frozen_time",-1.)
		player.play()
		scene.set_process(true)
		await _measure("camp",paper)
		labels.show()
		await _measure("labels",paper)
		scene.free()
		var ground: Node3D = (load("res://scenes/levels/ground_test.tscn") as PackedScene).instantiate()
		root.add_child(ground)
		root.get_node("Grade").hide()
		ground.call("inspect_at",SQUARE,13.)
		await _measure("floor",ground.get_node("Print"))
	quit()


func _pair(key: String, paper: CanvasLayer) -> void:
	for enabled: bool in [false,true]:
		paper.visible = enabled
		for i: int in 5:
			await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		var fname: String = key+("_print" if enabled else "")+".png"
		if img.save_png(out.path_join(fname)) != OK:
			quit(1)
			return
		print(fname)
	paper.hide()


func _measure(key: String, paper: CanvasLayer) -> void:
	for enabled: bool in [false,true]:
		paper.visible = enabled
		for i: int in 36:
			await process_frame
		var samples: Array[float] = []
		for run: int in 3:
			var start: int = Time.get_ticks_usec()
			for i: int in 120:
				await process_frame
			samples.append(120000000./(Time.get_ticks_usec()-start))
		samples.sort()
		print(key," print=",enabled," median FPS ",samples[1]," samples ",samples)
