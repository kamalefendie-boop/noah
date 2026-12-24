class_name LastSight
extends RefCounted
## Постановка последнего взгляда Ноя (#598): люди — тени на фоне тумана, убийца доводит удар и смотрит
## на Ноя, падение отдаёт толчком, глаза на миг закрываются. Всё это видит только камера глаз (EYE_LAYER);
## главный вид прежний, кроме движения самого убийцы. Мир к этому времени уже восстановлен — только показ.

const EYE_LAYER: int = 19
const SHADE: Shader = preload("res://shaders/last_sight_shade.gdshader")
const MIST: Shader = preload("res://shaders/last_sight_mist.gdshader")
const LIDS: Shader = preload("res://shaders/last_sight_lids.gdshader")
## Порядок рисования: туман поверх мира, люди и тело Ноя поверх тумана, веки поверх всего.
const MIST_ORDER: int = 90
const BODY_ORDER: int = 100
const LIDS_ORDER: int = 120
## Кого красить тенью (м от Ноя): дальше всё равно туман.
const NEAR_PEOPLE: float = 9.0
## Туман начинается за спиной убийцы (м за ним); убийцы не видно — на MIST_ALONE.
const BEHIND: float = 0.35
const MIST_ALONE: float = 2.2
const MIST_MIN: float = 1.4
## Секунды анимации падения: туман приходит с ударом; тело касается земли; глаза закрыты и открываются.
const MIST_IN: float = 0.08
const THUD: float = 1.38
const SHUT: float = 0.05
const OPEN: float = 0.24
const DUST_FADE: float = 0.75
## Толчок от земли: градусы и метры.
const JOLT: float = 9.0
const DROP: float = 0.07
## Удар рукой или оружием доводится, если убийца не дальше (м); секунды на весь клип удара.
const ARM: float = 3.2
const BLOW_SECONDS: float = 2.4
const BLOWS: Dictionary = {"": WorldView.Motion.PUNCH, "axe": WorldView.Motion.SLASH, "sword": WorldView.Motion.SLASH,
	"falchion": WorldView.Motion.SLASH, "heavy_axe": WorldView.Motion.CHOP, "spear": WorldView.Motion.SPEAR,
	"knife": WorldView.Motion.STAB, "hunter": WorldView.Motion.STAB, "thrower": WorldView.Motion.STAB}

var _added: Array[Node] = []
var _was: Dictionary = {}
var _mist: ShaderMaterial = null
var _lids: ShaderMaterial = null
var _lean: LastSightLean = null
var _killer: Node3D = null
var _gap: float = MIST_ALONE


## Поставить сцену. killer — запись фигуры убийцы ({node, figure}) или пусто; others — все фигуры рядом.
func begin(view: Node3D, noah_at: Vector3, killer: Dictionary, others: Array) -> void:
	clear()
	_gap = MIST_ALONE
	if not killer.is_empty():
		_gap = ((killer["node"] as Node3D).global_position - noah_at).length() + BEHIND
	_gap = maxf(_gap, MIST_MIN)
	for who: Variant in others:
		var node: Node3D = who as Node3D
		if node != null and node.is_visible_in_tree() and node.global_position.distance_to(noah_at) < NEAR_PEOPLE:
			_shade(node)
	if not killer.is_empty():
		_killer = killer["node"]
		_blow(killer, noah_at)
	_fog(view, _gap, noah_at.y)
	var cam: Camera3D = view.get_viewport().get_camera_3d()
	if cam != null:
		cam.set_cull_mask_value(EYE_LAYER, false)


func clear() -> void:
	for node: Node in _added:
		if is_instance_valid(node):
			node.queue_free()
	for body: Variant in _was:
		if is_instance_valid(body):
			(body as MeshInstance3D).layers = int(_was[body])
	_added.clear()
	_was.clear()
	_mist = null
	_lids = null
	_lean = null
	_killer = null


## Каждый кадр записи: t — секунда анимации падения.
func update(t: float, calm: bool, eye: Vector3 = Vector3.ZERO) -> void:
	if _mist == null:
		return
	if is_instance_valid(_killer):
		_mist.set_shader_parameter("behind", (DeathGaze.face_of(_killer) + Vector3.DOWN * 0.15 - eye).normalized())
	_mist.set_shader_parameter("clock", t)
	_mist.set_shader_parameter("amount", smoothstep(-MIST_IN, MIST_IN, t))
	_mist.set_shader_parameter("dust", dust(t))
	_lids.set_shader_parameter("shut", 0.0 if calm else shut(t))
	if is_instance_valid(_lean):
		_lean.influence = smoothstep(0.15, 0.7, t)


## Закрыты ли глаза на секунде t (0..1): от удара о землю.
static func shut(t: float) -> float:
	return smoothstep(THUD - 0.02, THUD + SHUT, t) * (1.0 - smoothstep(THUD + SHUT, THUD + OPEN, t))


static func dust(t: float) -> float:
	return smoothstep(THUD, THUD + 0.08, t) * (1.0 - smoothstep(THUD + 0.1, THUD + DUST_FADE, t))


## Толчок от земли: x — наклон (градусы), y — просадка (м), z — крен (градусы).
static func thud(t: float) -> Vector3:
	if t < THUD:
		return Vector3.ZERO
	var fade: float = exp(-(t - THUD) * 8.0)
	return Vector3(-JOLT * fade * cos((t - THUD) * 34.0), -DROP * fade, JOLT * 0.6 * fade * sin((t - THUD) * 27.0))


static func jolt(eye: Node3D, t: float, floor_y: float) -> void:
	var hit: Vector3 = thud(t)
	if hit == Vector3.ZERO:
		return
	eye.global_basis = eye.global_basis * Basis.from_euler(Vector3(deg_to_rad(hit.x), 0.0, deg_to_rad(hit.z)))
	eye.global_position.y = maxf(eye.global_position.y + hit.y, floor_y + 0.08)


## Тёмная копия фигуры для камеры глаз. Сама фигура уходит на слой, которого эта камера не видит.
func _shade(node: Node3D) -> void:
	for found: Node in node.find_children("*", "MeshInstance3D", true, false):
		var body: MeshInstance3D = found
		if body.mesh == null or body.layers == 0 or not body.is_visible_in_tree() \
				or body.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		_was[body] = body.layers
		body.layers = 1 << (WorldView.DARK_LAYER - 1)
		if _see_through(body):
			continue  # пятна, кольца и подсветка под фигурой: память их не держит
		var copy: MeshInstance3D = MeshInstance3D.new()
		copy.name = "LastSight"
		copy.mesh = body.mesh
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.layers = 1 << (EYE_LAYER - 1)
		body.add_child(copy)
		if body.skin != null and body.get_node_or_null(body.skeleton) != null:
			copy.skin = body.skin
			copy.skeleton = copy.get_path_to(body.get_node(body.skeleton))
		for i: int in body.mesh.get_surface_count():
			var mat: ShaderMaterial = shade_of(body.get_active_material(i))
			mat.set_shader_parameter("near", _gap)
			copy.set_surface_override_material(i, mat)
		_added.append(copy)


static func _see_through(body: MeshInstance3D) -> bool:
	if body.skin != null:
		return false
	var at: Node = body.get_parent()
	while at != null and not at is Skeleton3D:
		at = at.get_parent()
	return at == null


## Тень из обычного материала: берёт только рисунок и цвет. show — насколько видна сама фигура.
static func shade_of(base: Material, show: float = 0.16, rim: float = 0.42) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADE
	mat.render_priority = BODY_ORDER
	mat.set_shader_parameter("show_through", show)
	mat.set_shader_parameter("rim", rim)
	if base is BaseMaterial3D:
		mat.set_shader_parameter("diffuse", (base as BaseMaterial3D).albedo_texture)
		mat.set_shader_parameter("tint", (base as BaseMaterial3D).albedo_color)
	elif base is ShaderMaterial:
		for from: String in ["pigment", "diffuse"]:
			var found: Variant = (base as ShaderMaterial).get_shader_parameter(from)
			if found is Texture2D:
				mat.set_shader_parameter("diffuse", found)
				break
	return mat


func _fog(view: Node3D, near: float, ground: float) -> void:
	_mist = _veil(view, MIST, MIST_ORDER)
	_mist.set_shader_parameter("near", near)
	_mist.set_shader_parameter("ground", ground)
	_lids = _veil(view, LIDS, LIDS_ORDER)


## Плоскость на весь кадр камеры глаз.
func _veil(view: Node3D, shader: Shader, order: int) -> ShaderMaterial:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = order
	quad.material = mat
	var veil: MeshInstance3D = MeshInstance3D.new()
	veil.name = "LastSightVeil"
	veil.mesh = quad
	veil.layers = 1 << (EYE_LAYER - 1)
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	veil.custom_aabb = AABB(Vector3.ONE * -500.0, Vector3.ONE * 1000.0)
	view.add_child(veil)
	_added.append(veil)
	return mat


## Убийца рядом: удар идёт с мига касания дальше, голова поворачивается к Ною. Уже бьёт — не мешаем.
func _blow(killer: Dictionary, noah_at: Vector3) -> void:
	var fig: PersonFigure = killer.get("figure") as PersonFigure
	if fig == null or fig.skeleton == null:
		return
	_lean = LastSightLean.new()
	_lean.name = "LastSightLean"
	_lean.target = noah_at + Vector3.UP * 0.4
	_lean.influence = 0.0
	fig.skeleton.add_child(_lean)
	_added.append(_lean)
	var mixer: AnimationPlayer = WorldView.Motion.player(killer)
	var gear: WorldView.Motion.Gear = fig.equipment
	var weapon: String = gear.weapon if gear != null and gear.visible else ""
	if mixer == null or fig.civilian or WorldView.Motion.acting(mixer) or not BLOWS.has(weapon) \
			or (killer["node"] as Node3D).global_position.distance_to(noah_at) > ARM:
		return
	WorldView.Motion.play(killer, BLOWS[weapon], BLOW_SECONDS)
	var clip: Animation = mixer.get_animation(mixer.current_animation) if mixer.current_animation != "" else null
	if clip != null and clip.has_marker(&"contact"):
		mixer.seek(clip.get_marker_time(&"contact") * 0.8, true)
	elif clip != null:
		mixer.seek(clip.length * 0.3, true)
