extends Node
## После перемещения камеры и расстановки имён оставляем место для меню,
## подписей предметов и только затем для общих названий мест.

const FigureLabels = preload("res://scenes/figure_labels.gd")
const Menu = preload("res://scenes/exploration/person_menu.gd")
const Figures = preload("res://scenes/exploration/figures.gd")
const LINE_WIDTH: float = 560.0
## Высота нижней панели: кнопки действий, вещи, портрет.
const PANEL_HEIGHT: float = 110.0

var view: WorldView
var menu: Menu
var places: Wayfinding
## Карточка цели (та же метка, что подсказка у курсора) и её знаки на земле.
var note: Label
var marks: Node
var _note_key: String = ""
var _note_at: Vector2
var obstacles: Array[Control] = []


func _ready() -> void:
	process_priority = view.process_priority + 1
	for control: Control in obstacles:
		if control is VBoxContainer:
			places.lines = control  # строки над кнопками: реплика встаёт выше


func _process(_delta: float) -> void:
	arrange()
	_hold_note()


## Карточка цели стоит у знака цели, а не ездит за мышью (решение автора 23.12.2026, #503). Знака на
## экране нет — остаётся там, где появилась, пока курсор не уйдёт к другой цели.
func _hold_note() -> void:
	if not is_instance_valid(note) or not is_instance_valid(marks) or not note.visible or (note.get("content") as Dictionary).is_empty():
		_note_key = ""
		return
	var key: String = str(marks.get("card_key"))
	var fresh: bool = key != _note_key
	_note_key = key
	var screen: Rect2 = get_viewport().get_visible_rect().grow(-8)
	screen.size.y -= PANEL_HEIGHT - 8  # нижний ряд кнопок и вещи карточка не закрывает (#514)
	var box: Rect2 = marks.call("badge", key)
	var size: Vector2 = note.get_combined_minimum_size().max(note.size)
	if box.has_area():
		_note_at = Vector2(box.end.x + 12, box.get_center().y - size.y * 0.5)
		if _note_at.x + size.x > screen.end.x:
			_note_at.x = box.position.x - 12 - size.x
	elif fresh:
		_note_at = note.position
	note.position = _note_at.clamp(screen.position, (screen.end - size).max(screen.position)).round()


func arrange() -> void:
	if not places.is_visible_in_tree() or not is_instance_valid(view) or view.held:
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var screen: Rect2 = get_viewport().get_visible_rect()
	# Сюда уже входят тела, имена, состояния, речь и знаки внимания.
	var busy: Array[Rect2] = view.figure_labels().occupied_rects()
	var count: int = busy.size()
	for control: Control in obstacles:
		if control.is_visible_in_tree() and control.size.y > 0.0:
			if control is Label and (control as Label).text.is_empty():
				continue
			busy.append(control.get_global_rect().grow(3))
	# Нижняя панель вещей и кнопки действий.
	busy.append(Rect2(0, screen.end.y - PANEL_HEIGHT, screen.size.x, PANEL_HEIGHT))
	if menu.visible:
		var body: MeshInstance3D = Figures.figure(view, menu.target)
		if body != null:
			var at: Vector2 = camera.unproject_position(body.global_position)
			menu.pin(at, screen.size, maxf(43, screen.size.y / camera.size * 0.55), busy)
			busy.append(menu.get_global_rect())
	var objects: Array[Label3D] = []
	var labels: Dictionary = view.object_labels()
	for id: String in labels:
		var label: Label3D = labels[id]
		if not label.is_visible_in_tree():
			continue
		if view.object_lit(id):
			objects.push_front(label)
		else:
			objects.append(label)
	if view.figure_labels().laid_for(camera):
		for label: Label3D in objects:
			var anchor: Vector2 = camera.unproject_position(label.global_position)
			if not screen.has_point(anchor):
				label.hide()
				continue
			view.figure_labels().arrange(label)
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
