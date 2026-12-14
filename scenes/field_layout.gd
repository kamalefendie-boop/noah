extends Node
## После перемещения камеры и расстановки имён оставляем место для меню,
## подписей предметов и только затем для общих названий мест.

const FigureLabels = preload("res://scenes/figure_labels.gd")
const Menu = preload("res://scenes/exploration/person_menu.gd")
const Figures = preload("res://scenes/exploration/figures.gd")
const LINE_WIDTH: float = 560.0

var view: WorldView
var menu: Menu
var places: Wayfinding
var obstacles: Array[Control] = []


func _ready() -> void:
	process_priority = view.process_priority + 1


func _process(_delta: float) -> void:
	arrange()


func arrange() -> void:
	if not places.is_visible_in_tree() or not is_instance_valid(view) or view.held:
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var screen: Rect2 = get_viewport().get_visible_rect()
	# Сюда уже входят тела, имена, состояния, речь и знаки внимания.
	var busy: Array[Rect2] = view._figure_labels._occupied
	var count: int = busy.size()
	for control: Control in obstacles:
		if control.is_visible_in_tree() and control.size.y > 0.0:
			if control is Label and (control as Label).text.is_empty():
				continue
			busy.append(control.get_global_rect().grow(3))
	# Нижняя панель вещей и кнопки действий.
	busy.append(Rect2(0, screen.end.y - 110, screen.size.x, 110))
	if menu.visible:
		var body: MeshInstance3D = Figures.figure(view, menu.target)
		if body != null:
			var at: Vector2 = camera.unproject_position(body.global_position)
			menu.place(at, screen.size, maxf(43, screen.size.y / camera.size * 0.55), busy)
			busy.append(menu.get_global_rect())
	var objects: Array[Label3D] = []
	for id: String in view._objects:
		var label: Label3D = view._objects[id]
		if not label.is_visible_in_tree():
			continue
		if view._pointed == view._object_bodies[id] or view._focus_id == id:
			objects.push_front(label)
		else:
			objects.append(label)
	if view._figure_labels._camera == camera:
		for label: Label3D in objects:
			var anchor: Vector2 = camera.unproject_position(label.global_position)
			if not screen.has_point(anchor):
				label.hide()
				continue
			view._figure_labels._arrange(label)
			var rect: Rect2 = busy.back()
			if rect.get_center().distance_to(anchor) > rect.size.y:
				busy.pop_back()
				rect = _near_object(anchor, rect, screen.grow(-8), busy)
				busy.append(rect)
				var scale: float = label.pixel_size * screen.size.y / camera.size
				label.offset = (rect.get_center() - anchor) * Vector2(1, -1) / scale
	places.reserved.assign(busy)
	# Повторная раскладка в том же кадре должна начинаться с одних фигур.
	busy.resize(count)


## Если над предметом мешают строки, пробуем обойти их по краям.
static func _near_object(anchor: Vector2, best: Rect2, screen: Rect2, busy: Array[Rect2]) -> Rect2:
	var dist: float = best.get_center().distance_squared_to(anchor)
	for other: Rect2 in busy:
		if not other.grow(best.size.x).has_point(anchor):
			continue
		for x: float in [other.position.x - 5 - best.size.x * 0.5, other.end.x + 5 + best.size.x * 0.5]:
			if absf(x - anchor.x) >= sqrt(dist) or x < screen.position.x or x > screen.end.x:
				continue
			var rect: Rect2 = FigureLabels.place(screen, Vector2(x, anchor.y), best.size, busy, Rect2())
			var delta: float = rect.get_center().distance_squared_to(anchor)
			if delta >= dist:
				continue
			var free: bool = true
			for obstacle: Rect2 in busy:
				if rect.intersects(obstacle):
					free = false
					break
			if free:
				dist = delta
				best = rect
	return best
