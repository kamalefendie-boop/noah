class_name CameraFollow
extends Node
## Сцена задаёт положение камеры над Ноем и подъезд к фокусу пролога.
## Здесь меняется только сдвиг в плоскости экрана. Его учитывают и луч мыши,
## и unproject_position для меток. Угол камеры остаётся углом рисованного фона.

const MainScene = preload("res://scenes/main.gd")
var _tuning: Dictionary = ArcData.load_json("res://data/camera.json")

@onready var _main: MainScene = get_parent() as MainScene
var _view_id: int = 0
var _map_size: Vector2
var _center: Vector2
var _direction: Vector2
var _candidate: Vector2
var _held: float = 0.0
var _offset: Vector2
var _from: Vector2
var _elapsed: float = 0.0
var _walking: bool = false
var _dragging: bool = false
var _cell: Vector2i


func _ready() -> void:
	# До расчёта взгляда и меток лагеря в этом же кадре.
	process_priority = _main.process_priority - 1
	Settings.load_once()
	# Показ обучения живёт рядом с подъездом камеры. Место создания — exploration.gd, когда он освободится (NO-511).
	_main.add_child.call_deferred(TutorialFocus.new(_main))


func _blocked() -> bool:
	return _main.camera_blocked()


func _unhandled_input(event: InputEvent) -> void:
	if _blocked() or _main.prologue_showing():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_HOME:
		if event.shift_pressed:
			Settings.camera_lead = not Settings.camera_lead
			Settings.save()
			_main.show_service("Сдвиг камеры по взгляду: " + ("вкл" if Settings.camera_lead else "выкл"))
		recenter()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		if not (event.button_mask & MOUSE_BUTTON_MASK_MIDDLE):
			_dragging = false
			return
		var camera: Camera3D = _main.camera()
		var delta: Vector2 = ground_at(camera, event.position - event.relative) - ground_at(camera, event.position)
		_center = (_center + delta).clamp(Vector2.ZERO, _map_size)
		_main.set_camera_panned(true)
	else:
		return
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_dragging = false


static func ground_at(camera: Camera3D, point: Vector2) -> Vector2:
	var origin: Vector3 = camera.project_ray_origin(point)
	var ray: Vector3 = camera.project_ray_normal(point)
	var hit: Vector3 = origin - ray * (origin.y / ray.y)
	return Vector2(hit.x, hit.z)


func recenter() -> void:
	_main.set_camera_panned(false)
	_dragging = false


func _process(delta: float) -> void:
	var view: WorldView = _main.view()
	if view == null or view.noah == null:
		return
	var pos: Vector3 = view.noah.position
	var home: Vector2 = Vector2(pos.x, pos.z)
	var camera: Camera3D = _main.camera()
	var cell: Vector2i = WorldState.noah_cell()
	if _view_id != view.get_instance_id():
		_view_id = view.get_instance_id()
		_map_size = Vector2(ArcData.map_size())
		_cell = cell
		_center = home
		_walking = false
		_reset_lead()
		recenter()
		camera.h_offset = 0.0
		camera.v_offset = 0.0
	# Миг смерти (#121): камера держит того, кто убил, — человека; иначе остаётся на Ное.
	if _main.death_focus != MainScene.NO_FOCUS:
		var at: Vector3 = WorldView.cell_center(_main.death_focus)
		_center = _center.lerp(Vector2(at.x, at.z), _weight(delta))
		_apply(camera, home)
		return
	if _blocked():
		_dragging = false
		return
	if _main.prologue_showing():
		recenter()
		_reset_lead()
		_center = _center.lerp(home, _weight(delta))
		_apply(camera, home)
		return
	var walking: bool = not WorldState.path.is_empty()
	if (walking and not _walking) or (cell != _cell and not _walking):
		recenter()
	_walking = walking
	_cell = cell
	var heading: Vector2i = WorldState.path[0] - cell if walking else WorldState.DIRS[WorldState.noah_dir]
	var lead: bool = Settings.camera_lead and WorldState.combat.is_empty()
	var offset: Vector2 = advance_lead(delta, Vector2(heading), lead)
	if not _main.camera_panned():
		var target: Vector2 = (home + offset).clamp(Vector2.ZERO, _map_size)
		_center = _center.lerp(target, _weight(delta))
	_apply(camera, home)


func _weight(delta: float) -> float:
	return 1.0 - exp(-delta / float(_tuning["follow_seconds"]))


func _reset_lead() -> void:
	_direction = Vector2.ZERO
	_candidate = Vector2.ZERO
	_held = 0.0
	_offset = Vector2.ZERO
	_from = Vector2.ZERO
	_elapsed = 0.0


## Задержка отсеивает мелькание взгляда на соседней клетке. Интерполируем вектор,
## а не угол, чтобы при развороте камера прошла через Ноя, без дуги вбок.
func advance_lead(delta: float, heading: Vector2, enabled: bool) -> Vector2:
	if not enabled:
		_reset_lead()
		return Vector2.ZERO
	var next: Vector2 = heading.normalized()
	var threshold: float = deg_to_rad(float(_tuning["dead_zone_degrees"]))
	if next == Vector2.ZERO or (_direction != Vector2.ZERO and absf(_direction.angle_to(next)) <= threshold):
		_candidate = Vector2.ZERO
		_held = 0.0
	else:
		if not next.is_equal_approx(_candidate):
			_candidate = next
			_held = 0.0
		_held += delta
		if _held >= float(_tuning["hold_seconds"]):
			_direction = next
			_from = _offset
			_elapsed = _held - float(_tuning["hold_seconds"])
			_held = 0.0
			_candidate = Vector2.ZERO
			delta = 0.0
	_elapsed += delta
	var t: float = smoothstep(0.0, float(_tuning["travel_seconds"]), _elapsed)
	_offset = _from.lerp(_direction * float(_tuning["lead_meters"]), t)
	return _offset


## Привязываем проекцию начала мира к пикселю только при выводе.
## Накопление мелких перемещений и перетаскивание сохраняют полную точность.
func _apply(camera: Camera3D, home: Vector2) -> void:
	var basis: Basis = camera.global_basis
	var pixel: float = camera.size / camera.get_viewport().get_visible_rect().size.y
	var desired: Vector3 = Vector3(_center.x, 0.0, _center.y)
	var base: Vector3 = Vector3(home.x, 0.0, home.y)
	camera.h_offset = snappedf(desired.dot(basis.x), pixel) - base.dot(basis.x)
	camera.v_offset = snappedf(desired.dot(basis.y), pixel) - base.dot(basis.y)
