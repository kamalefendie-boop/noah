class_name TutorialFocus
extends CanvasLayer
## Обучение на экране (решение автора 23.12.2026, #513): слова задачи в плашке и сведение взгляда к одной
## точке — рамка сходится к тому, что надо нажать, рядом короткое слово; топчется на месте — сведение
## повторяется. Цель за кадром — стрелка у края. Что показывать, решает Prologue; здесь только место.
##
## Замок (решение автора 26.12.2026, #700): пока ждём нажатия, всё, кроме этого места, тёмное, и нажать можно
## только туда; щелчок в окне делает само дело точки. Идёт дело или чужой ход — светло, но нажатий тоже нет.
## Подсказать нечего и ничего не происходит — ввод свободен: обучение не может запереть игрока. Esc — всегда.

const Ink = preload("res://scenes/exploration/ink.gd")
const Figures = preload("res://scenes/exploration/figures.gd")
const PersonMenu = preload("res://scenes/exploration/person_menu.gd")
const SHADE: Shader = preload("res://scenes/tutorial_focus.gdshader")

## Рамка сходится; темнота приходит и уходит, секунды.
const CONVERGE: float = 0.45
const RELEASE: float = 0.3
const DARK: float = 0.6
## Нажимать нечего, только посмотреть: темнеет лишь на столько секунд.
const GLANCE: float = 1.35
## Точка есть, а показать её негде, или точки нет и ничего не идёт: через столько секунд ввод свободен.
const LOST: float = 0.7
## Запас вокруг цели, в котором щелчок ещё считается, пиксели.
const REACH: float = 8.0
## С какого запаса вокруг цели рамка начинает сходиться, пиксели.
const FAR: float = 420.0
## Точка та же, а игрок ничего не делает столько секунд — показать ещё раз.
const REMIND: float = 9.0
const DONE_SECONDS: float = 0.8
const EDGE: float = 46.0

var plate: Button
## Цель за кадром: стрелка и кнопка «Показать» у края. В бою Tab занят лентой боя.
var edge: Button
var _shade: ColorRect
var _paint: ShaderMaterial
var _canvas: Control
var _main: Node3D
## Точка, к которой сейчас сведён взгляд, и сколько секунд назад это началось.
var _key: String = ""
var _age: float = 0.0
var _still: float = 0.0
var _here: Vector2i
## Где точка на экране; пусто — не видна.
var _rect: Rect2
var _ground: bool = false
var _off: bool = false
## Человек или его дело: на экране уже строка меню, а не сама фигура.
var _button_there: bool = false
## Точка — строка списка: слово сбоку, чтобы не закрыть соседние строки.
var _row: bool = false
var _words: String = ""
var _task: String = ""
var _task_id: String = ""
var _done_left: float = 0.0
var _point: Dictionary = {}
var _dark: float = 0.0
## Последнее окно: темнота уходит, а точки уже нет.
var _window: Rect2
## Сколько секунд нечего показать.
var _lost: float = 0.0


func _init(main: Node3D) -> void:
	_main = main
	layer = 4  # над панелями лагеря и строками, под показом смерти и паузой


func _ready() -> void:
	process_priority = 20  # после камеры, меню и раскладки подписей
	_paint = ShaderMaterial.new()
	_paint.shader = SHADE
	_shade = ColorRect.new()
	_shade.material = _paint
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_canvas.draw.connect(_draw_focus)
	plate = _button(19)
	plate.alignment = HORIZONTAL_ALIGNMENT_LEFT
	edge = _button(17)


func _button(font_size: int) -> Button:
	var b: Button = Button.new()
	b.focus_mode = Control.FOCUS_NONE
	Ink.style(b)
	b.add_theme_font_override("font", Ink.font())
	b.add_theme_font_size_override("font_size", font_size)
	b.pressed.connect(_go)
	b.hide()
	add_child(b)
	return b


func _shot() -> PrologueView:
	return PrologueView.shown


func _go() -> void:
	if _shot() != null:
		_shot().go()


func _input(event: InputEvent) -> void:
	if not locked():
		if plate.visible and event is InputEventKey and event.keycode == KEY_TAB:
			if event.pressed and not event.echo:
				_go()
			get_viewport().set_input_as_handled()
		return
	if not event.is_pressed() or not (event is InputEventKey or event is InputEventMouseButton):
		return  # мышь двигать можно, отпустить кнопку — тоже
	if event is InputEventKey:
		if _key_passes(event as InputEventKey):
			return
	elif _click_passes(event as InputEventMouseButton):
		return
	get_viewport().set_input_as_handled()


## Ввод сейчас только через точку внимания.
func locked() -> bool:
	var alone: bool = not WorldState.combat.is_empty() and CombatLessons.finished()  # дальше Ной дерётся сам
	return available() and not alone and _lost < LOST


## Куда можно нажать; пусто — сейчас никуда.
func window() -> Rect2:
	if _off:
		return edge.get_global_rect() if edge.visible else Rect2()
	return _rect


## Клавиша, которая делает то же, что точка. Esc — пауза — всегда.
func _key_passes(key: InputEventKey) -> bool:
	if key.keycode == KEY_ESCAPE:
		return true
	if key.echo or not window().has_area():
		return false
	if _off:
		if key.keycode == KEY_TAB:
			_go()
		return false
	match str(_point.get("kind", "")):
		"hud":
			return key.keycode == {"end_turn": KEY_SPACE, "sneak": KEY_CTRL, "wait": KEY_Z}[_point["id"]]
		"field":
			if key.keycode == KEY_F and _turning():
				_main.call("_submit", "cface:%d" % Rules.dir_towards(CombatGrid.noah(), _point["cell"]))
	return false


## Точка боя — враг, которого Ной не видит: сперва повернуться.
func _turning() -> bool:
	return _point.get("kind", "") == "field" and _point["id"] != "" and not Combat.noah_sees(str(_point["id"]))


## Кнопки интерфейса нажимаются сами. Щелчок по месту в мире делаем отсюда: с края окна он попал бы в соседнюю
## клетку, а над целью может лежать полоса или меню.
func _click_passes(click: InputEventMouseButton) -> bool:
	if click.button_index != MOUSE_BUTTON_LEFT or not window().has_area() or not window().grow(REACH).has_point(click.position):
		if click.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_age = 0.0  # мимо — рамка сходится ещё раз
		return false
	if _off or _on_control():
		return true
	var kind: String = str(_point["kind"])
	if kind in ["look", "turn"] or _turning():
		return false
	var menu: PersonMenu = _main.get("menu")
	if is_instance_valid(menu) and menu.visible:
		menu.close()
	if not WorldState.combat.is_empty():
		_press_field(click)
	elif kind == "cell":
		_walk(_point["cell"], click)
	else:
		var npc: String = str(_point["npc"])
		if menu.options(npc).is_empty():
			_walk(_point["cell"], click)  # далеко или не видно: сперва подойти
		else:
			_main.call("_open_person", npc, false)
	return false


## Точка — кнопка или строка, а не место в мире.
func _on_control() -> bool:
	return _point["kind"] in ["hud", "say"] or _point["kind"] in ["button", "person"] and _button_there


func _walk(cell: Vector2i, click: InputEventMouseButton) -> void:
	_main.call("_submit", "move:%d,%d%s" % [cell.x, cell.y, ",run" if click.shift_pressed or click.double_click else ""])


func _press_field(click: InputEventMouseButton) -> void:
	var cell: Vector2i = _point["cell"]
	if CombatDodge.is_asking():
		_main.call("_submit", "cdodge:%d,%d" % [cell.x, cell.y])
		return
	var hit: FigurePick = FigurePick.new(_main.get("_camera"), click.position, [] as Array[MeshInstance3D])
	hit.cell = CombatGrid.from_world(cell) if _point["kind"] == "cell" else cell
	_main.call("_click_hit", hit, false, "body")


## Обучение идёт, и поверх игры ничего не открыто.
func available() -> bool:
	var hud: Hud = _main.get("_hud")
	var death: DeathShow = _main.get("_show")
	var pause: PauseMenu = _main.get("_pause")
	if not Prologue.active() or _shot() == null or not is_instance_valid(hud) or not is_instance_valid(_main.get("_view")):
		return false
	return not hud.wants_pause() and not Catches.offer_open() and not death.blocking() and not pause.visible \
			and not World.skipping and not Replay.active and not Hud.debug


func _process(delta: float) -> void:
	if not available():
		plate.hide()
		edge.hide()
		_shade.hide()
		_rect = Rect2()
		_point = {}
		_dark = 0.0
		_lost = 0.0
		_off = false
		_key = ""
		_canvas.queue_redraw()
		return
	var shot: PrologueView = _shot()
	_update_plate(shot, delta)
	var busy: bool = _done_left > 0.0 or (not WorldState.combat.is_empty() and (_main.get("_view") as WorldView).is_playing())
	var point: Dictionary = {} if busy else shot.point
	_point = point
	_locate(point)
	if point.is_empty() and Dialogues.is_open():
		_choice()
	_lost = 0.0 if busy or _rect.has_area() or _running(shot) else _lost + delta
	edge.visible = _off and shot.can_go()
	edge.text = "Показать  ·  Tab" if WorldState.combat.is_empty() else "Показать"
	edge.reset_size()
	var key: String = "" if point.is_empty() else "%s:%s:%s" % [point["kind"], point["id"],
			"" if point["kind"] in ["person", "hud", "say", "look", "turn"] or not point.has("cell") or str(point.get("npc", "")) != "" else str(point["cell"])]
	var here: Vector2i = WorldState.noah_cell()
	_still = 0.0 if here != _here or key != _key or WorldState.busy_action != "" else _still + delta
	_here = here
	if key != _key or _still >= REMIND:
		_key = key
		_age = 0.0
		_still = 0.0
	else:
		_age += delta
	if _rect.has_area():
		_window = _frame()
	var wanted: bool = _rect.has_area() and WorldState.path.is_empty() and locked() \
			and (point.get("kind", "") != "look" or _age < GLANCE)
	_dark = move_toward(_dark, DARK if wanted else 0.0, delta * DARK / (CONVERGE if wanted else RELEASE))
	_shade.visible = _dark > 0.0
	if _shade.visible:
		_paint.set_shader_parameter("screen", _shade.size)
		_paint.set_shader_parameter("window", _halves(_window))
		_paint.set_shader_parameter("round_by", _corner(_window))
		_paint.set_shader_parameter("reading", _halves(_reading()))
		_paint.set_shader_parameter("strength", _dark)
	_canvas.queue_redraw()


## Что-то идёт само: ждём, нажимать нечего.
func _running(shot: PrologueView) -> bool:
	if not WorldState.combat.is_empty():
		return not Combat.waits_for_noah()
	return shot.showing() or WorldState.busy_action != "" or WorldState.wait_until >= 0 or WorldState.auto_errand \
			or not WorldState.path.is_empty() or Body.asleep() or WorldState.noah_frozen() \
			or shot.point.is_empty() and str(shot.lesson.get("hint", "-")) == ""


## Ответ любой: окно — все ответы разговора, без слова и рамки на одном.
func _choice() -> void:
	_rect = _control_rect((_main.get("_hud") as Hud).dialogue.options)
	_point = {"kind": "say", "id": ""}
	_words = ""


## Что при этом надо прочесть: разговор целиком, строка урока в бою, мысль Ноя, чужая реплика.
func _reading() -> Rect2:
	if Dialogues.is_open():
		return _control_rect((_main.get("_hud") as Hud).dialogue.body)
	var thought: Label = (_main.get("_combat_hud") as Node).get("_lesson")
	if is_instance_valid(thought) and thought.is_visible_in_tree():
		return _control_rect(thought).grow(6.0)
	for line: Label in [_main.get("_thought"), _main.get("_subtitle")]:
		if line.is_visible_in_tree() and line.text != "":
			return _text_rect(line).grow(10.0)
	return Rect2()


## Место самих слов: строка по центру шире своего текста.
static func _text_rect(line: Label) -> Rect2:
	var box: Rect2 = line.get_global_rect()
	var words: Vector2 = line.get_theme_font("font").get_multiline_string_size(line.text, HORIZONTAL_ALIGNMENT_CENTER,
			box.size.x, line.get_theme_font_size("font_size"))
	return box.grow_individual((words.x - box.size.x) * 0.5, 0.0, (words.x - box.size.x) * 0.5, 0.0)


static func _halves(box: Rect2) -> Vector4:
	return Vector4(box.get_center().x, box.get_center().y, box.size.x * 0.5, box.size.y * 0.5)


## Рамка в этот миг: издалека сходится к точке, потом чуть дышит.
func _frame() -> Rect2:
	var t: float = clampf(_age / CONVERGE, 0.0, 1.0)
	var out: float = FAR * pow(1.0 - t, 3.0)
	if t >= 1.0:
		out = 3.0 + 3.0 * sin((_age - CONVERGE) * 4.0)
	return (edge.get_global_rect() if _off else _rect).grow(out)


func _corner(frame: Rect2) -> float:
	return minf(frame.size.x, frame.size.y) * (0.5 if _ground else 0.18)


# --- плашка -----------------------------------------------------------------

func _update_plate(shot: PrologueView, delta: float) -> void:
	var lesson: Dictionary = shot.lesson
	var id: String = str(lesson.get("id", ""))
	if id != _task_id:
		if _task_id != "" and Prologue.is_done(_task_id):
			_done_left = DONE_SECONDS
			_say("✓  " + _task, Color("a8d68a"))
			Sfx.play("ui_quill")
		_task_id = id
	_done_left = maxf(0.0, _done_left - delta)
	plate.visible = WorldState.combat.is_empty() and not Dialogues.is_open()
	if _done_left > 0.0:
		return
	_task = Prologue.words(lesson)
	plate.visible = plate.visible and _task != ""
	_say(_task, Ink.PAPER)
	# Под поручением дня, если оно на экране.
	var errand: Label = _main.get("_errand_label")
	var under: bool = is_instance_valid(errand) and errand.is_visible_in_tree() and errand.text != ""
	plate.position = Vector2(14, maxf(16.0, errand.get_global_rect().end.y + 20.0) if under else 16.0)


func _say(text: String, color: Color) -> void:
	if plate.text != text:
		plate.text = text
		plate.reset_size()
	plate.add_theme_color_override("font_color", color)


# --- где это на экране --------------------------------------------------------

func _locate(point: Dictionary) -> void:
	_rect = Rect2()
	_ground = false
	_off = false
	_row = false
	_button_there = false
	_words = str(point.get("words", ""))
	if point.is_empty():
		return
	match str(point["kind"]):
		"hud":
			_rect = _control_rect(_hud_button(str(point["id"])))
		"say":
			_rect = _control_rect(_answer(str(point["id"])))
			_row = true
		"button":
			_rect = _control_rect(_action_button(str(point["id"]), str(point["npc"])))
			_button_there = _rect.has_area()
			_row = _button_there and str(point["npc"]) != ""
			if not _rect.has_area() and str(point["npc"]) != "":
				_person(str(point["npc"]))
				_words = "Щёлкни по человеку"
		"person":
			_rect = _control_rect(_talk_row(str(point["npc"])))
			_row = _rect.has_area()
			_button_there = _row
			if _row:
				_words = "Нажми"
			if not _rect.has_area():
				_person(str(point["npc"]))
		"field":
			if point["id"] != "":
				_figure_box(CombatGrid.center(point["cell"]))
			else:
				_spot(CombatGrid.center(point["cell"]), 0.45)
		"cell", "turn":
			_spot(WorldView.cell_center(point["cell"]), 0.75)
		"look":
			_spot(WorldView.cell_center(point["cell"]), 1.6)
	if _rect.has_area() and point["kind"] in ["cell", "field", "person", "look", "turn"]:
		# Под полосой Ноя внизу цель тоже не видна.
		_off = not _screen().grow_individual(-EDGE * 0.5, -EDGE * 0.5, -EDGE * 0.5, -112.0).has_point(_rect.get_center())


func _screen() -> Rect2:
	return _canvas.get_viewport_rect()


func _control_rect(control: Control) -> Rect2:
	return control.get_global_rect() if control != null and control.is_visible_in_tree() else Rect2()


func _hud_button(id: String) -> Control:
	if id == "end_turn":
		return (_main.get("_hud") as Hud).end_turn_btn
	var bar: Control = _main.get("bar")
	if not is_instance_valid(bar):
		return null
	return bar.get("wait_button") if id == "wait" else bar.get("_mode")


func _action_button(id: String, npc: String) -> Control:
	var hud: Hud = _main.get("_hud")
	var row: int = hud._buttons.find_custom(func(e: Dictionary) -> bool: return e["id"] == id)
	if row >= 0 and row < hud.buttons_box.get_child_count():
		return hud.buttons_box.get_child(row)
	return _menu_row(npc, func(entry: String) -> bool: return entry == id)


func _talk_row(npc: String) -> Control:
	return _menu_row(npc, func(entry: String) -> bool: return entry.begins_with("talk:"))


## Строка открытого меню человека.
func _menu_row(npc: String, wanted: Callable) -> Control:
	var menu: PersonMenu = _main.get("menu")
	if not is_instance_valid(menu) or not menu.visible or menu.target != npc:
		return null
	for i: int in range(menu.entries.size()):
		if wanted.call(str(menu.entries[i]["id"])):
			return menu._list.get_child(i + 1)
	return null


## Нужный ответ; в узле, где выбора нет, — единственный.
func _answer(id: String) -> Control:
	var dialogue: DialogueView = (_main.get("_hud") as Hud).dialogue
	var options: Array[Dictionary] = Dialogues.options()
	var shown: Array[Node] = dialogue.options.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	for i: int in range(mini(options.size(), shown.size())):
		if str(options[i]["id"]) == id or options.size() == 1:
			return shown[i] as Control
	return null


func _person(npc: String) -> void:
	var view: WorldView = _main.get("_view")
	var body: MeshInstance3D = Figures.figure(view, npc)
	if body != null and body.is_visible_in_tree():
		_figure_box(body.get_parent_node_3d().global_position)
	else:
		_spot(WorldView.cell_center(WorldState.person_cell(npc)), 0.75)


func _figure_box(feet: Vector3) -> void:
	var camera: Camera3D = _main.get("_camera")
	var low: Vector2 = camera.unproject_position(feet)
	var high: Vector2 = camera.unproject_position(feet + Vector3.UP * 1.85)
	var wide: float = maxf(44.0, absf(low.y - high.y) * 0.55)
	_rect = Rect2(low.x - wide * 0.5, high.y - 6.0, wide, low.y - high.y + 18.0)


## Круг на земле: камера смотрит под 50°, поэтому овал.
func _spot(at: Vector3, metres: float) -> void:
	var camera: Camera3D = _main.get("_camera")
	var reach: float = _screen().size.y / camera.size * metres
	var half: Vector2 = Vector2(reach, reach * 0.76)
	_rect = Rect2(camera.unproject_position(at) - half, half * 2.0)
	_ground = true


# --- рисунок ------------------------------------------------------------------

func _draw_focus() -> void:
	if not _rect.has_area():
		return
	if _off:
		_draw_edge()
		return
	var frame: Rect2 = _frame()
	var tone: Color = Color(PrologueView.GOLD, clampf(_age / 0.2, 0.0, 1.0))
	var line: PackedVector2Array = _outline(frame, _corner(frame))
	_canvas.draw_polyline(line, Color(0.06, 0.05, 0.04, 0.7 * tone.a), 6.0, true)
	_canvas.draw_polyline(line, tone, 2.5, true)
	if _age >= CONVERGE * 0.7 and _words != "":
		_draw_words(frame)


static func _outline(box: Rect2, corner: float) -> PackedVector2Array:
	var out: PackedVector2Array = []
	var r: Vector2 = Vector2.ONE * corner if corner < minf(box.size.x, box.size.y) * 0.45 else box.size * 0.5
	var centers: Array[Vector2] = [box.end - r, Vector2(box.position.x + r.x, box.end.y - r.y), box.position + r,
			Vector2(box.end.x - r.x, box.position.y + r.y)]
	for q: int in 4:
		for i: int in 13:
			out.append(centers[q] + Vector2.from_angle((q + i / 12.0) * PI * 0.5) * r)
	out.append(out[0])
	return out


## Слово и стрелка над точкой; наверху нет места — под ней.
func _draw_words(frame: Rect2) -> void:
	var font: Font = Ink.font()
	var wide: float = font.get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 26.0
	var bob: float = 4.0 * absf(sin(_age * 3.0))
	if _row:
		_draw_words_beside(frame, wide, bob)
		return
	# Клетка в бою — слово снизу: сверху обычно стоит сам враг.
	# Там же, под очередью хода, — строка урока: высоко стоящему врагу слово тоже пишем снизу.
	var fight: bool = not WorldState.combat.is_empty()
	var above: bool = frame.position.y > (190.0 if fight else 74.0) and not (_ground and fight)
	var tip: Vector2 = Vector2(frame.get_center().x, frame.position.y - 6.0 - bob if above else frame.end.y + 6.0 + bob)
	var way: float = -1.0 if above else 1.0
	_canvas.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-9, 12 * way), tip + Vector2(9, 12 * way)]), PrologueView.GOLD)
	_draw_label(Rect2(tip.x - wide * 0.5, tip.y + (-44.0 if above else 14.0), wide, 30.0))


## У строки списка: справа, а если там край экрана — слева.
func _draw_words_beside(frame: Rect2, wide: float, bob: float) -> void:
	var right: bool = frame.end.x + wide + 40.0 < _screen().end.x
	var way: float = 1.0 if right else -1.0
	var tip: Vector2 = Vector2((frame.end.x if right else frame.position.x) + way * (6.0 + bob), frame.get_center().y)
	_canvas.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(12 * way, -9), tip + Vector2(12 * way, 9)]), PrologueView.GOLD)
	_draw_label(Rect2(tip.x + (14.0 if right else -14.0 - wide), tip.y - 15.0, wide, 30.0))


func _draw_label(box: Rect2) -> void:
	box.position = box.position.clamp(Vector2(6, 6), _screen().end - box.size - Vector2(6, 6))
	_canvas.draw_rect(box, Color(Ink.INK, 0.92))
	_canvas.draw_rect(box, PrologueView.GOLD, false, 1.0)
	_canvas.draw_string(Ink.font(), box.position + Vector2(0, 21), _words, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 18, Ink.PAPER)


## Цель за кадром: стрелка у края в её сторону.
func _draw_edge() -> void:
	var screen: Rect2 = _screen()
	var area: Rect2 = screen.grow_individual(-EDGE, -EDGE, -EDGE, -EDGE - 110.0)  # снизу — полоса Ноя
	var middle: Vector2 = area.get_center()
	var way: Vector2 = (_rect.get_center() - middle).normalized()
	var reach: float = INF
	if absf(way.x) > 0.001:
		reach = minf(reach, area.size.x * 0.5 / absf(way.x))
	if absf(way.y) > 0.001:
		reach = minf(reach, area.size.y * 0.5 / absf(way.y))
	var at: Vector2 = middle + way * (reach - 6.0 * absf(sin(_age * 3.0)))
	var side: Vector2 = way.orthogonal()
	var arrow: PackedVector2Array = PackedVector2Array([at + way * 22.0, at - way * 12.0 + side * 16.0, at - way * 5.0, at - way * 12.0 - side * 16.0])
	_canvas.draw_polyline(arrow + PackedVector2Array([arrow[0]]), Color(0.06, 0.05, 0.04, 0.8), 6.0, true)
	_canvas.draw_colored_polygon(arrow, PrologueView.GOLD)
	edge.position = (at - way * 26.0 - edge.size * Vector2(0.5 + way.x * 0.5, 0.5 + way.y * 0.5)).clamp(Vector2(6, 6), screen.end - edge.size - Vector2(6, 6))
