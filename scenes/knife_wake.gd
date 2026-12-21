extends MeshInstance3D
## Штрих за рукоятью летящего ножа и вспышка в точке контакта острия.
const INK: Color = Color("27180f")
const OCHRE: Color = Color("d18a42")
const PAPER: Color = Color("fff1ba")
const LIGHT: Color = Color("fffcec")
const SAMPLES: int = 18
var _lines: ImmediateMesh = ImmediateMesh.new()
var _paint: StandardMaterial3D = StandardMaterial3D.new()
var _from: Vector3
var _velocity: Vector3
var _tip: Vector3
var _flight: float
var _life: float
var _hit: bool


func _init() -> void:
	mesh = _lines
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_paint.vertex_color_use_as_albedo = true
	hide()


func launch(origin: Transform3D, handle: Vector3, velocity: Vector3, target: Vector3, flight: float, hit: bool, life: float) -> void:
	global_transform = origin
	_from = handle
	_velocity = velocity
	_tip = target
	_flight = flight
	_life = minf(life, flight * 0.78)
	_hit = hit


func clear() -> void:
	if _lines.get_surface_count() > 0:
		_lines.clear_surfaces()
	hide()


func _point(t: float) -> Vector3:
	return _from + _velocity * t


func _vertex(pos: Vector3, tint: Color, pulse: float) -> void:
	_lines.surface_set_color(Color(tint, pulse))
	_lines.surface_add_vertex(pos)


func _stroke(a: Vector3, b: Vector3, normal: Vector3, width: float, tint: Color, opacity: float) -> void:
	var shoulder: Vector3 = a.lerp(b, 0.27)
	var wing: Vector3 = normal.cross(b - a).normalized() * width
	_vertex(a, tint, opacity)
	_vertex(shoulder - wing, tint, opacity)
	_vertex(shoulder + wing, tint, opacity)
	_vertex(shoulder - wing, tint, opacity)
	_vertex(shoulder + wing, tint, opacity)
	_vertex(b, tint, 0.0)


## Все точки вычисляются заново по времени клипа. При паузе, пропуске или
## повторе кадра штрих не дёргается и не тянется за рукой после попадания.
func sample(seconds: float) -> void:
	clear()
	var after: float = seconds - _flight
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or seconds < 0.006 or after >= maxf(_life, 0.16):
		return
	var eye: Vector3 = global_basis.inverse() * camera.global_basis.z
	var end: float = minf(_flight, seconds - 0.010) # оставляем зазор до рукояти
	if end <= 0.0:
		return
	var start: float = maxf(0.0, seconds - _life)
	var power: float = smoothstep(0.0, 0.035, seconds) * (1.0 - smoothstep(0.0, _life, after))
	if start < end:
		_ribbon(start, end, eye, power * 0.78)
	if _hit and after >= 0.0 and after < 0.16:
		_contact(after, eye)
	visible = _lines.get_surface_count() > 0


func _ribbon(start: float, end: float, eye: Vector3, power: float) -> void:
	var last: Vector3
	var edge: Vector3
	var previous: float = 0.0
	var side: Vector3 = eye.cross(_velocity).normalized()
	_lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _paint)
	for i: int in SAMPLES + 1:
		var u: float = float(i) / float(SAMPLES)
		var t: float = lerpf(start, end, u)
		var p: Vector3 = _point(t)
		var width: float = (0.001 + 0.013 * pow(u, 0.78)) * (1.0 - smoothstep(0.74, 1.0, u))
		var rim: Vector3 = side * width
		var opacity: float = power * smoothstep(0.0, 0.66, u) * (1.0 - smoothstep(0.89, 1.0, u))
		if i > 0:
			# Тёмная кромка под золотой, светлая сердцевина.
			_band(last, p, edge, rim, -1.65, -0.5, INK, previous * 0.83, opacity * 0.83)
			_band(last, p, edge, rim, -0.5, 0.15, OCHRE, previous, opacity)
			_band(last, p, edge, rim, 0.15, 1.0, LIGHT, previous, opacity)
		last = p
		edge = rim
		previous = opacity
	_lines.surface_end()


func _band(a: Vector3, b: Vector3, left: Vector3, right: Vector3, lo: float, hi: float, tint: Color, first: float, last: float) -> void:
	_vertex(a + left * lo, tint, first)
	_vertex(a + left * hi, tint, first)
	_vertex(b + right * lo, tint, last)
	_vertex(b + right * lo, tint, last)
	_vertex(a + left * hi, tint, first)
	_vertex(b + right * hi, tint, last)


## Выброс коротких щепок по направлению удара, с затуханием за десять кадров.
func _contact(after: float, eye: Vector3) -> void:
	var u: float = after / 0.16
	var strength: float = (1.0 - u) * (1.0 - u)
	var direction: Vector3 = _velocity.slide(eye).normalized()
	var at: Vector3 = _tip + eye * 0.19
	_lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _paint)
	for i: int in 8:
		var ray: Vector3 = direction.rotated(eye, [-1.40, -0.86, -0.32, 0.23, 0.75, 1.58, 2.64, 3.64][i])
		var length: float = [0.27, 0.46, 0.36, 0.52, 0.31, 0.28, 0.21, 0.17][i]
		var a: Vector3 = at + ray * length * (0.03 + 0.77 * u)
		var b: Vector3 = at + ray * length * (0.55 + 0.56 * u)
		_stroke(a, b, eye, 0.027 * (1.0 - u), INK, strength)
		_stroke(a, b, eye, 0.014 * (1.0 - u), PAPER if i % 3 else LIGHT, strength)
	_lines.surface_end()
