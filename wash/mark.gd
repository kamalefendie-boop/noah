extends Node3D
## В лагере земля рисуется в EMISSION. Там нужен ещё тонкий слой краски поверх Decal.
var impression: InkFx
var coat: ShaderMaterial
var ttl := 0.0
var age := 0.0
var ink: Color


func draw(id: String, pos: Vector3, key: String, color: Color, size: float, wet: float,
		painted: bool, frame: int = -1, life: float = 0.) -> void:
	global_position = pos
	ink = color
	ttl = life
	impression = InkFx.ground(self, id, pos, key, frame)
	if impression == null:
		queue_free()
		return
	impression._decal.size = Vector3(size, .085, size)
	impression._decal.modulate = ink
	if painted or wet > 0.:
		coat = impression.add_finish(size, ink, wet)
	if ttl <= 0.:
		set_process(false)


func _process(delta: float) -> void:
	if not is_instance_valid(impression):
		queue_free()
		return
	age += delta
	var alpha := 1. - smoothstep(ttl * .55, ttl, age)
	impression._decal.modulate = Color(ink, ink.a * alpha)
	if coat != null:
		coat.set_shader_parameter("opacity", alpha)
	if age >= ttl:
		queue_free()
