extends "res://scenes/levels/paint_probe/plaza.gd"
## В игре у росписи нет собственной камеры, модели, клавиш и цветокоррекции.
var hero: Node3D
var previous: Vector3


func bind(target: Node3D, cam: Camera3D) -> void:
	hero = target
	$Floor.camera = cam
	for path: String in ["Light", "Sun", "Floor/Camera3D"]:
		get_node(path).free()


func _ready() -> void:
	$Noah.free()
	actor = hero
	$Forest.hero = hero
	$Grass.hero = hero
	$Names.hide()
	captions.set_process(false)
	set_process_unhandled_input(false)
	for part: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		if part.layers == 1:
			figure_parts.append(part)
	_build_shelters(floor_view.camera.global_basis.z)
	_start()
	previous = actor.global_position
	_process(1.0)


func inspect(_spot: Vector2, _zoom: float) -> void:
	# Начальная точка и масштаб принадлежат игровой сцене.
	pass


func _process(delta: float) -> void:
	var pos := actor.global_position
	var motion := pos - previous
	previous = pos
	$Receiver.global_position = pos + Vector3.UP * .021
	_update_view(delta)
	set_phase(phase + delta * Wheel.SPEED)
	if motion.length_squared() > 1.0:
		_step_distance = 0.0
		return
	_step_distance += motion.length()
	if _step_distance >= .72:
		_step_distance = fmod(_step_distance, .72)
		if InkFx.can_show() and floor_view.on_ford(Vector2(pos.x, pos.z)):
			InkFx.fly(self, "water_splash", pos + Vector3.UP * .2, motion, "ford")
