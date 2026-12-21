extends RefCounted
## Общий свет для сюжетного прохождения и отдельной проверки лагеря.
var daylight := Gradient.new()
var tint := Gradient.new()
var last_minute := -1


func _init() -> void:
	tint.add_point(.64, Color(.64, .64, .64))


func bind(scene: Node3D) -> void:
	for child: Node in scene.get_children():
		if child is WorldEnvironment:
			daylight.offsets = PackedFloat32Array([0., .22, .32, .46, .67, .8, .89, 1.])
			daylight.colors = PackedColorArray([Color("919fbe"), Color("a6abcb"), Color("f6eadf"),
					Color.WHITE, Color.WHITE, Color("ffcfab"), Color("919fbe"), Color("919fbe")])
			var correction := GradientTexture1D.new()
			correction.gradient = tint
			child.environment.adjustment_color_correction = correction
			child.environment.adjustment_enabled = true
			child.environment.ambient_light_color = Color(1, .94, .86)
			child.environment.ambient_light_energy = .59
		if child is DirectionalLight3D:
			child.look_at(Vector3(1., -1.25, -.11), Vector3.UP)
			child.light_energy = 2.1
			child.light_cull_mask = 1
			child.shadow_bias = .02
			child.shadow_normal_bias = .4
			child.directional_shadow_max_distance = 68.


func update() -> void:
	var minute := floori(float(WorldState.step % Clock.STEPS_PER_DAY) / Clock.STEPS_PER_MINUTE)
	if minute == last_minute:
		return
	last_minute = minute
	# Холодные тени сохраняют прежнюю кривую. У ярких углей остаётся
	# запас яркости, иначе даже белое пламя ограничено цветом ночи.
	var shade := daylight.sample(minute / 1440.0)
	var night := 1. - smoothstep(.57, .94, shade.r)
	tint.set_color(1, Color(shade.r*.64, shade.g*.64, shade.b*.64))
	tint.set_color(2, shade.lerp(Color("e5dec6"), night))
