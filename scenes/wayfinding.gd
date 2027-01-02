class_name Wayfinding
extends Control
## Подсказки на местности. Расчёты получают данные показа и не меняют мир или знания Ноя.


const GOLD: Color = Color("f3d187")
const INK: Color = Color("201b19")

var _outline: PackedVector2Array
var _labels: Array[Dictionary] = []
var _wave: Vector2
var _heard: bool = false
var _speaker_tip: Vector2
## Строки над кнопками — их реплика обходит (#514); ставит раскладка поля.
var lines: Control
## Плашки у верхнего края (поручение, солнце, очередь хода): реплика и волна звука встают под ними (#573).
var plates: Array[Rect2] = []
var _speech_rect: Rect2
var reserved: Array[Rect2] = []
var _hero_rect: Rect2
var _trail: PackedVector2Array
## Знак места у конца пути: запрет, подозрительное место или тень (#581).
var _place_sign: String = ""
var _levels: PackedInt32Array
var _path_key: Array = []
var _path: Array[Vector2i] = []
var warning: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Подписи привязаны к проекции мест, а не к клетке Ноя. За кадром их не дублируем. Название места под
## курсором не пишем (решение автора 23.12.2026, #503): оно ездило за мышью и ничего не решало.
func places(camera: Camera3D, _cell: Vector2i, all: bool, outline: Rect2i, hero: Node3D) -> void:
	_outline = zone_outline(outline, camera)
	_labels.clear()
	var feet: Vector2 = camera.unproject_position(hero.global_position)
	var head: Vector2 = camera.unproject_position(hero.global_position + Vector3.UP * 1.9)
	_hero_rect = Rect2(head, feet - head).grow_individual(24, 5, 24, 10)
	var zones: Dictionary = ArcData.zones()
	var rects: Dictionary = Rules.ctx()["zone_rects"]
	if all:
		for id: String in rects:
			var pos: Vector2 = camera.unproject_position(ground_center(rects[id]))
			var label: String = str(zones[id].get("label", ""))
			if not label.is_empty() and Rect2(Vector2.ZERO, size).has_point(pos):
				_labels.append({"text": label, "pos": pos})
	queue_redraw()


## Если собеседник пропал из вида, указываем только место услышанного звука.
func speech(line: Label, camera: Camera3D, speaker: Node3D, source: Vector2i, frame: Rect2) -> void:
	_speech_rect = Rect2()
	_heard = false
	if line.text.is_empty():
		return
	var anchor: Vector2
	if speaker != null:
		_speaker_tip = camera.unproject_position(speaker.global_position + Vector3.UP * 2.05)
	_heard = speaker == null or not Rect2(Vector2.ZERO, size).has_point(_speaker_tip)
	if not _heard:
		anchor = _speaker_tip - Vector2(0, 22)
	else:
		var origin: Vector3 = WorldView.cell_center(source)
		_wave = below_plates(Rect2(camera.unproject_position(origin).clamp(frame.position, frame.end), Vector2.ZERO).grow(12), plates).get_center()
		anchor = _wave - Vector2(0, 16)
	var font: Font = line.get_theme_font("font")
	var width: float = font.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, line.get_theme_font_size("font_size")).x
	line.size = Vector2(minf(ceilf(width) + 4.0, minf(400.0, frame.size.x)), 0.0)
	# Высоту спрашиваем у самой строки: общий минимум узла в этом кадре ещё от прежнего текста, и новая
	# реплика вспыхивала не на своём месте (#573).
	var box: Rect2 = Rect2(Vector2.ZERO, Vector2(line.size.x, line.get_minimum_size().y))
	line.size.y = box.size.y
	box.position = speech_position(anchor, box.size, frame)
	box = below_plates(box, plates)
	var tip: Vector2 = _wave if _heard else _speaker_tip
	if box.grow(10).has_point(tip):
		box.position.y = clampf(tip.y + 18, frame.position.y, maxf(frame.position.y, frame.end.y - box.size.y))
	box.position.y = above_lines(box, lines, frame)
	line.position = box.position
	_speech_rect = box


## Прямоугольник, заехавший на плашку у верхнего края, опускается под неё.
static func below_plates(box: Rect2, over: Array[Rect2]) -> Rect2:
	for plate: Rect2 in over:
		if plate.has_area() and box.intersects(plate):
			box.position.y = plate.end.y + 6.0
	return box


## Реплика не ложится на строки над кнопками («Запомнил: …», мысль Ноя): встаёт над ними (#514).
static func above_lines(box: Rect2, block: Control, frame: Rect2) -> float:
	if not is_instance_valid(block) or not block.is_visible_in_tree():
		return box.position.y
	for row: Node in block.get_children():
		if not (row is Label) or not (row as Label).visible or (row as Label).text.is_empty():
			continue
		var taken: Rect2 = block.get_global_rect()
		if box.grow_individual(0, 4, 0, 4).intersects(taken):
			return maxf(frame.position.y, taken.position.y - box.size.y - 6.0)
		break
	return box.position.y


## Как Body.move_command, сохраняем уже начатый переход. Сам мир не перемещаем.
static func sneak_path(cell: Vector2i) -> Array[Vector2i]:
	if not Grid.is_walkable(cell):
		return []
	var moving: bool = Occupancy.under_way(Occupancy.NOAH)
	var start: Vector2i = WorldState.path[0] if moving else WorldState.noah_cell()
	var route: Array[Vector2i] = Grid.astar.get_id_path(start, cell)
	if not moving and not route.is_empty():
		route.pop_front()
	return route


## Используем ту же маску, что рисует конусы видимых людей. Риск взгляда
## не означает поимку, а пустая маска не обещает безопасный путь.
func sneak_preview(camera: Camera3D, cell: Vector2i, sight: Dictionary[Vector2i, int]) -> void:
	_trail.clear()
	_levels.clear()
	_place_sign = ""
	warning = ""
	if not WorldState.sneak or not WorldState.combat.is_empty() or cell.x < 0:
		_path_key.clear()
		return
	var key: Array = [WorldState.noah_cell(), WorldState.path.front() if not WorldState.path.is_empty() else null, cell, Grid.astar]
	if key != _path_key:
		_path_key = key
		_path = sneak_path(cell)
	if _path.is_empty():
		return
	var level: int = 0
	for step: Vector2i in _path:
		_trail.append(camera.unproject_position(WorldView.cell_center(step)))
		var exposure: int = sight.get(step, 0)
		_levels.append(exposure)
		level = maxi(level, exposure)
	if level > 0:
		warning = "На виду · поймают" if level == 2 else "На виду · заметят"
		if _levels[-1] == 0:
			warning = "Путь на виду · поймают" if level == 2 else "Путь на виду · заметят"
	if level == 0 and Senses.light_at(cell) < Senses.BRIGHT:
		_place_sign = "hide"
		warning = "Замри в тени" if Head.skill_rank("stealth") > 0 else "В тени"
	var access: String = Perception.access_at(cell)
	if access in ["suspicious", "forbidden"]:
		_place_sign = access
		var zone: String = "Вход запрещён" if access == "forbidden" else "Подозрительное место"
		warning = zone if warning.is_empty() else warning + " · " + zone


func _draw_trail() -> void:
	if _trail.is_empty():
		return
	var scale_px: float = clampf(size.y / 900.0, 0.8, 1.4)
	var eye: int = _levels.find(2)
	if eye < 0:
		eye = _levels.find(1)
	for i: int in _trail.size():
		var p: Vector2 = _trail[i]
		var tint: Color = StealthOverlay.BORDERS[Perception.ACCESS_LEVELS[_levels[i]]]
		if i > 0:
			var d: Vector2 = _trail[i - 1].direction_to(p)
			if _trail[i - 1].distance_to(p) > 14.0 * scale_px:
				var a: Vector2 = _trail[i - 1] + d * 6.0 * scale_px
				var b: Vector2 = p - d * 6.0 * scale_px
				draw_dashed_line(a, b, INK, 3.6 * scale_px, 6.0 * scale_px, true, true)
				draw_dashed_line(a, b, tint, 1.6 * scale_px, 6.0 * scale_px, true, true)
		if i == _trail.size() - 1:
			draw_circle(p, 13.0 * scale_px, INK, false, 4.5 * scale_px, true)
			draw_circle(p, 13.0 * scale_px, tint, false, 1.8 * scale_px, true)
		if i == eye:
			var lid: PackedVector2Array = []
			for j: int in 25:
				var angle: float = j * TAU / 24.0
				var x: float = cos(angle)
				lid.append(p + Vector2(10.0 * x, 6.0 * sin(angle) * (1.0 - 0.43 * absf(x))) * scale_px)
			draw_colored_polygon(lid, INK)
			draw_polyline(lid, tint, 1.8 * scale_px, true)
			draw_circle(p, 3.0 * scale_px, tint, true, -1, true)
		else:
			draw_circle(p, 4.0 * scale_px, INK, true, -1, true)
			draw_circle(p, 2.5 * scale_px, tint, true, -1, true)


func _draw() -> void:
	_draw_trail()
	if _place_sign != "" and not _trail.is_empty():
		var unit: float = clampf(size.y / 900.0, 0.8, 1.4)
		var tint: Color = UiSigns.JADE if _place_sign == "hide" else (UiSigns.RED if _place_sign == "forbidden" else UiSigns.GOLD)
		UiSigns.stamp(self, "hide" if _place_sign == "hide" else "forbidden", _trail[-1] + Vector2(0, -38) * unit, 24.0 * unit, tint)
	if not _outline.is_empty():
		draw_polyline(_outline, INK, 4.0, true)
		draw_polyline(_outline, GOLD, 2.0, true)
	if _heard:
		for radius: float in [5.0, 10.0]:
			draw_arc(_wave, radius, 0.0, TAU, 24, GOLD, 1.5, true)
	elif _speech_rect.has_area():
		# У края текст сдвигается к центру. Указатель остаётся у нужной фигуры.
		var start: Vector2 = _speaker_tip.clamp(_speech_rect.position, _speech_rect.end)
		draw_line(start, _speaker_tip, INK, 4.0, true)
		draw_line(start, _speaker_tip, GOLD, 2.0, true)
		draw_circle(_speaker_tip, 3.0, GOLD)
	var font: Font = ThemeDB.fallback_font
	var placed: Array[Rect2] = [_hero_rect, _speech_rect]
	placed.append_array(reserved)
	if not _trail.is_empty():
		placed.append(Rect2(_trail[-1] - Vector2(21, 21), Vector2(42, 42)))
	var bounds: Rect2 = Rect2(Vector2(8, 52), size - Vector2(16, 165))
	for entry: Dictionary in _labels:
		var label: String = entry["text"]
		var dim: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
		var rect: Rect2 = label_rect(entry["pos"], dim, bounds, placed)
		if not rect.has_area():
			continue  # Общая подпись уступает место предмету.
		placed.append(rect)
		var baseline: Vector2 = rect.position + Vector2(0, font.get_ascent(16))
		draw_string_outline(font, baseline, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, INK)
		draw_string(font, baseline, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GOLD)


## Ищем свободную строку сначала рядом с местом. Не закрываем героя и реплику.
static func label_rect(anchor: Vector2, dim: Vector2, bounds: Rect2, placed: Array[Rect2]) -> Rect2:
	var pos: Vector2 = speech_position(anchor, dim, bounds)
	for i: int in range(1 + 2 * ceili(bounds.size.y / (dim.y + 3.0))):
		@warning_ignore("integer_division")
		var row: int = (i + 1) / 2 * (-1 if i % 2 else 1)
		var rect: Rect2 = Rect2(pos + Vector2(0, row * (dim.y + 3.0)), dim)
		if not bounds.encloses(rect):
			continue
		var free_row: bool = true
		for previous: Rect2 in placed:
			if rect.grow(2).intersects(previous):
				free_row = false
				break
		if free_row:
			return rect
	return Rect2()


## Прямоугольник в клетках годится и для контура на земле, и для проекции на экран.
static func errand_area(state: Dictionary, errand: Dictionary, zone_rects: Dictionary) -> Rect2i:
	if Troubles.place_zone() != "":
		return zone_rects.get(Troubles.place_zone(), Rect2i())  # велено прийти туда (#681)
	if state.get("status") != "active" or errand.is_empty() or state.get("id") != errand.get("id"):
		if Orders.caller() != "":
			return Rect2i(WorldState.person_cell(Orders.caller()), Vector2i.ONE)  # зовут — к тому, кто зовёт (#756)
		return zone_rects.get(Orders.place_zone(), Rect2i())  # велено — туда
	return zone_rects.get(errand.get("target", ""), Rect2i())


## Координаты границ клеток, без округления середины зоны чётной ширины.
static func ground_center(area: Rect2i) -> Vector3:
	var center: Vector2 = Rect2(area).get_center()
	return Vector3(center.x, 0.0, center.y)


## Как для слов о смерти: при равной площади остаётся первая зона из данных.
static func place_at(cell: Vector2i, zones: Dictionary, zone_rects: Dictionary) -> String:
	var best: String = ""
	var best_area: int = 0
	for id: Variant in zone_rects:
		var area: Rect2i = zone_rects[id]
		if not area.has_point(cell):
			continue
		var label: String = str(zones[id].get("label", ""))
		if not label.is_empty() and (best.is_empty() or area.get_area() < best_area):
			best = label
			best_area = area.get_area()
	return best


## Указатель попадает в край по лучу к цели. Начало луча — центр кадра камеры,
## даже если снизу оставлено больше места для интерфейса, чем сверху.
static func errand_mark(target: Vector2, center: Vector2, frame: Rect2) -> Dictionary:
	if not frame.has_point(center) or frame.has_point(target):
		return {}
	var delta: Vector2 = target - center
	var t: float = 1.0
	if delta.x != 0.0:
		var x: float = frame.end.x if delta.x > 0.0 else frame.position.x
		t = minf(t, (x - center.x) / delta.x)
	if delta.y != 0.0:
		var y: float = frame.end.y if delta.y > 0.0 else frame.position.y
		t = minf(t, (y - center.y) / delta.y)
	return {"pos": center + delta * t, "dir": delta.normalized(), "edge": true,
			"mark": "⚑", "alert": false, "enemy": false, "fill": 0.0}


## Связь задана в действии, а не в надписи на кнопке. Проверяем все открытые
## зацепки, включая свёрнутые в журнале.
static func has_lead(action: Dictionary, open_leads: Array[Dictionary]) -> bool:
	var code: String = str(action.get("lead", ""))
	if code.is_empty():
		return false
	for lead: Dictionary in open_leads:
		if lead.get("id") == code:
			return true
	return false


## Один ключ для подсветки в обе стороны. У развёрнутого действия берём именно
## его цель, а не общий код действия. Одинаковые коды человека и вещи различимы.
static func button_target(id: String, actions: Dictionary) -> String:
	var action: Dictionary = actions.get(id, {})
	var target: String = str(action.get("target", ""))
	if not target.is_empty():
		match action.get("kind"):
			"npc", "serve":
				return "npc:" + target
			"object", "zone":
				return str(action["kind"]) + ":" + target
	if id.begins_with("b:"):
		var parts: PackedStringArray = id.split(":", true, 2)
		if parts.size() == 3 and parts[1] in ["follow", "wounds", "pay", "bribe", "stab", "attack"]:
			return "npc:" + parts[2]
	return ""


## Опорная точка — над видимым говорящим или у волны звука, если его не видно.
## После переноса длинной строки используем фактический размер блока текста.
static func speech_position(anchor: Vector2, box: Vector2, frame: Rect2) -> Vector2:
	var p: Vector2 = anchor - Vector2(box.x * 0.5, box.y)
	if p.y < frame.position.y:
		p.y = anchor.y
	return p.clamp(frame.position, (frame.end - box).max(frame.position))


## Метка и линия на земле используют одну и ту же цель и текущую камеру.
static func project_errand(area: Rect2i, camera: Camera3D, frame: Rect2) -> Dictionary:
	if not area.has_area():
		return {}
	var target: Vector2 = camera.unproject_position(ground_center(area))
	return errand_mark(target, camera.get_viewport().get_visible_rect().get_center(), frame)


static func zone_outline(area: Rect2i, camera: Camera3D) -> PackedVector2Array:
	var line: PackedVector2Array = PackedVector2Array()
	if not area.has_area():
		return line
	var a: Vector2i = area.position
	var b: Vector2i = area.end
	for corner: Vector2i in [a, Vector2i(b.x, a.y), b, Vector2i(a.x, b.y), a]:
		line.append(camera.unproject_position(Vector3(corner.x, 0, corner.y)))
	return line
