extends Node3D
## В лагере земля рисуется в EMISSION. Там нужен ещё тонкий слой краски поверх Decal.
var impression: InkFx
var coat: ShaderMaterial
var ttl := 0.0
var age := 0.0
var ink: Color
var spread_seconds := 0.0
const WAKE_TIME := .66
var left := Vector4.ZERO
var right := Vector4.ZERO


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


## Оставляем последний силуэт для маски DeathShow. Сам цвет наносит только
## плоскость на земле, чтобы проекция декали не окрашивала лежащее тело.
func spread(seconds: float, land: ShaderMaterial, outline: int) -> void:
	impression.set_process(false)
	var stamp: Texture2D = impression._ground_frames.back()
	impression._decal.texture_albedo = stamp
	impression._decal.visible = false
	coat.shader = preload("res://wash/blood.gdshader")
	coat.set_shader_parameter("stamp", stamp)
	coat.set_shader_parameter("outline", outline)
	if land != null:
		for param: String in ["weights0", "weights1", "extent", "margin"]:
			coat.set_shader_parameter(param, land.get_shader_parameter(param))
	spread_seconds = seconds
	set_process(true)


## Два последних шага на разливе. Волна остаётся там, где стояла подошва.
func stir(at: Vector3, side: int, power: float) -> void:
	var wave:=Vector4(at.x,at.z,0.,power)
	if side==0: left=wave
	else: right=wave
	set_process(true)


func _advance(wave: Vector4, delta: float, param: StringName) -> Vector4:
	if wave.w<=0.: return wave
	wave.z+=delta/WAKE_TIME
	if wave.z>=1.: wave=Vector4.ZERO
	coat.set_shader_parameter(param,wave)
	return wave


func _process(delta: float) -> void:
	if not is_instance_valid(impression):
		queue_free()
		return
	if left.w>0. or right.w>0.:
		left=_advance(left,delta,&"wake_left")
		right=_advance(right,delta,&"wake_right")
		if left.w==0. and right.w==0.: set_process(false)
		return
	age += delta
	if spread_seconds > 0.:
		coat.set_shader_parameter("progress", minf(age / spread_seconds, 1.))
		if age >= spread_seconds:
			set_process(false)
		return
	var alpha := 1. - smoothstep(ttl * .55, ttl, age)
	impression._decal.modulate = Color(ink, ink.a * alpha)
	if coat != null:
		coat.set_shader_parameter("opacity", alpha)
	if age >= ttl:
		queue_free()
