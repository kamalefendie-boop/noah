extends Node3D
## Проба «гибрид»: рисованная земля + 3D-палатка с перерисовкой с камеры. Только вид, логика мира не трогается.
## Рисунки: art/proto/tent_a.png (снаружи) и tent_b.png (крыша снята); пока там заглушка-фильтр.
## ЛКМ — идти, P — рисунок / серые формы, O — контур и бумага, N — день / ночь, колесо — приближение.

const PAINT_A: String = "res://art/proto/tent_a.png"
const PAINT_B: String = "res://art/proto/tent_b.png"
const IDS_A: String = "res://art/proto/tent_ids_a.png"
const GROUPS: Dictionary = {"ground": 0, "static": 0, "tent": 1, "erase": 2, "inside": 3}
const SPEED: float = 3.2
const CUT_TIME: float = 0.6
const DAY: Color = Color(1.0, 1.0, 1.0)
const NIGHT: Color = Color(0.46, 0.5, 0.68)

var _materials: Array[ShaderMaterial] = []
var _camera: Camera3D
var _post: ShaderMaterial
var _sun: DirectionalLight3D
var _noah: MeshInstance3D
var _grid: AStarGrid2D
var _path: Array[Vector2i] = []
var _cell: Vector2i = Vector2i(12, 15)
var _cut: float = 0.0
var _zoom: float = 8.5
var _painted: bool = true
var _night: bool = false
var _info: Label


func _ready() -> void:
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.2, 0.18, 0.15)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.0, 0.0, 0.0)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	add_child(env)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-55.0, -30.0, 0.0)
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.5
	_sun.directional_shadow_max_distance = 60.0
	add_child(_sun)
	_build_parts()
	_build_noah()
	_build_camera()
	_build_grid()
	_build_info()
	_apply_look()


func _build_parts() -> void:
	var shader: Shader = load("res://shaders/paint_projected.gdshader")
	var have_paint: bool = ResourceLoader.exists(PAINT_A) and ResourceLoader.exists(PAINT_B) and ResourceLoader.exists(IDS_A)
	_painted = have_paint
	var shadow_mat: StandardMaterial3D = StandardMaterial3D.new()
	for p: Dictionary in TentLayout.parts():
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = p["mesh"]
		mi.transform = p["xform"]
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = shader
		if have_paint:
			mat.set_shader_parameter("paint_a", load(PAINT_A))
			mat.set_shader_parameter("paint_b", load(PAINT_B))
			mat.set_shader_parameter("ids_a", load(IDS_A))
		mat.set_shader_parameter("paint_vp", TentLayout.bake_view_projection())
		mat.set_shader_parameter("paint_px", Vector2(TentLayout.BAKE_W, TentLayout.BAKE_H))
		mat.set_shader_parameter("part_id", float(p["id"]))
		mat.set_shader_parameter("group", int(GROUPS[p["group"]]))
		mat.set_shader_parameter("flat_color", p["color"])
		mat.set_shader_parameter("receive_hatch", p["group"] == "ground")
		mi.material_override = mat
		_materials.append(mat)
		add_child(mi)
		if p["group"] == "erase":
			# Стёртая крыша всё равно отбрасывает тень: внутри палатки полумрак.
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var ghost: MeshInstance3D = MeshInstance3D.new()
			ghost.mesh = p["mesh"]
			ghost.transform = p["xform"]
			ghost.material_override = shadow_mat
			ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			add_child(ghost)


func _build_noah() -> void:
	_noah = MeshInstance3D.new()
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.radius = 0.28
	capsule.height = 1.45
	_noah.mesh = capsule
	var body: ShaderMaterial = ShaderMaterial.new()
	body.shader = load("res://shaders/bake_flat.gdshader")
	body.set_shader_parameter("color", Color(0.86, 0.84, 0.78))
	var xray: ShaderMaterial = ShaderMaterial.new()
	xray.shader = load("res://shaders/xray.gdshader")
	xray.render_priority = 10
	body.next_pass = xray
	_noah.material_override = body
	_noah.position = _cell_pos(_cell)
	add_child(_noah)


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = _zoom
	_camera.rotation_degrees = TentLayout.CAMERA_ROT
	_camera.near = 0.1
	_camera.far = 200.0
	add_child(_camera)
	_camera.make_current()
	var quad: MeshInstance3D = MeshInstance3D.new()
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	quad.mesh = qm
	quad.extra_cull_margin = 16384.0
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_post = ShaderMaterial.new()
	_post.shader = load("res://shaders/paper_post.gdshader")
	_post.render_priority = -100
	quad.material_override = _post
	_camera.add_child(quad)
	quad.position = Vector3(0.0, 0.0, -1.0)


func _build_grid() -> void:
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(0, 0, 22, 18)
	_grid.cell_size = Vector2.ONE
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for c: Vector2i in TentLayout.blocked():
		if _grid.region.has_point(c):
			_grid.set_point_solid(c, true)
	# Ходить только там, где есть рисунок (с запасом от края кадра).
	var vp: Projection = TentLayout.bake_view_projection()
	for x: int in range(_grid.region.size.x):
		for z: int in range(_grid.region.size.y):
			var clip: Vector4 = vp * Vector4(float(x) + 0.5, 0.0, float(z) + 0.5, 1.0)
			var uv: Vector2 = Vector2(clip.x, -clip.y) / clip.w * 0.5 + Vector2(0.5, 0.5)
			if uv.x < 0.12 or uv.x > 0.88 or uv.y < 0.15 or uv.y > 0.9:
				_grid.set_point_solid(Vector2i(x, z), true)


func _build_info() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	_info = Label.new()
	_info.position = Vector2(14, 10)
	_info.add_theme_font_size_override("font_size", 15)
	_info.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8))
	_info.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.06))
	_info.add_theme_constant_override("outline_size", 4)
	layer.add_child(_info)


func _process(delta: float) -> void:
	_move(delta)
	var target: float = 1.0 if TentLayout.inside(_cell) else 0.0
	_cut = move_toward(_cut, target, delta / CUT_TIME)
	for m: ShaderMaterial in _materials:
		m.set_shader_parameter("cut", _cut)
	_camera.size = lerpf(_camera.size, _zoom, minf(1.0, delta * 10.0))
	_camera.position = _view_target(_noah.position) + _camera.global_transform.basis.z * TentLayout.CAMERA_DISTANCE
	_info.text = "Проба «гибрид» · ЛКМ идти · P рисунок/серое (%s) · O контур и бумага · N день/ночь · колесо приближение" % [
			"рисунок" if _painted else "серое"]


## Камера держится внутри рисунка: за его краем пробе показывать нечего.
func _view_target(p: Vector3) -> Vector3:
	var b: Basis = TentLayout.camera_basis()
	var aspect: float = get_viewport().get_visible_rect().size.aspect()
	var off: Vector3 = p - TentLayout.BAKE_TARGET
	var room_u: float = maxf(0.0, TentLayout.BAKE_SIZE * float(TentLayout.BAKE_W) / float(TentLayout.BAKE_H) / 2.0 - _camera.size * aspect / 2.0)
	var room_v: float = maxf(0.0, TentLayout.BAKE_SIZE / 2.0 - _camera.size / 2.0)
	var u: float = clampf(off.dot(b.x), -room_u, room_u)
	var v: float = clampf(off.dot(b.y), -room_v, room_v)
	return TentLayout.BAKE_TARGET + b.x * u + b.y * v


func _move(delta: float) -> void:
	if _path.is_empty():
		return
	var goal: Vector3 = _cell_pos(_path[0])
	_noah.position = _noah.position.move_toward(goal, SPEED * delta)
	if _noah.position.distance_to(goal) < 0.01:
		_cell = _path.pop_front()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_go_to(_ground_cell(mb.position))
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = maxf(5.0, _zoom - 1.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = minf(_max_zoom(), _zoom + 1.0)
	elif event is InputEventKey and event.pressed and not event.is_echo():
		var key: Key = (event as InputEventKey).keycode
		if key == KEY_P:
			_painted = not _painted and ResourceLoader.exists(PAINT_A)
			_apply_look()
		elif key == KEY_O:
			_post.set_shader_parameter("enabled", not bool(_post.get_shader_parameter("enabled")))
		elif key == KEY_N:
			_night = not _night
			_apply_look()


func _max_zoom() -> float:
	var aspect: float = get_viewport().get_visible_rect().size.aspect()
	return minf(TentLayout.BAKE_SIZE, TentLayout.BAKE_SIZE * float(TentLayout.BAKE_W) / float(TentLayout.BAKE_H) / aspect)


func go_to(cell: Vector2i) -> void:
	_go_to(cell)


func _go_to(cell: Vector2i) -> void:
	if not _grid.region.has_point(cell) or _grid.is_point_solid(cell):
		return
	var start: Vector2i = _path[0] if not _path.is_empty() else _cell
	var path: Array[Vector2i] = _grid.get_id_path(start, cell)
	_path = path


func _apply_look() -> void:
	for m: ShaderMaterial in _materials:
		m.set_shader_parameter("painted", _painted)
		m.set_shader_parameter("tint", NIGHT if _night else DAY)
	_sun.light_energy = 0.6 if _night else 1.0


func _ground_cell(screen: Vector2) -> Vector2i:
	var origin: Vector3 = _camera.project_ray_origin(screen)
	var dir: Vector3 = _camera.project_ray_normal(screen)
	if absf(dir.y) < 0.0001:
		return Vector2i(-1, -1)
	var t: float = -origin.y / dir.y
	var p: Vector3 = origin + dir * t
	return Vector2i(floori(p.x), floori(p.z))


## Для съёмки кадров: поставить Ноя сразу в клетку.
func place(cell: Vector2i) -> void:
	_path.clear()
	_cell = cell
	_noah.position = _cell_pos(cell)


func set_cut(value: float) -> void:
	_cut = value


static func _cell_pos(cell: Vector2i) -> Vector3:
	return Vector3(float(cell.x) + 0.5, 0.72, float(cell.y) + 0.5)
