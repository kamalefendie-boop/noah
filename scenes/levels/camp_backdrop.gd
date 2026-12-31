extends "res://scenes/levels/paint_probe/plaza.gd"
## В игре у росписи нет собственной камеры, модели, клавиш и цветокоррекции.
var hero: Node3D
var previous: Vector3
const MapAir = preload("res://scenes/levels/map_air.gd")
const SkyCycle = preload("res://scenes/levels/sky_cycle.gd")
var _night_fire := -1.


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
	for id: String in ["big_fire", "small_fire"]:
		var hearth: Node3D = objects[id]
		hearth.add_to_group(FireSound.GROUP)
		if InkFx.can_show():
			get_parent().wash.hearth(self, hearth.global_position, id)
			var glow := OmniLight3D.new()
			glow.light_color = Color("ffac60")
			glow.omni_range = 4.5 if id == "big_fire" else 2.8
			glow.light_energy = 2.2
			glow.light_cull_mask = 1
			glow.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
			glow.shadow_bias = .055
			glow.shadow_normal_bias = .65
			hearth.add_child(glow)
			glow.global_position = hearth.global_position + Vector3.UP * .85
	if DisplayServer.get_name() != "headless":
		var air := MapAir.new()
		air.prepare($Forest,fill,objects)
		add_child(air)
	previous = actor.global_position
	_process(1.0)


func inspect(_spot: Vector2, _zoom: float) -> void:
	# Начальная точка и масштаб принадлежат игровой сцене.
	pass


func _process(delta: float) -> void:
	var dark := SkyCycle.dusk(WorldState.step)
	if dark != _night_fire:
		_night_fire = dark
		pavilion.lamp.light_energy = .52*dark
		for layer: ShaderMaterial in horst_ink.ink.values():
			layer.set_shader_parameter("dusk",dark)
		for layer: ShaderMaterial in wagon_ink.wagons.values():
			layer.set_shader_parameter("dusk",dark)
		ground_plate.material_override.set_shader_parameter("hearth_light", dark)
		for material: ShaderMaterial in ink.values():
			material.set_shader_parameter("hearth_light", dark)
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
