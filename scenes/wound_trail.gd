extends Node3D
## Узел следует за раной. Отделившиеся капли и следы уже в координатах мира.
const EDGE: Color = Color("291514")
const WET: Color = Color("501b19")
const FRESH: Color = Color("742923")
const MAX_STAINS: int = 16
var _mesh: ImmediateMesh
var _ink: StandardMaterial3D
var _age: float = 0.0
var _next: float = 0.12
var _serial: int = 0
var _drops: Array[Vector4] = []
var _spots: Array[Vector4] = []
var _radii: Array[float] = []
var _rest: float = 0.0
var _actor: Node3D
var _limit: float
var _interval: float
var _after_fall: float
var _scale: float


static func profile(weapon: String) -> String:
	match weapon:
		"sword", "falchion", "axe", "heavy_axe": return "cut"
		"hammer", "warhammer", "mace", "blunt": return "blunt"
		"bow", "shortbow", "arrow", "spear": return "pierce"
		_: return "knife"


func bind(actor: Node3D, socket: Node3D, at: Vector3, weapon: String) -> void:
	var settings: Dictionary = InkFx.data()["wound_trails"][profile(weapon)]
	_limit = settings.radius_m
	_interval = settings.drop_s
	_after_fall = settings.after_fall_s
	_scale = clampf(sqrt(_limit / 0.19), 0.6, 1.0)
	_actor = actor
	socket.add_child(self)
	global_position = at
	if not InkFx.can_show():
		set_process(false)
		return
	var paint: MeshInstance3D = MeshInstance3D.new()
	_mesh = ImmediateMesh.new()
	paint.mesh = _mesh
	paint.top_level = true
	paint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(paint)
	paint.global_transform = Transform3D.IDENTITY
	_ink = StandardMaterial3D.new()
	_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ink.vertex_color_use_as_albedo = true
	_ink.vertex_color_is_srgb = true
	_ink.cull_mode = BaseMaterial3D.CULL_DISABLED


func _land(at: Vector3) -> void:
	for i: int in _spots.size():
		var old: Vector4 = _spots[i]
		if Vector2(old.x - at.x, old.z - at.z).length() < 0.115:
			_spots[i].w = minf(_limit, old.w + _limit * 0.16)
			return
	if _spots.size() == MAX_STAINS:
		_spots.pop_front()
		_radii.pop_front()
	_spots.append(Vector4(at.x, 0.012, at.z, _limit * 0.23))
	_radii.append(0.004)


func advance(delta: float) -> void:
	_age += delta
	if _actor.get_meta("fallen", false):
		_rest += delta
	if _age >= _next and _rest < _after_fall:
		var at: Vector3 = global_position
		_drops.append(Vector4(at.x, at.y, at.z, 0.0))
		_serial += 1
		_next = _age + _interval * (1.0 + smoothstep(1.0, 3.0, _age)) + 0.04 * sin(_serial * 2.1)
	for i: int in range(_drops.size() - 1, -1, -1):
		_drops[i].w += delta
		var drop: Vector4 = _drops[i]
		var p: Vector3 = _fall(drop)
		if p.y <= 0.012:
			_land(p)
			_drops.remove_at(i)
	for i: int in _radii.size():
		_radii[i] = move_toward(_radii[i], _spots[i].w, delta * 0.15)


func _fall(drop: Vector4) -> Vector3:
	return Vector3(drop.x, drop.y - 4.9 * drop.w * drop.w, drop.z)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or delta <= 0.0:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	advance(delta)
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _ink)
	var right: Vector3 = cam.global_basis.x
	var up: Vector3 = cam.global_basis.y
	var radius: float = _scale * lerpf(0.006, 0.045, smoothstep(0.0, 0.38, _age))
	_disc(global_position, right * radius, up * radius * 1.24, WET, EDGE)
	for drop: Vector4 in _drops:
		_disc(_fall(drop), right * 0.014 * _scale, up * minf(0.047, 0.018 + drop.w * 0.10) * _scale, FRESH, WET)
	for i: int in _spots.size():
		var spot: Vector4 = _spots[i]
		var r: float = _radii[i] * .83
		var center: Vector3 = Vector3(spot.x, spot.y, spot.z)
		var along: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, i + spot.z * 0.73)
		var across: Vector3 = along.cross(Vector3.UP)
		var stain := WET.lerp(EDGE, .54*smoothstep(.04,.18,r))
		_disc(center, along * r, across * r * 0.66, stain, EDGE, spot.x+spot.z+i)
		_disc(center + across*r*.38 - along*r*.57, along*r*.53, across*r*.24, stain, EDGE, spot.z)
		_disc(center + along*r*.73 - across*r*.13, along*r*.61, across*r*.32, stain, EDGE, spot.x)
		_disc(center - across*r*.52 + along*r*.19, along*r*.15, across*r*.44, stain, EDGE, spot.z)
		_disc(center + across * r * 0.81 + along * r * 0.31, along * r * 0.21, across * r * 0.15, WET, EDGE)
		_disc(center - along * r * 1.12, along * r * 0.09, across * r * 0.07, WET, EDGE)
		_disc(center + along * r * 0.65 - across * r * 0.78, along * r * 0.06, across * r * 0.07, WET, EDGE)
	if _rest > _after_fall + 1.25 and _drops.is_empty():
		set_process(false)
	_mesh.surface_end()


func _disc(at: Vector3, x: Vector3, y: Vector3, middle: Color, rim: Color, phase: float = 0.) -> void:
	var last: Vector3 = at + x
	for i: int in range(1, 15):
		var a: float = TAU * float(i) / 14.0
		var ink: float = 1.0 + 0.12 * sin(a * 5.0)
		if phase != 0.:
			ink += .19*sin(phase+3.*a) + .13*cos(phase*1.7+6.*a)
			if i == 14: ink = 1.
		var p: Vector3 = at + (x * cos(a) + y * sin(a)) * ink
		_mesh.surface_set_color(middle)
		_mesh.surface_add_vertex(at)
		_mesh.surface_set_color(rim)
		_mesh.surface_add_vertex(last)
		_mesh.surface_add_vertex(p)
		last = p
