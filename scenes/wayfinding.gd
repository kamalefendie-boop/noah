class_name Wayfinding
extends RefCounted
## Подсказки на местности. Расчёты получают данные показа и не меняют мир или знания Ноя.


## Прямоугольник в клетках годится и для контура на земле, и для проекции на экран.
static func errand_area(state: Dictionary, errand: Dictionary, zone_rects: Dictionary) -> Rect2i:
	if state.get("status") != "active" or errand.is_empty() or state.get("id") != errand.get("id"):
		return Rect2i()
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
			"object":
				return "object:" + target
	if id.begins_with("b:"):
		var parts: PackedStringArray = id.split(":", true, 2)
		if parts.size() == 3 and parts[1] in ["follow", "wounds", "pay", "bribe", "stab", "attack"]:
			return "npc:" + parts[2]
	return ""


## Опорная точка — над видимым говорящим или у волны звука, если его не видно.
## После переноса длинной строки используем фактический размер блока текста.
static func speech_position(anchor: Vector2, size: Vector2, frame: Rect2) -> Vector2:
	var p: Vector2 = anchor - Vector2(size.x * 0.5, size.y)
	if p.y < frame.position.y:
		p.y = anchor.y
	return p.clamp(frame.position, (frame.end - size).max(frame.position))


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
