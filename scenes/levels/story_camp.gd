extends RefCounted
## Общая постановка света для сюжетной сцены и игрового полигона.
const Cycle = preload("res://scenes/levels/sky_cycle.gd")
var daylight := Cycle.ramp(Cycle.PAPER)
var beam := Cycle.ramp(Cycle.BEAM)
var sky := Cycle.ramp(Cycle.SKY)
var tint := Gradient.new()
var sun: DirectionalLight3D
var environment: Environment
var last_step := -1


func _init() -> void:
	tint.add_point(.21, Color(.21, .21, .21))
	tint.add_point(.64, Color(.64, .64, .64))


func bind(scene: Node3D) -> void:
	last_step = -1
	for child: Node in scene.get_children():
		if child is WorldEnvironment:
			environment = child.environment
			var correction := GradientTexture1D.new()
			correction.gradient = tint
			environment.adjustment_color_correction = correction
			environment.adjustment_enabled = true
		if child is DirectionalLight3D:
			sun = child
			sun.light_cull_mask = 1
			sun.shadow_bias = .02
			sun.shadow_normal_bias = .4
			sun.directional_shadow_max_distance = 48.


func update() -> void:
	if last_step == WorldState.step:
		return
	last_step = WorldState.step
	var hour := Cycle.hour_at(last_step)
	var t := hour/24.
	if is_instance_valid(sun):
		sun.basis = Basis.looking_at(-Cycle.direction(hour),Vector3.UP)
		sun.light_color = beam.sample(t)
		sun.light_energy = Cycle.between(Cycle.POWER,hour)
		sun.shadow_opacity = Cycle.between(Cycle.SHADE,hour)
	if environment != null:
		environment.ambient_light_color = sky.sample(t)
		environment.ambient_light_energy = Cycle.between(Cycle.FILL,hour)
	# Верхние значения шкалы оставляем бликам металла и огню.
	var night := Cycle.dusk(last_step)
	# Тон бумаги объединяет фигуры и фон только в переходном свете.
	var shade := daylight.sample(t).lerp(Color("eddfc4"), .34*night*(1.-night))
	# Небо подсвечивает тёмную сторону фигур. В полдень шкала линейная.
	var grazing := 1. - smoothstep(.3,.86,Cycle.direction(hour).y)
	var reflected := grazing * (1.-night)
	var low := Vector3(shade.r,shade.g,shade.b)*.21 + Vector3(.012,.036,.059)*reflected
	tint.set_color(1, Color(low.x,low.y,low.z))
	tint.set_color(2, Color(shade.r*.64, shade.g*.64, shade.b*.64))
	tint.set_color(3, shade.lerp(Color("e5dec6"), night))
