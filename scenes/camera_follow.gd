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
var _wound_age: float = 0.0
var _wound_strength: float = 0.0
var _rest: Vector2


## Кадр боя (#536): размер камеры, нужный сейчас (0 — боя нет или игрок сам выбрал приближение).
var fight_size: float = 0.0
var _fight_key: String = ""
var _fight_center: Vector2
var _own_zoom: bool = false
var _framed: Array[String] = []


func _ready() -> void:
	# До расчёта взгляда и меток лагеря в этом же кадре.
	process_priority = _main.process_priority - 1
	Settings.load_once()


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
		_wound_strength = 0.0
		if not _main._combat_hud.wound_shown.is_connected(_wound_shown):
			_main._combat_hud.wound_shown.connect(_wound_shown)
		_view_id = view.get_instance_id()
		_map_size = Vector2(ArcData.map_size())
		_cell = cell
		_center = home
		_walking = false
		_reset_lead()
		recenter()
		camera.h_offset = 0.0
		camera.v_offset = 0.0
	if _wound_strength > 0.0:
		camera.h_offset = _rest.x
		camera.v_offset = _rest.y
		_wound_age += delta
		if _wound_age >= float(_tuning.wound.seconds) or not _can_shake():
			_wound_strength = 0.0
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
	if _frame_fight(view, camera, home):
		if not _main.camera_panned():
			_center = _center.lerp(_fight_center, 1.0 - exp(-delta / float(_tuning["fight"]["follow_seconds"])))
	elif not _main.camera_panned():
		var target: Vector2 = (home + offset).clamp(Vector2.ZERO, _map_size)
		_center = _center.lerp(target, _weight(delta))
	_apply(camera, home)
	if _wound_strength > 0.0:
		_apply_wound(camera)


func _can_shake() -> bool:
	return Settings.wound_shake and not _blocked() and not _main.prologue_showing() \
			and _main.death_focus == MainScene.NO_FOCUS and not _main.view().held


## Результат приходит в кадре попадания, в том числе у отложенного броска.
## Совпавшие раны дают один импульс. Обычный центр, зум и ход времени прежние.
func _wound_shown(who: String) -> void:
	if not _can_shake():
		return
	var camera: Camera3D = _main.camera()
	if _wound_strength == 0.0:
		_rest = Vector2(camera.h_offset, camera.v_offset)
	var strength: float = float(_tuning.wound.noah if who == Combat.NOAH else _tuning.wound.other)
	_wound_strength = maxf(_wound_strength, strength) if _wound_age == 0.0 else strength
	_wound_age = 0.0
	camera.h_offset = _rest.x
	camera.v_offset = _rest.y
	_apply_wound(camera)


func _apply_wound(camera: Camera3D) -> void:
	var curve: Array = _tuning.wound.curve
	var phase: float = _wound_age / float(_tuning.wound.seconds) * (curve.size() - 1)
	var i: int = mini(floori(phase), curve.size() - 2)
	var a := Vector2(curve[i][0], curve[i][1])
	var b := Vector2(curve[i + 1][0], curve[i + 1][1])
	var height: float = camera.get_viewport().get_visible_rect().size.y
	var pixels: Vector2 = (a.lerp(b, smoothstep(0.0, 1.0, phase - i)) * _wound_strength * height).round()
	_rest = Vector2(camera.h_offset, camera.v_offset)
	camera.h_offset += pixels.x * camera.size / height
	camera.v_offset += pixels.y * camera.size / height


## В бою в кадре не один Ной, а драка: Ной и видимые бойцы, ближние прежде дальних. Кадр выбирается один
## раз за ход Ноя и один раз за показ остальных — под курсором камера не ездит; сдвигается, только если
## Ной сам вышел к краю или показался новый боец. Никого не видно — камера, как всегда, на Ное.
func _frame_fight(view: WorldView, camera: Camera3D, home: Vector2) -> bool:
	if WorldState.combat.is_empty() or view.held:
		if _fight_key != "" and not view.is_playing():
			_fight_key = ""
			_own_zoom = false
			fight_size = 0.0
			_framed.clear()
		return not _framed.is_empty()
	var key: String = str([WorldState.combat.get("id", ""), WorldState.combat["turn"], view.is_playing()])
	var seen: Array[String] = _seen(view)
	var fresh: bool = seen.any(func(uid: String) -> bool: return not _framed.has(uid))
	if key != _fight_key and seen.is_empty() and not _framed.is_empty() and _in_frame(camera, home):
		_fight_key = key  # Ной просто смотрит в сторону: драка никуда не делась, кадр прежний
	elif key != _fight_key or fresh or (not _framed.is_empty() and not _in_frame(camera, home)):
		# Кто скрылся за поворотом головы, остаётся в списке: вернётся под взгляд — кадр не дёрнется.
		if key != _fight_key:
			_framed.clear()
		_fight_key = key
		for uid: String in seen:
			if not _framed.has(uid):
				_framed.append(uid)
		_fit(view, camera, home, seen)
	return not _framed.is_empty()


func _seen(view: WorldView) -> Array[String]:
	var out: Array[String] = []
	for uid: String in WorldState.combat.get("units", {}):
		var node: Node3D = view.Motion.entry(view, uid).get("node")
		if node != null and node.is_visible_in_tree() and Combat.active(WorldState.combat, uid):
			out.append(uid)
	return out


## Колесо в бою — выбор игрока: до конца боя сами не приближаем и не отдаляем.
func release_zoom() -> void:
	_own_zoom = true
	fight_size = 0.0


## Камера ещё едет к кадру: курсор стоит, и поворачивать за ним голову Ноя нельзя.
func settling() -> bool:
	return _wound_strength > 0.0 or (not _framed.is_empty() and not _main.camera_panned() \
			and _center.distance_to(_fight_center) > 0.08)


func _in_frame(camera: Camera3D, home: Vector2) -> bool:
	var f: Dictionary = _tuning["fight"]
	var at: Vector2 = _on_screen(camera, home - _fight_center)
	var half: Vector2 = _half(camera, camera.size)
	return absf(at.x) < half.x - float(f["margin"]) and at.y < half.y * (1.0 - 2.0 * float(f["top"])) - float(f["head"]) \
			and at.y > -half.y * (1.0 - 2.0 * float(f["panel"]))


func _half(camera: Camera3D, height: float) -> Vector2:
	var screen: Vector2 = camera.get_viewport().get_visible_rect().size
	return Vector2(height * screen.x / screen.y, height) * 0.5


## Сдвиг по земле — в метрах экрана: вправо и вверх. И обратно.
static func _on_screen(camera: Camera3D, ground: Vector2) -> Vector2:
	var b: Basis = camera.global_basis
	return Vector2(ground.dot(Vector2(b.x.x, b.x.z)), ground.dot(Vector2(b.y.x, b.y.z)))


static func _on_ground(camera: Camera3D, screen: Vector2) -> Vector2:
	var b: Basis = camera.global_basis
	var up: Vector2 = Vector2(b.y.x, b.y.z)
	return Vector2(b.x.x, b.x.z) * screen.x + up * (screen.y / up.length_squared())


func _fit(view: WorldView, camera: Camera3D, home: Vector2, seen: Array[String]) -> void:
	var f: Dictionary = _tuning["fight"]
	var people: Array[Array] = []
	for uid: String in seen:
		var node: Node3D = view.Motion.entry(view, uid).get("node")
		var there: Vector3 = CombatGrid.center(Combat.pos(WorldState.combat, uid))
		var now: Vector2 = Vector2(node.position.x, node.position.z)
		people.append([now.distance_to(home), uid, _on_screen(camera, now - home), _on_screen(camera, Vector2(there.x, there.z) - home)])
	people.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and str(a[1]) < str(b[1])))
	var box: Rect2 = Rect2(Vector2.ZERO, Vector2.ZERO)
	var base: float = _main.zoom()
	var limit: float = maxf(base, float(f["max_size"])) if not _own_zoom else base
	var need: float = base
	for p: Array in people:
		var wider: Rect2 = box.expand(p[2]).expand(p[3])
		var size: float = _needed(camera, wider)
		if size > limit:
			continue
		box = wider
		need = maxf(need, size)
	fight_size = 0.0 if _own_zoom else need
	# Середина свободной части экрана: сверху очередь хода, снизу панель Ноя.
	var middle: Vector2 = box.get_center() + Vector2(0.0, float(f["head"]) * 0.5)
	middle.y -= (float(f["panel"]) - float(f["top"])) * 0.5 * need
	_fight_center = (home + _on_ground(camera, middle)).clamp(Vector2.ZERO, _map_size)


func _needed(camera: Camera3D, box: Rect2) -> float:
	var f: Dictionary = _tuning["fight"]
	var screen: Vector2 = camera.get_viewport().get_visible_rect().size
	var wide: float = (box.size.x + 2.0 * float(f["margin"])) * screen.y / screen.x
	var tall: float = (box.size.y + float(f["margin"]) + float(f["head"])) / (1.0 - float(f["panel"]) - float(f["top"]))
	return maxf(wide, tall)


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
