class_name TutorialFocus
extends CanvasLayer
## Обучение на экране (решение автора 23.12.2026, #513): слова задачи в плашке и сведение взгляда к одной
## точке — рамка сходится к тому, что надо нажать, вокруг темнеет, рядом короткое слово. Дальше рамка
## тихо пульсирует, пока дело не сделано; топчется на месте — сведение повторяется. Цель за кадром —
## стрелка у края. Что показывать, решает Prologue; здесь только место на экране. Мышь не перехватывает.

const Ink = preload("res://scenes/exploration/ink.gd")
const Figures = preload("res://scenes/exploration/figures.gd")
const PersonMenu = preload("res://scenes/exploration/person_menu.gd")
const SHADE: Shader = preload("res://scenes/tutorial_focus.gdshader")

## Рамка сходится, темнота держится и уходит, секунды.
const CONVERGE: float = 0.45
const HOLD: float = 0.9
const RELEASE: float = 0.6
const DARK: float = 0.5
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
## Точка — строка списка: слово сбоку, чтобы не закрыть соседние строки.
var _row: bool = false
var _words: String = ""
var _task: String = ""
var _task_id: String = ""
var _done_left: float = 0.0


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
	if plate.visible and event is InputEventKey and event.keycode == KEY_TAB:
		if event.pressed and not event.echo:
			_go()
		get_viewport().set_input_as_handled()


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
		_off = false
		_key = ""
		_canvas.queue_redraw()
		return
	var shot: PrologueView = _shot()
	_update_plate(shot, delta)
	var busy: bool = _done_left > 0.0 or (not WorldState.combat.is_empty() and (_main.get("_view") as WorldView).is_playing())
	var point: Dictionary = {} if busy else shot.point
	_locate(point)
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
	_shade.visible = _rect.has_area() and not _calm(point) and _dark() > 0.0
	if _shade.visible:
		var frame: Rect2 = _frame()
		_paint.set_shader_parameter("screen", _shade.size)
		_paint.set_shader_parameter("window", Vector4(frame.get_center().x, frame.get_center().y, frame.size.x * 0.5, frame.size.y * 0.5))
		_paint.set_shader_parameter("round_by", _corner(frame))
		_paint.set_shader_parameter("strength", _dark())
	_canvas.queue_redraw()


## Между делами гуляй сколько хочешь: кнопка ожидания отмечена, но мир не темнеет. В разговоре тоже: читают.
func _calm(point: Dictionary) -> bool:
	return point.is_empty() or point["kind"] == "say" or _shot().lesson.is_empty() and WorldState.combat.is_empty()


## В бою — слабее: строку урока и очередь хода читают в то же время.
func _dark() -> float:
	var most: float = DARK if WorldState.combat.is_empty() else DARK * 0.65
	if _age < CONVERGE:
		return most * _age / CONVERGE
	return most * (1.0 - clampf((_age - CONVERGE - HOLD) / RELEASE, 0.0, 1.0))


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
			_row = _rect.has_area() and str(point["npc"]) != ""
			if not _rect.has_area() and str(point["npc"]) != "":
				_person(str(point["npc"]))
				_words = "Щёлкни по человеку"
		"person":
			_rect = _control_rect(_talk_row(str(point["npc"])))
			_row = _rect.has_area()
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
