class_name NoahLocator
extends Node2D
## Дочерний узел WorldView. Ной за преградой: закрытая часть модели рисуется силуэтом тушью
## поверх преграды (#350, два прохода по глубине и трафарету, видеокарта сама знает, что закрыто),
## а под ногами — дуги его клетки (#37). Ничего не выбирает мышью и не спрашивает мир.

const INK: Color = Color("211b19")
const LIGHT: Color = Color("fff0bf")
const FADE_IN: float = 0.07
const HOLD: float = 0.10
const FADE_OUT: float = 0.18
## Рамка тела по суставам в мире: толщина рук и ног — BONE_PAD, над головным суставом — HEAD_TOP.
const BONE_PAD: float = 0.09
const HEAD_TOP: float = 0.14

const MARK_SHADER: String = "res://shaders/noah_xray_mark.gdshader"
const XRAY_SHADER: String = "res://shaders/noah_xray.gdshader"
## Порядок в прозрачной очереди: после прочего прозрачного, метка раньше силуэта.
const MARK_PRIORITY: int = 100

@onready var _view: WorldView = get_parent() as WorldView
var _props: Array[MeshInstance3D] = []
var _faded: Dictionary[MeshInstance3D, float] = {}
var _remaining: float = 0.0
## Силуэт Ноя сквозь преграду (#350): поверх его сеток — метка трафарета и силуэт.
var xray: ShaderMaterial
var _dressed: Array[MeshInstance3D] = []


func _ready() -> void:
	self_modulate.a = 0.0
	_dress_noah()
	# Декорации и предметы создаются вместе с видом. Плоскость земли, разметку,
	# цель движения и узлы подсветки в проверку не включаем.
	var floor_height: float = _view._target.get_aabb().size.y
	for child: Node in _view.get_children():
		var body: MeshInstance3D = child as MeshInstance3D
		if body != null and (body.mesh is BoxMesh or body.mesh is CylinderMesh or _view._rocks.has(body)) \
				and body.get_aabb().size.y > floor_height:
			_props.append(body)


## Метка трафарета и силуэт — поверх всех сеток Ноя (модель или капсула).
static func make_overlay() -> ShaderMaterial:
	var mark: ShaderMaterial = ShaderMaterial.new()
	mark.shader = load(MARK_SHADER) as Shader
	mark.render_priority = MARK_PRIORITY
	var shade: ShaderMaterial = ShaderMaterial.new()
	shade.shader = load(XRAY_SHADER) as Shader
	shade.render_priority = MARK_PRIORITY + 1
	mark.next_pass = shade
	return mark


func _dress_noah() -> void:
	var mark: ShaderMaterial = make_overlay()
	xray = mark.next_pass as ShaderMaterial
	for node: Node in _view.noah.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		# Плоскость контактных теней под ногами не является частью силуэта.
		if mi.mesh is PlaneMesh:
			continue
		if mi.material_overlay == null:
			mi.material_overlay = mark
			_dressed.append(mi)


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var battle: bool = not WorldState.combat.is_empty() and not _view.held
	if _view.waking or battle or not _faded.is_empty():
		_reveal(camera, delta, battle)
	# Во время падения и пробуждения штриховка и метка не должны перекрывать позу.
	var cinematic: bool = _view.held or _view.waking
	# При сближении резчик перекрывает кисть. Штриховка поверх его тела
	# скрыла бы момент касания ножом. Дуги и прозрачность стен работают как обычно.
	var strength: float = 0.0 if cinematic else 1.0
	var motion: WorldView.Motion = _view.motion
	if not motion.event.is_empty() and motion.clip in [WorldView.Motion.STAB, WorldView.Motion.STABBING, WorldView.Motion.CUT]:
		strength *= 1.0 - smoothstep(0.0, 0.12, motion.elapsed) + smoothstep(motion.duration - 0.16, motion.duration, motion.elapsed)
	xray.set_shader_parameter("strength", strength)
	if camera == null or cinematic or not _view.noah.is_visible_in_tree() or _view.is_queued_for_deletion():
		_remaining = 0.0
		self_modulate.a = 0.0
		return
	if _covered(camera):
		_remaining = HOLD
		self_modulate.a = move_toward(self_modulate.a, 1.0, delta / FADE_IN)
	else:
		# Короткий просвет между двумя прохожими не должен мигать.
		var fade: float = maxf(0.0, delta - _remaining)
		_remaining = maxf(0.0, _remaining - delta)
		self_modulate.a = move_toward(self_modulate.a, 0.0, fade / FADE_OUT)
	if self_modulate.a > 0.0:
		queue_redraw()


## Убираем только перекрывающие обзор декорации. Не трогаем людей и расчёт видимости.
func _reveal(camera: Camera3D, delta: float, battle: bool) -> void:
	var blocking: Dictionary[MeshInstance3D, bool] = {}
	if (_view.waking or battle) and camera != null and not _view.held:
		var feet: Vector3 = _view.noah.global_position
		var head: Vector3 = _view.noah_eye_anchor().global_position
		var ray: Vector3 = camera.global_basis.z * (camera.global_position - feet).dot(camera.global_basis.z)
		var focus: Vector2i = _view.cells.focus if battle and _view.cells != null else Vector2i(-1, -1)
		var dest: Vector3 = WorldView.cell_center(focus)
		if battle and _view.cells != null and not _view.cells.forecast.is_empty():
			dest = WorldView.cell_center(_view.cells.forecast.steps.back())
		for body: MeshInstance3D in _props:
			if not _blocks(body, camera, feet, head, ray) and not (focus.x >= 0 and _blocks(body, camera, dest, dest + Vector3.UP * 1.45, ray)):
				continue
			blocking[body] = true
			if not _faded.has(body):
				_faded[body] = body.transparency
	for body: MeshInstance3D in _faded.keys():
		var original: float = _faded[body]
		var opacity_loss: float = 0.90 if _view.waking else 0.79
		var target: float = maxf(original, opacity_loss) if blocking.has(body) else original
		body.transparency = move_toward(body.transparency, target, delta / FADE_OUT)
		if not blocking.has(body) and is_equal_approx(body.transparency, original):
			_faded.erase(body)


func _covered(camera: Camera3D) -> bool:
	# У ортографической камеры все лучи параллельны, даже при сдвиге взгляда.
	var feet: Vector3 = _view.noah.global_position
	var head: Vector3 = _view.noah_eye_anchor().global_position
	var direction: Vector3 = camera.global_basis.z
	var ray: Vector3 = direction * (camera.global_position - feet).dot(direction)
	for actors: Dictionary in [_view._people, _view._units]:
		for id: String in actors:
			for box: AABB in _actor_boxes(actors[id], camera):
				if _crosses(box, feet, head, ray):
					return true
	for body: MeshInstance3D in _props:
		if body.transparency < 0.6 and _blocks(body, camera, feet, head, ray):
			return true
	return false


## Чем закрывает человек: модель (#286, #292) — рамка по текущей позе скелета (рамка сетки —
## поза «T» с разведёнными руками, вдвое шире человека); без модели — капсула. Лежащий — низкая рамка.
static func _actor_boxes(entry: Dictionary, camera: Camera3D) -> Array[AABB]:
	var out: Array[AABB] = []
	var fig: PersonFigure = entry.get("figure") as PersonFigure
	if fig == null or fig.model == null or fig.skeleton == null:
		var body: MeshInstance3D = entry["body"]
		if body.is_visible_in_tree() and (body.layers & camera.cull_mask) != 0:
			out.append(body.global_transform * body.get_aabb())
		return out
	if not fig.model.is_visible_in_tree():
		return out
	out.append(pose_box(fig.skeleton))
	return out


static func pose_box(sk: Skeleton3D) -> AABB:
	var box: AABB = AABB(sk.global_transform * sk.get_bone_global_pose(0).origin, Vector3.ZERO)
	var head: int = sk.find_bone("Head")
	for i: int in sk.get_bone_count():
		var at: Vector3 = sk.global_transform * sk.get_bone_global_pose(i).origin
		box = box.expand(at)
		if i == head:
			box = box.expand(at + Vector3.UP * HEAD_TOP)
	return box.grow(BONE_PAD)


static func _blocks(body: MeshInstance3D, camera: Camera3D, feet: Vector3, head: Vector3, ray: Vector3) -> bool:
	if not body.is_visible_in_tree() or (body.layers & camera.cull_mask) == 0:
		return false
	return _crosses(body.global_transform * body.get_aabb(), feet, head, ray)


static func _crosses(box: AABB, feet: Vector3, head: Vector3, ray: Vector3) -> bool:
	var chest: Vector3 = feet.lerp(head, 0.65)
	return box.intersects_segment(feet, feet + ray) != null \
			or box.intersects_segment(chest, chest + ray) != null \
			or box.intersects_segment(head, head + ray) != null


func _draw() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or self_modulate.a <= 0.0:
		return
	var feet: Vector3 = _view.noah.global_position
	var center: Vector2 = camera.unproject_position(feet)
	var scale_px: float = get_viewport_rect().size.y / camera.size
	# Дуги — на той же точке, что Ной: над головой прохожего метка указывала бы на него.
	# В проекции круга на земле оставляем два просвета для разметки клетки.
	draw_set_transform(center, 0.0, Vector2(1.0, camera.global_basis.z.y))
	for side: float in [0.0, PI]:
		var start: float = side - PI / 3.0
		var end: float = side + PI / 3.0
		draw_arc(Vector2.ZERO, scale_px * 0.36, start, end, 17, INK, 4.0, true)
		draw_arc(Vector2.ZERO, scale_px * 0.36, start, end, 17, LIGHT, 2.0, true)
