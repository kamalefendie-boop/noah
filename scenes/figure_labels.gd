extends RefCounted
## Расставляем надписи в экранных координатах. Фигуры и их области щелчка не сдвигаем.

const GAP: float = 4.0
var attention: Array[Dictionary] = []
var _words: Array[Label3D] = []
var _occupied: Array[Rect2] = []
var _screen: Rect2
var _camera: Camera3D
var _pixels: float


func track(word: Label3D) -> void:
	_words.append(word)
	word.tree_exiting.connect(func() -> void: _words.erase(word), CONNECT_ONE_SHOT)


func layout(camera: Camera3D, noah: Node3D, people: Dictionary, units: Dictionary, pointed: MeshInstance3D) -> void:
	if camera == null:
		return
	_camera = camera
	var viewport: Rect2 = camera.get_viewport().get_visible_rect()
	_screen = viewport.grow(-8.0)
	# У ортографической камеры масштаб одинаков на любой глубине.
	_pixels = viewport.size.y / camera.size
	_occupied.clear()
	for mark: Dictionary in attention:
		var pos: Vector2 = mark["pos"]
		if mark["edge"]:
			_occupied.append(Rect2(pos, Vector2.ZERO).grow(10))
			pos -= (mark["dir"] as Vector2) * 23.0
		if mark["mark"] != "":
			_occupied.append(Rect2(pos, Vector2.ZERO).grow(14))
	attention = []
	var origin: Vector2 = camera.unproject_position(noah.global_position)
	var top: Vector2 = camera.unproject_position(noah.global_position + Vector3.UP * 1.55)
	_occupied.append(Rect2(origin, top - origin).abs().grow(_pixels * 0.28))
	var labels: Array[Label3D] = []
	var heads: Dictionary[Label3D, Rect2] = {}
	for group: Dictionary in [people, units]:
		for id: String in group:
			var actor: Dictionary = group[id]
			var body: MeshInstance3D = actor["body"]
			if not body.is_visible_in_tree():
				continue
			var bounds: Rect2 = _bounds(body)
			if not viewport.intersects(bounds):
				# Не притягивать надписи тех, кто уже за кадром, к его границе.
				(actor["label"] as Label3D).visible = false
				(actor["intent"] as Label3D).visible = false
				continue
			_occupied.append(bounds)
			for label: Label3D in [actor["intent"], actor["label"]]:
				label.visible = true
				if label.text.is_empty():
					continue
				heads[label] = bounds
				if body == pointed:
					labels.push_front(label)
				else:
					labels.append(label)
	for label: Label3D in labels:
		_arrange(label, heads[label])
	for word: Label3D in _words:
		word.visible = viewport.has_point(camera.unproject_position(word.global_position))
		if word.visible:
			_arrange(word)


func _bounds(body: MeshInstance3D) -> Rect2:
	var capsule: CapsuleMesh = body.mesh as CapsuleMesh
	if capsule != null:
		var axis: Vector3 = body.global_basis.y * (capsule.height * 0.5 - capsule.radius)
		var a: Vector2 = _camera.unproject_position(body.global_position - axis)
		var b: Vector2 = _camera.unproject_position(body.global_position + axis)
		return Rect2(a, b - a).abs().grow(_pixels * capsule.radius * body.global_basis.x.length())
	var box: AABB = body.get_aabb()
	var rect: Rect2 = Rect2(_camera.unproject_position(body.global_position), Vector2.ZERO)
	for corner: int in range(8):
		rect = rect.expand(_camera.unproject_position(body.to_global(box.get_endpoint(corner))))
	return rect


func _arrange(label: Label3D, body: Rect2 = Rect2()) -> void:
	var anchor: Vector2 = _camera.unproject_position(label.global_position)
	var font: Font = label.font if label.font != null else ThemeDB.fallback_font
	var scale: float = clampf(_pixels * 0.009, 0.45, 0.54)
	label.pixel_size = scale / _pixels
	var size: Vector2 = font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, -1, label.font_size)
	size.y += label.line_spacing * label.text.count("\n")
	size = (size + Vector2.ONE * label.outline_size) * scale
	var preferred: Vector2 = anchor
	if body.has_area():
		preferred = Vector2(body.get_center().x, body.position.y - GAP - size.y * 0.5)
	var rect: Rect2 = place(_screen, preferred, size, _occupied, body)
	var shift: Vector2 = rect.get_center() - anchor
	label.offset = Vector2(shift.x, -shift.y) / scale
	_occupied.append(rect)


## Над головой, с небольшим сдвигом вбок или под ногами. Не переносить имя через соседа.
static func place(screen: Rect2, anchor: Vector2, size: Vector2, occupied: Array[Rect2], body: Rect2) -> Rect2:
	var start: Vector2 = (anchor - size * 0.5).clamp(screen.position, screen.end - size)
	var best: Rect2 = Rect2(start, size)
	var distance: float = INF
	for direction: Vector2 in [Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
		var rect: Rect2 = Rect2(start, size)
		if direction == Vector2.DOWN and body.has_area():
			rect.position.y = body.end.y + GAP
		# Каждый шаг проходит границу хотя бы одного препятствия.
		for step: int in range(occupied.size() + 1):
			var shift: Vector2 = rect.position - start
			if direction == Vector2.DOWN and body.has_area():
				shift.y = rect.position.y - body.end.y + size.y
			if not screen.encloses(rect) or absf(shift.x) > size.x * 0.42 or shift.length() >= distance:
				break
			var free: bool = true
			for other: Rect2 in occupied:
				if not rect.intersects(other.grow(GAP - 0.1)):
					continue
				if direction.x != 0:
					rect.position.x = other.position.x - GAP - size.x if direction.x < 0 else other.end.x + GAP
				else:
					rect.position.y = other.position.y - GAP - size.y if direction.y < 0 else other.end.y + GAP
				free = false
				break
			if free:
				best = rect
				distance = shift.length()
				break
	return best
