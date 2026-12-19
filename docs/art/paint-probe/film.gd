extends SceneTree
## Запись в фиксированном шаге. Движение, видимость, зум и срез — из игровой пробы.
const FPS: int = 30
const DT: float = 1./FPS
const SPEED: float = 1.65
const START: Vector2 = Vector2(86.77,88.02)
const IN_TENT: Vector2 = Vector2(88.08,83.14)
var camp: Node3D
var actor: Node3D
var cam: Camera3D
var player: AnimationPlayer
var water: ShaderMaterial
var out: String
var frame: int = 0
var turning: bool = false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	out = OS.get_cmdline_user_args()[0].path_join("frames")
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920,1080)
	camp = (load("res://scenes/levels/paint_probe/east.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(camp)
	camp.set_process(false)
	camp.get_node("Names").hide()
	actor = camp.get_node("Noah")
	cam = camp.get_node("Floor/Camera3D")
	player = camp.get("player")
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	water = camp.get_node("Floor/Water").material_override
	camp.call("inspect",START,11.)
	actor.rotation.y = atan2(IN_TENT.x-START.x,IN_TENT.y-START.y)
	for i: int in 15:
		await RenderingServer.frame_post_draw
	await _wait(.5)
	await _walk([START,IN_TENT])
	turning = true
	await _wait(1.75)
	turning = false
	await _walk([IN_TENT,Vector2(87.6,84.88),Vector2(87.37,85.96),
		Vector2(88.34,86.48),Vector2(91.2,85.73),Vector2(94.45,84.57),
		Vector2(95.63,83.59),Vector2(95.82,84.75),Vector2(95.29,87.48),
		Vector2(95.63,90.46),Vector2(95.62,93.68),Vector2(96.52,95.03),Vector2(96.86,96.4)])
	await _wait(.67)
	await _walk([Vector2(96.86,96.4),Vector2(96.47,97.94),Vector2(95.34,99.75),Vector2(94.76,101.68)])
	await _wait(1.3)
	print("Кадры ",frame," секунд ",frame*DT)
	quit()


func _walk(points: Array[Vector2]) -> void:
	var curve: Curve2D = Curve2D.new()
	curve.bake_interval = .028
	for i: int in points.size():
		var before: Vector2 = points[maxi(0,i-1)]
		var after: Vector2 = points[mini(i+1,points.size()-1)]
		var tangent: Vector2 = before.direction_to(after)
		curve.add_point(points[i],-tangent*points[i].distance_to(before)*.27,tangent*points[i].distance_to(after)*.27)
	var length_m: float = curve.get_baked_length()
	for i: int in ceili(length_m/(SPEED*DT)):
		var dest: Vector2 = curve.sample_baked(minf((i+1)*DT*SPEED,length_m),true)
		var here: Vector2 = Vector2(actor.position.x,actor.position.z)
		await _frame(here.direction_to(dest).rotated(PI/4.))


func _wait(seconds: float) -> void:
	for i: int in roundi(seconds*FPS):
		if turning:
			actor.rotation.y = atan2(IN_TENT.x-START.x,IN_TENT.y-START.y)+PI*smoothstep(.85,1.70,i*DT)
		await _frame(Vector2.ZERO)


func _frame(move: Vector2) -> void:
	var t: float = frame*DT
	cam.size = 11.-4.*smoothstep(.15,3.55,t)+6.*smoothstep(5.45,10.45,t) \
		-6.*smoothstep(14.5,19.25,t)+4.*smoothstep(21.75,25.45,t)
	camp.call("_step",move,DT)
	player.advance(DT)
	water.set_shader_parameter("frozen_time",t)
	await RenderingServer.frame_post_draw
	if frame%60==0:
		print(frame," ",actor.position," ",cam.size)
	var img: Image = root.get_texture().get_image()
	if img.save_jpg(out.path_join("%04d.jpg" % frame),.96)!=OK:
		quit(1)
	frame+=1
