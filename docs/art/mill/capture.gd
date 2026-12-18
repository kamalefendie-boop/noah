extends SceneTree
## Запуск из корня игры с -s res://docs/art/mill/capture.gd -- <папка>
const VIEWS: Dictionary = {
	"outside":Vector2(62.48,101.95),
	"inside":Vector2(59.42,100.58),
	"tent":Vector2(49.03,89.22),
	"healer":Vector2(48.45,91.72),
	"kitchen":Vector2(63.44,98.49),
	"stock":Vector2(50.42,97.71),
	"square":Vector2(67.38,96.2),
	"north":Vector2(56.47,90.92)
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
			if "detail" in OS.get_cmdline_user_args() and key not in ["healer","tent"]:
				continue
			scene.call("inspect",VIEWS[key],float(zoom))
			# Вид с площади. Для этого ракурса камера повёрнута к юго-западу.
			var camera: Camera3D = scene.get_node("Floor/Camera3D")
			if key == "north":
				camera.rotation_degrees = Vector3(-50,135,0)
				scene.call("_update_view",1.)
			var framing: Dictionary = {
				"north": Vector2(55.8,95.78) if zoom==13 else Vector2(55.5,92.9),
				"outside": Vector2(55.95,96.7) if zoom==13 else Vector2(59.,100.85),
				"inside": Vector2(54.7,97.5) if zoom==13 else Vector2(58.1,99.),
				"stock": Vector2(51.,95.2)
			}
			if framing.has(key):
				scene.get_node("Floor").call("inspect_at",framing[key],zoom)
			print(key," ",scene.get("mill").state," ",scene.get("kitchen").state)
			await _pair(key+str(zoom),paper)
			if key == "healer":
				# Контроль при той же камере, снаружи без экранного среза.
				var mill: Node3D = scene.get("mill")
				mill.call("follow",scene.get_node("Noah").position,Vector3.UP,1.)
				await _pair("whole"+str(zoom),paper)
				scene.call("_update_view",1.)
	if "quick" not in OS.get_cmdline_user_args():
		var cam: Camera3D = scene.get_node("Floor/Camera3D")
		scene.call("inspect",VIEWS.outside,13.)
		scene.get_node("Floor").call("inspect_at",Vector2(55.5,96.),13.)
		cam.size = 18.
		await _pair("building",paper)
		scene.call("inspect",VIEWS.inside,7.)
		# Дополнительный вид от прохода. Обычная игровая камера при этом не меняется.
		cam.rotation_degrees = Vector3(-14,117,0)
		cam.size = 3.65
		cam.position = Vector3(58.24,1.55,99.9)+cam.basis.z*3.46
		await _pair("drive",paper)
		if "detail" in OS.get_cmdline_user_args():
			quit()
			return
		scene.call("inspect",Vector2(68.,88.),13.)
		scene.call("overview")
		await _pair("overview",paper)
		for zoom: int in [7,13]:
			await _map(zoom,paper)
		water.set_shader_parameter("frozen_time",-1.)
		player.play()
		scene.set_process(true)
		for key: String in ["outside","inside","baseline"]:
			scene.call("inspect",Vector2(70.9,86.2) if key=="baseline" else VIEWS[key],13.)
			if key == "outside":
				scene.get_node("Floor").call("inspect_at",Vector2(55.95,96.7),13.)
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
