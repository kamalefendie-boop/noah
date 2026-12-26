class_name SignTips
extends CanvasLayer
## Первое появление знака (#599): кольцо вокруг него и одна короткая строка. По одной за раз; повисела —
## выучена навсегда (Settings, не мир и не жизнь). Мышь не перехватывает. Слова обучения важнее: пока
## TutorialFocus ведёт взгляд, подсказки молчат.

const PREFIX: String = "sign:"
## Сколько секунд строка на экране; знак пропал раньше — выучена, если висела хотя бы ENOUGH.
const SECONDS: float = 6.0
const ENOUGH: float = 3.0
## Передышка между подсказками.
const GAP: float = 2.0
const WIDTH: float = 350.0
## Низ экрана с портретом и жизнью Ноя: строка встаёт над ним, а в лагере — ещё и над пером и повтором.
const PANEL_FIGHT: float = 136.0
const PANEL_CAMP: float = 196.0
const WORDS: Dictionary[String, String] = {
	"turn": "Круги — шаги, ромб — действие: удар, бросок или вещь.",
	"force": "Столбики — силы. Кончатся — Ной открыт: первый же удар убьёт.",
	"second": "Второй ромб: ещё одно действие — за силы.",
	"sprint": "Бирюзовый путь — рывок: лишние шаги за силы.",
	"rest": "Отдышаться: действие в обмен на силы. Без чужих глаз вернётся больше.",
	"end": "Линии — кто достанет Ноя. Зелёный знак — хватит сил увернуться, красный — нет.",
	"open": "Открыт: сейчас нож ранит сильнее и берёт броню.",
	"field": "Знак над вещью: щёлкни — Ной подойдёт и сделает. Кружки — кого накроет.",
	"queue": "Кто ходит дальше. Наведи — подсветится сам боец.",
	"feather": "Новая запись. Наведи — прочтёшь, щёлкни — откроется «Память».",
	"replay": "Повторить путь прошлой жизни. Кольцо — сколько времени на это осталось.",
	"forbidden": "Сюда нельзя: увидят — поймают.",
	"suspicious": "Если увидят здесь — насторожатся.",
	"watched": "Глаз на пути: в этом месте Ноя увидят.",
	"shade": "Тень: здесь Ноя хуже видно.",
	"hunt": "Этот человек ищет Ноя. Спрячься, убеги или откупись.",
	"eye": "Глаз — насколько хорошо Ноя видно.",
	"hunger": "Ной голоден: бежать не сможет.",
	"sleepy": "Ной хочет спать и видит ближе.",
}

## Что показано сейчас; пусто — ничего.
var key: String = ""
var _main: Node3D
var _seen_for: float = 0.0
var _rest: float = GAP
var _ring: Rect2
var _canvas: Control
var _plate: PanelContainer
var _label: Label


func _init(main: Node3D) -> void:
	_main = main
	layer = 3  # под словами обучения и показом смерти


func _ready() -> void:
	process_priority = 21  # после раскладки полосы и обучения
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_ring)
	add_child(_canvas)
	_plate = PanelContainer.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper: StyleBoxFlat = UiSigns.slot_box(UiSigns.GOLD).duplicate() as StyleBoxFlat
	paper.set_content_margin_all(10.0)
	_plate.add_theme_stylebox_override("panel", paper)
	_plate.hide()
	add_child(_plate)
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size.x = WIDTH
	_label.add_theme_font_override("font", Lettering.BOLD)
	_label.add_theme_color_override("font_color", UiSigns.PALE)
	_plate.add_child(_label)


## Сейчас на экране есть место и внимание для подсказки.
func available() -> bool:
	var hud: Hud = _main.get("_hud")
	var death: DeathShow = _main.get("_show")
	var pause: PauseMenu = _main.get("_pause")
	var view: WorldView = _main.get("_view")
	if not is_instance_valid(hud) or not is_instance_valid(view) or hud.is_modal() or hud.minigame.visible or Hud.debug \
			or death.blocking() or pause.visible or World.skipping or Replay.active or Clock.menu_open or Dialogues.is_open():
		return false
	var tutorial: TutorialFocus = _main.get("tutorial")
	return not (is_instance_valid(tutorial) and tutorial._rect.has_area()) \
			and (WorldState.combat.is_empty() or Combat.is_noah_turn() and not view.is_playing())


## Знаки на экране и где они: {ключ: место}. Порядок — кто раньше.
func signs() -> Dictionary[String, Rect2]:
	var out: Dictionary[String, Rect2] = {}
	if WorldState.combat.is_empty():
		_camp_signs(out)
	else:
		_fight_signs(out)
	return out


func _fight_signs(out: Dictionary[String, Rect2]) -> void:
	var panel: FightPanel = _main.get("fight_panel")
	var hud: Hud = _main.get("_hud")
	if not is_instance_valid(panel) or not panel.is_visible_in_tree():
		return
	# Рывок виден, только пока мышь на дальней клетке, — он первый.
	if int(panel.view.cells.forecast.get("dashes", 0)) > 0:
		out["sprint"] = panel.force_rect()
	# Линии видны, только пока мышь на «Конце хода».
	if not panel.warnings.threats.is_empty():
		_control(out, "end", hud.end_turn_btn)
	out["turn"] = panel.turn_rect(0)
	for at: Vector2 in panel.warnings.open_enemies():
		if not out.has("open"):
			out["open"] = Rect2(at - Vector2.ONE * 16.0, Vector2.ONE * 32.0)
	if FightPanel.second_state() == 2:
		out["second"] = panel.turn_rect(2)
	if CombatForce.left(WorldState.combat) < CombatForce.FULL:
		out["force"] = panel.force_rect()
		_control(out, "rest", hud.action_button("crest"))
	var camera: Camera3D = get_viewport().get_camera_3d()
	for fa: Dictionary in panel.view.cells.field:
		var at: Vector2 = camera.unproject_position(WorldView.cell_center(fa["cell"]) + Vector3.UP * 1.25)
		if not out.has("field") and _canvas.get_viewport_rect().grow_individual(-60, -90, -60, -150).has_point(at):
			out["field"] = Rect2(at - Vector2.ONE * 18.0, Vector2.ONE * 36.0)
	_control(out, "queue", hud.turn_strip.portraits)


func _camp_signs(out: Dictionary[String, Rect2]) -> void:
	var hunted: Rect2 = HuntMark.rect((_main.get("_edge_people") as EdgeMarks).marks)
	if hunted.has_area():
		out["hunt"] = hunted
	var places: Control = _main.get("_places")
	var trail: PackedVector2Array = places.get("_trail")
	if places.is_visible_in_tree() and not trail.is_empty():
		var levels: Array = Array(places.get("_levels"))
		var eye: int = levels.find(2) if levels.has(2) else levels.find(1)
		if eye >= 0:
			out["watched"] = Rect2(trail[eye] - Vector2.ONE * 14.0, Vector2.ONE * 28.0)
	if places.is_visible_in_tree() and str(places.get("_place_sign")) != "" and not trail.is_empty():
		var end: Vector2 = trail[-1] + Vector2(0, -38)
		var sign_key: String = str(places.get("_place_sign"))
		out["shade" if sign_key == "hide" else sign_key] = Rect2(end - Vector2.ONE * 18.0, Vector2.ONE * 36.0)
	_control(out, "feather", _main.get("feather"))
	_control(out, "replay", _main.get("_replay_hint"))
	if WorldState.sneak:
		_control(out, "eye", _main.get("_eye"))
	var bar: Control = _main.get("bar")
	if bar.is_visible_in_tree():
		var states: HBoxContainer = bar.get("_states")
		if Body.hungry():
			_state(out, "hunger", states, "food")
		if Body.tiredness() != Body.AWAKE:
			_state(out, "sleepy", states, "sleepy")


static func _control(out: Dictionary[String, Rect2], id: String, control: Control) -> void:
	if is_instance_valid(control) and control.is_visible_in_tree() and control.size.x > 0.0:
		out[id] = control.get_global_rect()


## Значок состояния в ряду у портрета.
static func _state(out: Dictionary[String, Rect2], id: String, row: HBoxContainer, icon: String) -> void:
	for c: Node in row.get_children():
		if c is TextureRect and (c as TextureRect).texture == UiSigns.tex(icon):
			_control(out, id, c as Control)


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	var shown: Dictionary[String, Rect2] = {}
	if available():
		shown = signs()
	if key != "" and not shown.has(key):
		_close(_seen_for >= ENOUGH)
	if key == "":
		_rest = maxf(0.0, _rest - delta)
		if _rest <= 0.0:
			for id: String in shown:
				if WORDS.has(id) and Settings.needs_hint(PREFIX + id):
					_open(id)
					break
	if key == "":
		return
	_seen_for += delta
	_ring = shown[key]
	_place()
	if _seen_for >= SECONDS:
		_close(true)


func _open(id: String) -> void:
	key = id
	_seen_for = 0.0
	_label.add_theme_font_size_override("font_size", Settings.reading_size(16))
	_label.text = WORDS[id]
	_plate.reset_size()
	_plate.show()


func _close(learned: bool) -> void:
	if learned:
		Settings.learned(PREFIX + key)
	key = ""
	_rest = GAP
	_plate.hide()
	_canvas.queue_redraw()


## Строка — над знаком, а у верхнего края — под ним.
func _place() -> void:
	var area: Vector2 = _canvas.get_viewport_rect().size
	_plate.reset_size()
	var box: Vector2 = _plate.size
	var at: Vector2 = Vector2(_ring.get_center().x - box.x * 0.5, _ring.position.y - box.y - 22.0)
	if _ring.position.y > area.y - PANEL_FIGHT:
		at.y = area.y - (PANEL_CAMP if WorldState.combat.is_empty() else PANEL_FIGHT) - box.y
	if at.y < 12.0:
		at.y = _ring.end.y + 22.0
	_plate.position = at.clamp(Vector2(12, 12), (area - box - Vector2(12, 12)).max(Vector2(12, 12)))
	var fade: float = clampf(minf(_seen_for / 0.25, (SECONDS - _seen_for) / 0.4), 0.0, 1.0)
	_plate.modulate.a = fade
	_canvas.modulate.a = fade
	_canvas.queue_redraw()


func _draw_ring() -> void:
	if key == "":
		return
	var frame: Rect2 = _ring.grow(5.0 + 2.0 * sin(_seen_for * 4.0))
	var line: StyleBoxFlat = StyleBoxFlat.new()
	line.draw_center = false
	line.border_color = UiSigns.GOLD
	line.set_border_width_all(2)
	line.set_corner_radius_all(int(minf(frame.size.x, frame.size.y) * 0.5))
	_canvas.draw_style_box(line, frame)
	var plate: Rect2 = _plate.get_rect()
	var above: bool = plate.end.y <= frame.position.y
	var x: float = clampf(frame.get_center().x, plate.position.x + 8.0, plate.end.x - 8.0)
	_canvas.draw_line(Vector2(x, plate.end.y if above else plate.position.y),
			Vector2(frame.get_center().x, frame.position.y if above else frame.end.y), Color(UiSigns.GOLD, 0.55), 2.0, true)
