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
## Насколько проступает сама фигура: лицо убийцы надо узнать.
const KILLER_SHOW: float = 0.36
const OTHERS_SHOW: float = 0.16
## Точёное снаряжение в игре темнее своего цвета в точках: средняя доля.
const CUT_WASH: float = 0.55
## Туман начинается за спиной убийцы (м за ним); убийцы не видно — на MIST_ALONE.
const BEHIND: float = 0.35
const MIST_ALONE: float = 2.2
const MIST_MIN: float = 1.4
## Секунды у земли (NoahFigure.ground_time): тело касается земли; глаза закрыты и открываются.
const THUD: float = 1.38
const SHUT: float = 0.05
const OPEN: float = 0.24
const DUST_FADE: float = 0.75
## Толчок от земли: градусы и метры.
const JOLT: float = 9.0
const DROP: float = 0.07
## Удар рукой или оружием виден, если убийца не дальше (м). Клип удара ведём по секундам падения: контакт —
## на DeathGaze.hit, скорость BLOW_PACE. Метит под камеру (AIM_LOW — на столько ниже глаз).
const ARM: float = 3.2
const BLOW_PACE: float = 1.6
## Сколько крови по способу смерти (0..1). Нет в списке — крови и толчка нет: петля, яд, вода, огонь.
const BLOOD: Dictionary = {"blade": 1.0, "arrow": 0.8, "beating": 0.4, "fall": 0.4}
## От чего под телом остаётся лужа (WorldView.pool_under_noah).
const POOLS: Array[String] = ["blade", "arrow"]
const AIM_LOW: float = 0.17
## Ударив, убийца остаётся на месте и плавно возвращается в стойку: за сколько секунд клипа до конца удара
## начинается переход, сколько он длится и как быстро потом идёт стойка (дышит) относительно секунд падения.
const EASE_FROM: float = 0.35
const EASE: float = 0.6
const GUARD_PACE: float = 2.0
## Смотрит чуть ниже глаз Ноя, исподлобья.
const CHIN: float = 0.30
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
var _blade: AnimationPlayer = null
var _bleeds: float = 0.0
var _strike: String = ""
var _guard: String = ""
## Секунда падения прошлого кадра: стойку ведём сами, показ замедлен.
var _seen: float = -1.0
var _steel: Array[ShaderMaterial] = []
var _contact: float = 0.0
var _gear: WorldView.Motion.Gear = null


## Поставить сцену. killer — запись фигуры убийцы ({node, figure}) или пусто; others — все фигуры рядом.
func begin(view: Node3D, noah_at: Vector3, killer: Dictionary, others: Array, way: String = "") -> void:
	clear()
	_bleeds = float(BLOOD.get(way, 0.0))
	_gap = MIST_ALONE
	if not killer.is_empty():
		_gap = ((killer["node"] as Node3D).global_position - noah_at).length() + BEHIND
	_gap = maxf(_gap, MIST_MIN)
	for who: Variant in others:
		var node: Node3D = who as Node3D
		if node != null and node.is_visible_in_tree() and node.global_position.distance_to(noah_at) < NEAR_PEOPLE:
			_shade(node, KILLER_SHOW if node == killer.get("node") else OTHERS_SHOW)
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
	if is_instance_valid(_gear):
		_gear.aiming = false
	_gear = null
	if is_instance_valid(_blade):
		_blade.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	_blade = null
	_steel.clear()
	_seen = -1.0


## Каждый кадр записи: t — секунда анимации падения, ground — она же от касания земли (NoahFigure.ground_time).
func update(t: float, calm: bool, eye: Vector3 = Vector3.ZERO, hit: float = DeathGaze.HIT, ground: float = -INF) -> void:
	if ground == -INF:
		ground = t
	if _mist == null:
		return
	if is_instance_valid(_killer):
		_mist.set_shader_parameter("behind", (DeathGaze.face_of(_killer) + Vector3.DOWN * 0.15 - eye).normalized())
	_mist.set_shader_parameter("clock", t)
	_mist.set_shader_parameter("amount", 1.0)
	_mist.set_shader_parameter("dust", dust(ground))
	_lids.set_shader_parameter("shut", 0.0 if calm else shut(ground))
	_lids.set_shader_parameter("blood", blood(t, hit) if _killer != null else 0.0)
	_lids.set_shader_parameter("since", maxf(t - hit, 0.0))
	for mat: ShaderMaterial in _steel:
		mat.set_shader_parameter("wet", _bleeds if t >= hit else 0.0)
	if is_instance_valid(_lean):
		_lean.target = eye + Vector3.DOWN * CHIN
	if is_instance_valid(_blade):
		if t <= hit and is_instance_valid(_gear):
			_gear.aim_world = eye + Vector3.DOWN * AIM_LOW
		_swing(t, hit)


## Удар по секундам падения, потом — плавно в стойку: дальше убийца стоит, дышит и смотрит на Ноя.
func _swing(t: float, hit: float) -> void:
	var passed: float = maxf(t - _seen, 0.0) if _seen >= 0.0 else 0.0
	_seen = t
	if _blade.current_animation == _strike:
		var at: float = _contact + (t - hit) * BLOW_PACE
		if at < _blade.current_animation_length - EASE_FROM or _guard == "":
			_blade.seek(clampf(at, 0.0, _blade.current_animation_length - 0.02), true)
			return
		if is_instance_valid(_gear):
			_gear.aiming = false
		_blade.play(_guard, EASE)
	_blade.advance(passed * GUARD_PACE)


## Сколько крови на секунде t: брызги сразу, потом рана мокнет.
func blood(t: float, hit: float) -> float:
	return _bleeds * (0.55 * smoothstep(hit, hit + 0.03, t) + 0.45 * smoothstep(hit, hit + 1.1, t))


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
func _shade(node: Node3D, show: float) -> void:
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
			var mat: ShaderMaterial = shade_of(body.get_active_material(i), show)
			mat.set_shader_parameter("near", _gap)
			copy.set_surface_override_material(i, mat)
			if show == KILLER_SHOW and body.skin == null:
				_steel.append(mat)
		_added.append(copy)


static func _see_through(body: MeshInstance3D) -> bool:
	if body.skin != null:
		return false
	var at: Node = body.get_parent()
	while at != null and not at is Skeleton3D:
		at = at.get_parent()
	return at == null


## Тень из обычного материала: берёт только рисунок и цвет. show — насколько видна сама фигура.
static func shade_of(base: Material, show: float = OTHERS_SHOW, rim: float = 0.42) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADE
	mat.render_priority = BODY_ORDER
	mat.set_shader_parameter("show_through", show)
	mat.set_shader_parameter("rim", rim)
	if base is BaseMaterial3D:
		mat.set_shader_parameter("diffuse", (base as BaseMaterial3D).albedo_texture)
		mat.set_shader_parameter("tint", (base as BaseMaterial3D).albedo_color)
		mat.set_shader_parameter("painted", (base as BaseMaterial3D).vertex_color_use_as_albedo)
		mat.set_shader_parameter("painted_srgb", (base as BaseMaterial3D).vertex_color_is_srgb)
	elif base is ShaderMaterial:
		var worn: ShaderMaterial = base
		for from: String in ["pigment", "diffuse", "gear_plate"]:
			var found: Variant = worn.get_shader_parameter(from)
			if found is Texture2D:
				mat.set_shader_parameter("diffuse", found)
				break
		if worn.get_shader_parameter("gear_tint") is Color:
			mat.set_shader_parameter("tint", worn.get_shader_parameter("gear_tint"))
		# Снаряжение (burin/gear.gdshader): цвет бывает в точках, у точёного — в sRGB и темнее.
		var cut: bool = worn.get_shader_parameter("hand_cut") == true
		mat.set_shader_parameter("painted", cut or worn.get_shader_parameter("gear_vertex_color") == true)
		mat.set_shader_parameter("painted_srgb", cut or worn.get_shader_parameter("gear_vertex_srgb") == true)
		if cut:
			mat.set_shader_parameter("tint", Color(CUT_WASH, CUT_WASH, CUT_WASH))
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
	_lean.target = noah_at + Vector3.UP
	fig.skeleton.add_child(_lean)
	_added.append(_lean)
	var mixer: AnimationPlayer = WorldView.Motion.player(killer)
	var gear: WorldView.Motion.Gear = fig.equipment
	var weapon: String = gear.weapon if gear != null and gear.visible else ""
	if mixer != null and not fig.civilian and WorldView.Motion.acting(mixer):
		# Уже бьёт по-настоящему: доиграет сам и встанет в стойку — вид на показе смерти её не вернёт.
		mixer.animation_finished.connect(func(_done: StringName) -> void:
			WorldView.Motion.ready(mixer, gear != null and gear.is_bow(), weapon), CONNECT_ONE_SHOT)
		return
	if mixer == null or fig.civilian or not BLOWS.has(weapon) \
			or (killer["node"] as Node3D).global_position.distance_to(noah_at) > ARM:
		return
	if gear != null and gear.visible:
		_gear = gear
		_gear.aim_world = noah_at + Vector3.UP * 0.9
		_gear.aiming = true
	WorldView.Motion.play(killer, BLOWS[weapon], 1.0)
	if mixer.current_animation == "":
		return
	var clip: Animation = mixer.get_animation(mixer.current_animation)
	_contact = clip.get_marker_time(&"contact") if clip.has_marker(&"contact") \
			else clip.length * float(WorldView.Motion.CONTACT.get(BLOWS[weapon], 0.4))
	# Без наплыва: клип стоит, а кадр ему ставим сами (update).
	_strike = mixer.current_animation
	_guard = "fight/" + WorldView.Motion._guard(gear != null and gear.is_bow(), weapon)
	if not mixer.has_animation(_guard):
		_guard = ""
	mixer.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	mixer.play(_strike, 0.0)
	_blade = mixer
