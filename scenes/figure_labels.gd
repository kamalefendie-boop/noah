extends RefCounted
## Расставляем надписи в экранных координатах. Фигуры и их области щелчка не сдвигаем.

const GAP: float = 4.0
var attention: Array[Dictionary] = []
var speech: Label
## Строки над кнопками («Запомнил…», мысль): подпись человека их обходит (#573).
var lines: Control
var _words: Array[Label3D] = []
var _occupied: Array[Rect2] = []
var _screen: Rect2
var _camera: Camera3D
var _pixels: float
var _wounds: WoundMarks
var _glyphs: GlyphMarks
var _glyph_rows: Array[Dictionary] = []


## Значки тушью над людьми (#109): состояния и намерение в бою — бумажный кружок с тушью, число у
## «пьян» больше одного, красный ободок — намерение против Ноя. Рисуем в экранных координатах.
class GlyphMarks extends Node2D:
	const PAPER: Color = Color("ecdbb9")
	const RIM: Color = Color("5a4630")
	const THREAT: Color = Color("c2452f")
	var rows: Array[Dictionary] = []

	func show_rows(list: Array[Dictionary]) -> void:
		rows = list
		queue_redraw()
		show()

	func _draw() -> void:
		var font: Font = ThemeDB.fallback_font
		for row: Dictionary in rows:
			var size: float = float(row["size"])
			var at: Vector2 = row["pos"]
			for g: Dictionary in row["glyphs"]:
				var tex: Texture2D = UiArt.glyph_texture(str(g["code"]))
				var alpha: float = float(g.get("alpha", 1.0))
				var center: Vector2 = at + Vector2(size * 0.5, size * 0.5)
				draw_circle(center, size * 0.5 + 2.0, Color(PAPER, 0.92 * alpha))
				draw_arc(center, size * 0.5 + 2.0, 0.0, TAU, 24,
						Color(THREAT if bool(g.get("threat", false)) else RIM, alpha), 1.5, true)
				if tex != null:
					draw_texture_rect(tex, Rect2(at, Vector2(size, size)).grow(-size * 0.12), false,
							Color(1, 1, 1, alpha))
				if int(g.get("count", 0)) > 1:
					draw_string_outline(font, at + Vector2(size * 0.72, size + 2.0), str(g["count"]),
							HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color.BLACK)
					draw_string(font, at + Vector2(size * 0.72, size + 2.0), str(g["count"]),
							HORIZONTAL_ALIGNMENT_LEFT, -1, 13, PAPER)
				at.x += size + 6.0


## Один знак на каждую рану. Рисуем под ногами в масштабе интерфейса, без перехвата ввода.
class WoundMarks extends Node2D:
	const SLASH_STEP: float = 9.0
	const DROP_STEP: float = 14.0
	var drops: bool = false
	var count: int = 0
	var half_last: bool = false
	## Размер засечек: над фигурками — 1, на портретах очереди хода — мельче (#403).
	var mark_scale: float = 1.0

	static func spacing(use_drops: bool, scale_by: float = 1.0) -> float:
		return (DROP_STEP if use_drops else SLASH_STEP) * scale_by

	func show_at(rect: Rect2, wounds: int, use_drops: bool, half: bool = false) -> void:
		position = rect.get_center().round()
		if wounds != count or drops != use_drops or half != half_last:
			drops = use_drops
			count = wounds
			half_last = half
			queue_redraw()
		show()

	func _draw() -> void:
		var shape: PackedVector2Array
		if drops:
			shape = PackedVector2Array([Vector2(0, -9), Vector2(2, -4), Vector2(5, 0),
					Vector2(5.5, 3), Vector2(4, 6), Vector2(2, 7.5), Vector2(0, 8),
					Vector2(-2, 7.5), Vector2(-4, 6), Vector2(-5.5, 3), Vector2(-5, 0), Vector2(-2, -4)])
		else:
			shape = PackedVector2Array([Vector2(-6, 9), Vector2(-1, -3), Vector2(6, -9), Vector2(2, 2)])
		var border: PackedVector2Array = shape.duplicate()
		border.append(shape[0])
		for i: int in range(count):
			draw_set_transform(Vector2((i - (count - 1) * 0.5) * spacing(drops, mark_scale), 0), 0.0,
					Vector2(mark_scale, mark_scale))
			draw_polyline(border, Color("160f0b"), 3.0, true)
			if half_last and i == count - 1:
				# В очереди хода у Ноя может остаться половина раны.
				draw_colored_polygon(shape, Color("60544b"))
				var bottom: PackedVector2Array = PackedVector2Array([
						Vector2(-10, 0), Vector2(10, 0), Vector2(10, 10), Vector2(-10, 10)])
				for part: PackedVector2Array in Geometry2D.intersect_polygons(shape, bottom):
					draw_colored_polygon(part, Color("ff7952"))
				continue
			draw_colored_polygon(shape, Color("de5037") if drops else Color("ee6846"))
			if drops:
				draw_polyline(PackedVector2Array([Vector2(-3, 3), Vector2(-3, 1), Vector2(-1, -2)]),
						Color("ffe3ab"), 1.5, true)
			else:
				draw_line(Vector2(-3, 4), Vector2(3, -5), Color("ffce8d"), 1.2, true)


## Имена и слова при наведении. В бою — только по Alt (#548); раны цели в ход Ноя показывает ActionPreview.
var wordy: bool = true


func track(word: Label3D) -> void:
	_words.append(word)
	word.tree_exiting.connect(func() -> void: _words.erase(word), CONNECT_ONE_SHOT)


func layout(camera: Camera3D, noah: Node3D, people: Dictionary, units: Dictionary, pointed: MeshInstance3D) -> void:
	if camera == null:
		if is_instance_valid(_wounds):
			_wounds.hide()
		if is_instance_valid(_glyphs):
			_glyphs.hide()
		return
	_camera = camera
	var viewport: Rect2 = camera.get_viewport().get_visible_rect()
	_screen = viewport.grow(-8.0)
	# У ортографической камеры масштаб одинаков на любой глубине.
	_pixels = viewport.size.y / camera.size
	_occupied.clear()
	# Реплика уже привязана к говорящему или к волне звука в текущем кадре.
	if is_instance_valid(speech) and speech.is_visible_in_tree() and not speech.text.is_empty():
		_occupied.append(speech.get_global_rect())
	_occupied.append_array(line_rects(lines))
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
	var target: Rect2
	var wounds: int = 0
	_glyph_rows = []
	var combat: Dictionary = WorldState.combat if not WorldState.combat.is_empty() else WorldState.quiet_combat
	var fighters: Dictionary = combat.get("units", {})
	for group: Dictionary in [people, units]:
		var fighter: bool = is_same(group, units)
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
			_place_glyphs(actor, bounds)
			if body == pointed:
				target = bounds
				var state: Dictionary = fighters.get(id, WorldState.npcs.get(id, {}))
				if str(state.get("out", "")) == "":
					wounds = int(state.get("wounds", 0)) if wordy or not Combat.is_noah_turn() else 0
				# Число ран передают сами знаки. Подпись оставляем для имени и усталости.
				if fighter and not Hud.debug:
					var title: String = str(state.get("name", ""))
					var fatigue: String = Combat.tier_word(id)
					(actor["label"] as Label3D).text = title if fatigue.is_empty() else title + "\n" + fatigue
			for label: Label3D in [actor["intent"], actor["label"]]:
				# Имена и состояния — при наведении. Отдельные значки и реплики остаются.
				label.visible = label == actor["intent"] or body == pointed and wordy or Hud.debug
				if not label.visible or label.text.is_empty():
					continue
				heads[label] = bounds
				if body == pointed:
					labels.push_front(label)
				else:
					labels.append(label)
	_show_glyphs(noah.get_parent() as Node3D)
	if wounds > 0:
		_show_wounds(noah.get_parent() as Node3D, target, wounds)
	elif is_instance_valid(_wounds):
		_wounds.hide()
	for label: Label3D in labels:
		_arrange(label, heads[label])
	for word: Label3D in _words:
		word.visible = viewport.has_point(camera.unproject_position(word.global_position))
		if word.visible:
			_arrange(word)


## Где на экране сами слова строк: узел шире текста, а текст посередине.
static func line_rects(block: Control) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not is_instance_valid(block) or not block.is_visible_in_tree():
		return out
	for row: Node in block.get_children():
		var words: Label = row as Label
		if words == null or not words.visible or words.text.is_empty():
			continue
		var rect: Rect2 = words.get_global_rect()
		var wide: float = words.get_theme_font("font").get_multiline_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
				words.get_theme_font_size("font_size")).x
		out.append(rect.grow_individual(minf(0.0, (wide - rect.size.x) * 0.5), 0, minf(0.0, (wide - rect.size.x) * 0.5), 0))
	return out


## Верх берём из текущей позы. При выпрямлении отступ нужен сразу,
## при наклоне возвращаем ряд плавно. Область попадания мыши не трогаем.
static func head_margin(top: float, head_y: float, pixels: float, previous: float, delta: float) -> float:
	var extra := maxf(0., (top - head_y) / pixels + .30)
	return maxf(extra, previous - 1.25 * delta)


## Ряд значков над головой (#109): состояния человека и намерение бойца. Подписи встают выше.
func _place_glyphs(actor: Dictionary, bounds: Rect2) -> void:
	var list: Array[Dictionary] = []
	for g: Variant in actor.get("glyphs", []):
		# Подробная реакция уже показана над этим человеком в EdgeMarks.
		if g["code"] == "alert" and actor.get("attention_visible", false):
			continue
		list.append(g as Dictionary)
	var intent: Dictionary = actor.get("intent_glyph", {})
	if not intent.is_empty():
		list.append(intent)
	if list.is_empty():
		return
	var size: float = float(UiArt.px("world"))
	if not intent.is_empty():
		size *= .83
		var fig := actor.get("figure") as PersonFigure
		var lift: float = .10
		if fig != null and fig._key == "goblin_chief":
			# Корона выше капсулы. Для удара заранее оставляем место и под дугу
			# тесака, чтобы знак не подпрыгивал при проходе клинка над головой.
			lift = .78 if intent.get("code") == UiArt.glyph_for("intents", "strike") else .32
		bounds = bounds.grow_individual(0., _pixels * lift, 0., 0.)
		if fig != null and is_instance_valid(fig.skeleton) and fig.skeleton.is_inside_tree():
			var sk := fig.skeleton
			var head := sk.find_bone("Head")
			if head >= 0:
				var at := sk.to_global(sk.get_bone_global_pose(head).origin)
				var height := _camera.unproject_position(at).y
				var margin := head_margin(bounds.position.y, height, _pixels,
						actor.get("glyph_lift", 0.), _camera.get_process_delta_time())
				actor["glyph_lift"] = margin
				bounds = bounds.grow_individual(0., _pixels * margin, 0., 0.)
	var row: Vector2 = Vector2(list.size() * (size + 6.0) - 6.0, size)
	var anchor: Vector2 = Vector2(bounds.get_center().x, bounds.position.y - GAP - size * 0.5)
	var rect: Rect2 = place(_screen, anchor, row + Vector2(4, 4), _occupied, bounds)
	_occupied.append(rect)
	_glyph_rows.append({"pos": rect.position + Vector2(2, 2), "size": size, "glyphs": list})


func hide_for_fall() -> void:
	if is_instance_valid(_glyphs):
		_glyphs.hide()
	if is_instance_valid(_wounds):
		_wounds.hide()
	for word: Label3D in _words:
		if is_instance_valid(word):
			word.hide()


func _show_glyphs(world: Node3D) -> void:
	if _glyph_rows.is_empty():
		if is_instance_valid(_glyphs):
			_glyphs.hide()
		return
	if not is_instance_valid(_glyphs):
		_glyphs = GlyphMarks.new()
		world.add_child(_glyphs)
		world.visibility_changed.connect(_glyphs.hide)
	_glyphs.show_rows(_glyph_rows)


func _show_wounds(world: Node3D, body: Rect2, wounds: int) -> void:
	Settings.load_once()
	var size: Vector2 = Vector2(16.0 + WoundMarks.spacing(Settings.wound_drops) * (wounds - 1), 22.0)
	var anchor: Vector2 = Vector2(body.get_center().x, body.end.y + 18.0)
	var rect: Rect2 = place(_screen, anchor, size, _occupied, body)
	if not is_instance_valid(_wounds):
		_wounds = WoundMarks.new()
		world.add_child(_wounds)
		# Node2D не наследует видимость родителя Node3D, например во сне.
		world.visibility_changed.connect(_wounds.hide)
	_wounds.show_at(rect, wounds, Settings.wound_drops)
	_occupied.append(rect)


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


# --- открытые методы (аудит В11): раскладка подписей вещей (FieldLayout) ---

## Прямоугольники на экране, уже занятые подписями людей.
func occupied_rects() -> Array[Rect2]:
	return _occupied


## Подписи разложены под эту камеру.
func laid_for(camera: Camera3D) -> bool:
	return _camera == camera


## Разложить подпись рядом с её телом.
func arrange(label: Label3D) -> void:
	_arrange(label)
