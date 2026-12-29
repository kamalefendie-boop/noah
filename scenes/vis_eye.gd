class_name VisEye
extends Control
## Свет и укрытие у портрета (скрытность; вынесено из main.gd, #198): 2 — светло, 1 — полумрак,
## 0 — темно, -1 — замер или спрятался (видно только вплотную). Ной крадётся — два следа рядом.
## При заполненном ряде действий глаз даёт спрятаться и выйти из укрытия без шага.

signal cover_pressed(id: String)

var _action: String = ""

var level: int = 2
var sneaking: bool = false
var _ticks: int = 0
var _urgent: bool = false
var _debt: bool = false
var _status: String = ""
var _last: Array = []


func show_standing(who: String) -> void:
	var key: Array = [WorldState.step, who, Head.life, WorldState.npcs.size()]
	if _last == key or WorldState.npcs.is_empty():
		return
	_last = key
	var lines: Array[String] = []
	_ticks = 0
	_urgent = Catches.is_outcast()
	if _urgent:
		lines.append("Изгой")
	if Catches.is_liar():
		lines.append("Лжец")
	if WorldState.npcs.has(who) and ArcData.npcs().has(who):
		var record: Dictionary = Catches.standing_with(who)
		_ticks = record.catches
		if record.next == "flog":
			_urgent = true
			lines.append("Следующая поимка — порка")
	var debts: Array[Dictionary] = Catches.debts()
	_debt = not debts.is_empty()
	for debt: Dictionary in debts:
		_urgent = _urgent or int(debt.until) < 0
		var due: String = "срок вышел" if int(debt.until) < 0 else "%d мин." % ceili(float(debt.left) / Clock.STEPS_PER_MINUTE)
		lines.append("Долг · %s · %s" % [ArcData.npc_name(debt.who), due])
	_status = "\n".join(lines)
	_refresh_hint()


func set_level(l: int, sneak: bool, action: String = "") -> void:
	if l == level and sneak == sneaking and _action == action:
		return
	level = l
	sneaking = sneak
	_action = action
	mouse_default_cursor_shape = CURSOR_ARROW if _action.is_empty() else CURSOR_POINTING_HAND
	_refresh_hint()


func _gui_input(event: InputEvent) -> void:
	if not _action.is_empty() and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		cover_pressed.emit(_action)


func _refresh_hint() -> void:
	tooltip_text = "Освещение · " + (["темно", "полумрак", "светло"][level] if level >= 0 else "замер — только вплотную")
	if not _action.is_empty():
		var label := "Выйти из укрытия" if _action == "b:unhide" else "Спрятаться"
		tooltip_text = label + " · щелчок по глазу\n" + tooltip_text
	if sneaking:
		tooltip_text += "\nНой крадётся"
	if not _status.is_empty():
		tooltip_text += "\n" + _status
	queue_redraw()


func tracks_rect() -> Rect2:
	if not sneaking:
		return Rect2()
	# У компактного глаза справа начинается подпись освещения.
	var box: Vector2 = Vector2(14, 16)
	var x: float = -box.x - 4.0 if size.x < box.x * 2.0 else size.x + 4.0
	return Rect2(Vector2(x, floorf((size.y - box.y) * 0.5)), box)


func _draw() -> void:
	var c: Vector2 = size / 2.0
	var w: float = size.x / 2.0 - 2.0
	var h: float = size.y / 2.0 - 2.0
	var ink: Color = Color(0.9, 0.82, 0.6)
	var tint: Color = Color("ef826c") if _urgent else ink
	var origin := Vector2(-11, -9)
	if _debt:
		draw_polyline(PackedVector2Array([origin + Vector2(-5,-6), origin + Vector2(5,-6),
				origin + Vector2(-5,6), origin + Vector2(5,6), origin + Vector2(-5,-6)]), tint, 1.8, true)
	for i: int in mini(_ticks, 5):
		var a := Vector2(2. + i * 4., -4.)
		draw_line(a, a + Vector2(2., -7.), tint, 1.8, true)
	if _urgent or (not _debt and not _status.is_empty()):
		draw_circle(Vector2(size.x + 4., -6.), 3., tint, true, -1., true)
	# Два следа у глазка остаются и когда Ной замер.
	var tracks: Rect2 = tracks_rect()
	if tracks.has_area():
		for offset: Vector2 in [Vector2(3, 5), Vector2(10, 1)]:
			var foot: Vector2 = tracks.position + offset
			draw_line(foot, foot + Vector2(0, 5), ink, 4.0, true)
			draw_circle(foot + Vector2(0, 8), 1.7, ink)
	if not _action.is_empty():
		draw_arc(c, h + 2., PI, TAU, 20, ink, 1.5, true)
	if level < 0:
		draw_line(c - Vector2(w, 0), c + Vector2(w, 0), ink, 2.0)  # закрытый глаз
		for i: int in range(-2, 3):
			draw_line(c + Vector2(w * 0.4 * float(i), 0), c + Vector2(w * 0.45 * float(i), h * 0.6), ink, 1.5)
		return
	var radius: float = minf(w, h)
	if level == 2:
		draw_circle(c, radius * 0.54, ink)
		for i: int in 8:
			var ray: Vector2 = Vector2.RIGHT.rotated(TAU * i / 8.0)
			draw_line(c + ray * radius * 0.75, c + ray * radius * 1.15, ink, 1.5, true)
	else:
		draw_circle(c, radius, ink)
		draw_circle(c + Vector2(radius * (0.8 if level == 1 else 0.46), -2), radius, Color("271f18"))
