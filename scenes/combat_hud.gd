class_name CombatHud
extends Control
## Экранный интерфейс боя. Лента и подсказка принадлежат слою лагеря,
## полоса хода — Hud. Только читаем состояние боя и события показа.

const LINES: int = 3
const LINE_SECONDS: float = 7.0
const FONT_SIZE: int = 17
const INK: Color = Color(0.93, 0.9, 0.82)

var view: WorldView
var _label: Label
var _tip: PanelContainer
var _hover: Label
var _bar: ZoneBar
var _hover_key: String = ""
var _cursor: Label
## Урок начального боя (#215): строка Ноя и где цель и куда встать (только в пролог, в ход Ноя).
var _lesson: Label
var _lesson_target: Vector2i = DeathMark.NO_CELL
var _lesson_spot: Vector2i = DeathMark.NO_CELL
## Полоса хода (Hud): урок встаёт под ней, а не под неё (#337; ревью UX 17.12, N3).
var strip: Control
## [текст, сколько секунд осталось]
var _lines: Array[Array] = []


static func _text(font_size: int, color: Color = INK) -> Label:
	var label: Label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.04))
	label.add_theme_constant_override("outline_size", 4)
	return label


static func _panel(panel: PanelContainer) -> VBoxContainer:
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper: StyleBoxFlat = StyleBoxFlat.new()
	paper.bg_color = Color(0.075, 0.06, 0.055, 0.86)
	paper.set_content_margin_all(6)
	paper.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", paper)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 3)
	panel.add_child(column)
	return column


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label = _text(FONT_SIZE)
	_label.anchor_top = 0.34
	_label.anchor_bottom = 0.34
	_label.anchor_right = 0.38
	_label.offset_left = 16
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_label)
	_tip = PanelContainer.new()
	var column: VBoxContainer = _panel(_tip)
	add_child(_tip)
	_cursor = _text(15)
	column.add_child(_cursor)
	_hover = _text(15)
	_hover.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hover.custom_minimum_size.x = 340
	_hover.visible = false
	column.add_child(_hover)
	_bar = ZoneBar.new()
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_bar)
	_tip.minimum_size_changed.connect(_tip.reset_size)
	_tip.visible = false
	_lesson = _text(18, PrologueView.GOLD)
	_lesson.anchor_left = 0.25
	_lesson.anchor_right = 0.75
	_lesson.offset_top = 56
	_lesson.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lesson.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lesson.visible = false
	add_child(_lesson)


## Новая строка ленты. Пустую не берём; повтор подряд той же строки — тоже.
func push(text: String) -> void:
	if text == "" or (not _lines.is_empty() and str(_lines[-1][0]) == text):
		return
	_lines.append([text, LINE_SECONDS])
	while _lines.size() > LINES:
		_lines.remove_at(0)
	_redraw()


func clear() -> void:
	_lines.clear()
	_redraw()


## Строки ленты сейчас (для тестов).
func lines() -> Array[String]:
	var out: Array[String] = []
	for l: Array in _lines:
		out.append(str(l[0]))
	return out


## Время идёт только вне боя: в бою последние строки держатся, пока их не сменят новые.
func tick(delta: float, in_combat: bool) -> void:
	if in_combat or _lines.is_empty():
		return
	var changed: bool = false
	for l: Array in _lines:
		l[1] = float(l[1]) - delta
	while not _lines.is_empty() and float(_lines[0][1]) <= 0.0:
		_lines.remove_at(0)
		changed = true
	if changed:
		_redraw()


func _process(delta: float) -> void:
	tick(delta, not WorldState.combat.is_empty())
	_refresh_hover()
	_refresh_cursor()
	_refresh_lesson()


## Урок начального боя: строка Ноя сверху, кольцо на цели и на клетке, куда встать (фокус пролога в бою).
func _refresh_lesson() -> void:
	var lesson: Dictionary = {}
	if Prologue.active() and Combat.is_noah_turn() and not Combat.noah_turn_spent():
		lesson = CombatLessons.current()
	var target: Vector2i = DeathMark.NO_CELL
	var spot: Vector2i = DeathMark.NO_CELL
	if not lesson.is_empty():
		target = Combat.pos(WorldState.combat, str(lesson["target"]))
		spot = CombatLessons.spot()
	_lesson.visible = not lesson.is_empty()
	_lesson.text = str(lesson.get("thought", ""))
	if _lesson.visible and is_instance_valid(strip) and strip.is_visible_in_tree():
		_lesson.offset_top = strip.get_global_rect().end.y + 10.0
	if target != _lesson_target or spot != _lesson_spot or not lesson.is_empty():
		_lesson_target = target
		_lesson_spot = spot
		queue_redraw()


func _draw() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or _lesson_target == DeathMark.NO_CELL:
		return
	_ring(cam, _lesson_target, 26.0, 3.0)
	if _lesson_spot != DeathMark.NO_CELL and _lesson_spot != WorldState.noah_cell():
		_ring(cam, _lesson_spot, 18.0, 2.0)


func _ring(cam: Camera3D, cell: Vector2i, radius: float, width: float) -> void:
	var p: Vector3 = WorldView.cell_center(cell)
	if cam.is_position_behind(p):
		return
	var pulse: float = 0.75 + 0.25 * sin(float(Time.get_ticks_msec()) / 200.0)
	draw_arc(cam.unproject_position(p), radius * pulse, 0.0, TAU, 32, PrologueView.GOLD, width, true)


## Шаги и действие Ноя — у курсора (U15), в его ход.
static func cursor_words(cells: int, acted: bool) -> String:
	return "шагов %d · %s" % [cells, "действие потрачено" if acted else "действие есть"]


func _refresh_cursor() -> void:
	if not Combat.is_noah_turn() or (is_instance_valid(view) and view.is_playing()):
		_tip.visible = false
		return
	var acted: bool = bool(WorldState.combat["acted"])
	_cursor.text = cursor_words(Combat.noah_cells_left(), acted)
	_cursor.modulate = Color("ffb59a") if acted else Color("cbeab4")
	_tip.visible = _hover.visible or (is_instance_valid(view) and view.cells.hovering_move)
	if _tip.visible:
		_place_tip(get_viewport().get_mouse_position())


## Переносим подсказку целиком на другую сторону цели. У самой границы
## оставляем отступ и учитываем высоту описания и полосы при наведении.
func _place_tip(mouse: Vector2) -> void:
	var bounds: Vector2 = get_viewport_rect().size
	# Сверху полоса хода, снизу портрет, кнопки, вещи и повтор.
	var margin: Vector2 = Vector2(8, minf(_label.position.y, 210))
	var limit: Vector2 = (bounds - _tip.size - Vector2(8, 150)).max(margin)
	var gap: float = 20.0
	var camera: Camera3D = get_viewport().get_camera_3d()
	if _hover.visible and camera != null and camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
		gap = maxf(gap, ceilf(bounds.y / camera.size))
	var pos: Vector2 = mouse + Vector2(gap, 14)
	if pos.x > limit.x:
		pos.x = mouse.x - gap - _tip.size.x
	if pos.y > limit.y:
		pos.y = mouse.y - _tip.size.y - 14
	pos = pos.clamp(margin, limit)
	if not _label.text.is_empty() and _label.get_global_rect().intersects(Rect2(pos, _tip.size)):
		pos.y = minf(limit.y, _label.get_global_rect().end.y + 8)
	_tip.position = pos


## Что даст удар ножом с каждой стороны — словами (сектора удара, #4).
static func blow_words(pv: Dictionary) -> String:
	if pv.is_empty():
		return ""
	var words: Array[String] = ["не возьмёт", "рана", "две раны", "три раны"]
	var parts: Array[String] = []
	for side: String in ["front", "side", "back"]:
		parts.append("%s — %s" % [{"front": "спереди", "side": "сбоку", "back": "сзади"}[side],
				words[clampi(int(pv.get(side, 0)), 0, words.size() - 1)]])
	return "Нож вплотную: " + " · ".join(parts)


## Бросок ножа по бойцу словами (U14б): ширина полосы — та же, что в мини-игре.
static func throw_words(zone: float, sure: bool) -> String:
	if sure or zone < 0.0:
		return "Бросок: наверняка"
	if zone == 0.0:
		return "Бросок: нож не возьмёт"
	return "Бросок: полоса"


func _refresh_hover() -> void:
	var uid: String = view.sector_uid if is_instance_valid(view) and Combat.is_noah_turn() else ""
	# После смены хода вид сектора может ещё на кадр отставать от мира.
	if uid != "" and not WorldState.combat["units"].has(uid):
		uid = ""
	var zone: float = Combat.throw_zone(uid) if uid != "" else 0.0
	var key: String = "" if uid == "" else "%s:%s:%d" % [uid, zone, Combat.show_serial]
	if key == _hover_key:
		return
	_hover_key = key
	_hover.visible = uid != ""
	_bar.visible = uid != "" and zone > 0.0 and not Combat.sure_hit()
	if uid == "":
		return
	var texts: Array[String] = [blow_words(Combat.blow_preview(uid))]
	if Combat.can_target_throw(uid, "knife"):
		texts.append(throw_words(zone, Combat.sure_hit()))
		_bar.zone = zone
		_bar.precise = Combat.throw_zone(uid, "precise")
		_bar.queue_redraw()
	else:
		_bar.visible = false
	_hover.text = "\n".join(texts)


## Полоса броска до броска (U14б): вся шкала, зона попадания по центру и узкая «точная» внутри.
class ZoneBar extends Control:
	const WIDTH: float = 120.0
	const HEIGHT: float = 8.0
	var zone: float = 0.0
	var precise: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(WIDTH, HEIGHT)
		visible = false

	func _draw() -> void:
		draw_rect(Rect2(0, 0, WIDTH, HEIGHT), Color(0.1, 0.09, 0.08, 0.8))
		var w: float = WIDTH * clampf(zone, 0.0, 1.0)
		draw_rect(Rect2((WIDTH - w) * 0.5, 0, w, HEIGHT), Color(0.85, 0.75, 0.45))
		var p: float = WIDTH * clampf(precise, 0.0, 1.0)
		if p > 0.0:
			draw_rect(Rect2((WIDTH - p) * 0.5, 0, p, HEIGHT), Color(0.95, 0.5, 0.3))


## Выделяем ровно одного следующего участника, сохраняя порядок Combat.queue_view().
static func queue_bbcode(entries: Array[Dictionary]) -> String:
	var parts: Array[String] = []
	var next_marked: bool = false
	for entry: Dictionary in entries:
		var color: String = "#e8e2d0" if str(entry["side"]) == Combat.OURS else "#efa28c"
		var title: String = str(entry["name"]).replace("[", "[lb]")
		match str(entry["state"]):
			"done":
				parts.append("[color=#aba49a]%s[/color]" % title)
			"now":
				parts.append("[b][color=#ffdb88]▸ %s[/color][/b]" % title)
			_:
				var mark: String = "" if next_marked else "[b]Далее[/b]  "
				parts.append("%s[color=%s]%s[/color]" % [mark, color, title])
				next_marked = true
	return "   ·   ".join(parts)


## Все строки используют ширину одной колонки. При изменении окна Godot
## переносит текст и сдвигает строки ниже, даже если очередь не менялась.
class TurnStrip extends PanelContainer:
	const TurnPortraits = preload("res://scenes/turn_portraits.gd")
	var portraits: TurnPortraits
	var queue: RichTextLabel
	var status: Label
	var controls: Label
	var _asked: bool = false
	var _playing: bool = false
	var throwing: bool = false
	var _goal: String = ""
	var _goal_fight: Dictionary = {}
	var _paper: StyleBoxFlat
	var _ribbon: StyleBoxFlat = StyleBoxFlat.new()

	func _ready() -> void:
		anchor_left = 0.01
		anchor_right = 0.99
		position.y = 13
		# Контейнер сам растёт при переносе. При расширении окна убираем
		# освободившееся место, не меняя ширину, заданную якорями.
		minimum_size_changed.connect(func() -> void:
			offset_bottom = offset_top + get_combined_minimum_size().y)
		var column: VBoxContainer = CombatHud._panel(self)
		_paper = get_theme_stylebox("panel") as StyleBoxFlat
		_paper.draw_center = false
		column.add_theme_constant_override("separation", 5)
		portraits = TurnPortraits.new()
		column.add_child(portraits)
		queue = RichTextLabel.new()
		queue.bbcode_enabled = true
		queue.fit_content = true
		queue.scroll_active = false
		queue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		queue.mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue.add_theme_font_size_override("normal_font_size", 16)
		queue.add_theme_font_size_override("bold_font_size", 17)
		column.add_child(queue)
		status = CombatHud._text(15, Color("ffda9a"))
		_ribbon.bg_color = Color("1c140ede")
		_ribbon.set_content_margin_all(2)
		_ribbon.content_margin_left = 12
		_ribbon.content_margin_right = 12
		_ribbon.set_corner_radius_all(3)
		status.add_theme_stylebox_override("normal", _ribbon)
		status.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		controls = CombatHud._text(15)
		for line: Label in [status, controls]:
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			column.add_child(line)
		controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Head.noah_thought.connect(_remember_goal)
		visible = false

	## Запоминаем только произнесённую мысль, не раскрывая неизвестные цели.
	func _remember_goal(kind: String, words: String) -> void:
		if kind == "combat_goal":
			_goal = words
			_goal_fight = WorldState.combat

	func _input(event: InputEvent) -> void:
		if event is InputEventKey and event.keycode == KEY_ALT and not event.echo:
			_asked = event.pressed
			refresh(_playing)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _asked:
			_asked = false
			refresh(_playing)

	func refresh(playing: bool) -> void:
		_playing = playing
		var c: Dictionary = WorldState.combat
		visible = not c.is_empty()
		if not _goal.is_empty() and (not visible or not is_same(_goal_fight, c)):
			_goal = ""
			_goal_fight = {}
		if not visible:
			controls.text = ""
			return
		# В памятке по Alt можно прочесть сразу все имена, в том числе у похожих лиц.
		var entries: Array[Dictionary] = Combat.queue_view()
		if _paper.draw_center != _asked:
			_paper.draw_center = _asked
			_ribbon.draw_center = not _asked
			anchor_left = 0.14 if _asked else 0.01
			anchor_right = 1.0 - anchor_left
		# Пока нож летит, удерживаем предыдущие портреты и раны до попадания.
		portraits.visible = not _asked and (throwing and portraits.shown() > 0 or not playing and not entries.is_empty())
		queue.visible = not playing and _asked and not entries.is_empty()
		if portraits.visible and not throwing:
			portraits.refresh(entries)
		elif queue.visible:
			var centered: String = "[center]" + CombatHud.queue_bbcode(entries) + "[/center]"
			if queue.text != centered:
				queue.text = centered
		var phase: String = "Ной бросает нож" if throwing else "Ход остальных…"
		var own: bool = not playing and Combat.is_noah_turn()
		if not playing and Combat.is_grab():
			phase = "Тебя хватают — жми, когда метка в центре"
		elif not playing and Combat.holder() != "":
			phase = "Тебя держат (%s) — вырвись или, с навыком, бей держащего · Пробел — конец хода" % (
					"слабо" if Combat.grip() == "weak" else "крепко")
		elif own and Combat.noah_turn_spent():
			phase = "Ход потрачен — пробел: конец хода"
		elif own:
			phase = "Твой ход"
		var urgent: bool = not playing and (Combat.is_grab() or Combat.holder() != "" or Combat.noah_turn_spent())
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if urgent else TextServer.AUTOWRAP_OFF
		status.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if _asked else Control.SIZE_SHRINK_BEGIN
		if urgent:
			status.size_flags_horizontal = Control.SIZE_FILL
		if own and not urgent and not _asked:
			phase += "   ·   Alt — памятка"
		status.text = "Ход %d   ·   %s" % [int(c["turn"]), phase] if _asked else phase
		controls.visible = _asked
		var guide: String = "Клетка — шаг · Враг — удар или бросок · %s — точный · F — поворот телом · Пробел — конец хода" % OS.get_keycode_string(Settings.precise_keycode())
		if _asked and not _goal.is_empty():
			guide += "\n«%s»" % _goal
		controls.text = guide


func _redraw() -> void:
	_label.text = "\n".join(lines())
