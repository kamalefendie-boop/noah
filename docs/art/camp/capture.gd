extends SceneTree
## Запуск из корня игры с -s res://docs/art/camp/capture.gd -- <папка>
const VIEWS: Dictionary = {
	"olive":Vector2(89.8,98.54),
	"covered":Vector2(73.2,98.63),
	"barrels":Vector2(96.4,98.02),
	"small":Vector2(73.,83.9),
	"square":Vector2(68.1,87.55),
	"rack":Vector2(63.9,89.1),
	"captain":Vector2(56.15,83.15),
	"canvas":Vector2(59.6,84.1),
	"east":Vector2(95.1,89.3),
	"behind":Vector2(96.86,96.4),
	"repair":Vector2(81.3,99.3),
	"stockade":Vector2(59.6,74.9),
	"trail":Vector2(69.3,72.3),
	"stumps":Vector2(78.,70.3),
	"rail":Vector2(89.,77.4),
	"wash":Vector2(91.6,100.77),
	"ditch":Vector2(100.3,100.2)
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
	scene = (load("res://scenes/levels/camp_test.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	scene.set_process(false)
	var player: AnimationPlayer = scene.get_node("Noah/Model/NoahAnim")
	player.pause()
	player.seek(.35,true)
	var water: ShaderMaterial = scene.get_node("Floor/Water").material_override
	water.set_shader_parameter("frozen_time",2.75)
	var labels: Control = scene.get_node("Names/Captions")
	var paper: CanvasLayer = scene.get_node("Floor/Print")
	labels.hide()
	scene.call("set_phase",.17)
	for i: int in 15:
		await process_frame
	for zoom: int in [13,7]:
		for key: String in VIEWS:
			scene.call("inspect",VIEWS[key],float(zoom))
			var framing: Dictionary = {
				"olive":Vector2(89.6,95.),"covered":Vector2(72.1,100.),
				"barrels":Vector2(97.9,96.),"small":Vector2(71.,83.),
				"square":Vector2(67.84,86.56),"rack":Vector2(62.65,88.46),
				"captain":Vector2(55.,82.),"canvas":Vector2(54.3,81.5),
				"east":Vector2(96.8,90.34),"repair":Vector2(79.65,100.9),
				"stockade":Vector2(59.17,73.49),"trail":Vector2(69.54,70.4),
				"wash":Vector2(90.47,101.2),"ditch":Vector2(101.5,98.7)
			}
			if framing.has(key):
				scene.get_node("Floor").call("inspect_at",framing[key],zoom)
			await _pair(key+str(zoom),paper)
	scene.call("inspect",Vector2(68.,88.),13.)
	scene.call("overview")
	scene.call("_update_view",1.)
	await _pair("overview",paper)
	for zoom: int in [7,13,18]:
		await _map(zoom,paper)
	water.set_shader_parameter("frozen_time",-1.)
	player.play()
	scene.set_process(true)
	for key: String in ["square","east"]:
		scene.call("inspect",Vector2(70.9,86.2) if key=="square" else VIEWS[key],13.)
		await _measure(key,paper)
	quit()


func _map(zoom: int,paper: CanvasLayer) -> void:
	# Высота 49 м не помещается в один кадр. Мозаика с сохранением масштаба камеры.
	var cam: Camera3D = scene.get_node("Floor/Camera3D")
	cam.size = zoom
	var cols: int = ceili(68./(zoom*16./9.))
	var rows: int = ceili(49./zoom)
	for enabled: bool in [false,true]:
		paper.visible = enabled
		var map: Image = Image.create_empty(cols*960,rows*540,false,Image.FORMAT_RGB8)
		for y: int in rows:
			for x: int in cols:
				cam.position = Vector3(75.+(x+.5-cols*.5)*zoom*16./9.,55.,87.+(y+.5-rows*.5)*zoom)
				for i: int in 3:
					await RenderingServer.frame_post_draw
				var img: Image = root.get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				img.resize(960,540,Image.INTERPOLATE_LANCZOS)
				map.blit_rect(img,Rect2i(0,0,960,540),Vector2i(x*960,y*540))
		map.save_png(out.path_join("map%d%s.png" % [zoom,"_print" if enabled else ""]))
	paper.hide()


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
