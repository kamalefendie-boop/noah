class_name ReplayChip
extends PanelContainer
## «Повторить путь» знаком (#581): стрелка по кругу и клавиша, кольцо тает вместе со временем на повтор.
## Слова (text) — в подсказке. Только показ, щелчок ловит сцена.
const SIDE: float = 36.0

## Прежняя строка целиком: идёт в подсказку.
var text: String = "":
	set(value):
		text = value
		_retell()
## Чем это полезно — второй строкой подсказки.
var about: String = "":
	set(value):
		about = value
		_retell()
var _ring: Control
var _key: Label
var _fight: TextureRect
var _fight_key: Label
var _count: Label
var _left: float = 1.0
var _running: bool = false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	add_theme_stylebox_override("panel", UiSigns.slot_box(Color("8c6b3c")))
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 7)
	add_child(row)
	_ring = Control.new()
	_ring.mouse_filter = MOUSE_FILTER_IGNORE
	_ring.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ring.custom_minimum_size = Vector2.ONE * SIDE
	_ring.draw.connect(_draw_ring)
	row.add_child(_ring)
	_key = UiSigns.cap("R")
	row.add_child(_key)
	_fight = TextureRect.new()
	_fight.texture = UiSigns.tex("strike")
	_fight.modulate = UiSigns.PALE
	_fight.custom_minimum_size = Vector2(24, SIDE)
	_fight.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fight.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_fight.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_fight.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(_fight)
	_fight_key = UiSigns.cap("⇧R")
	row.add_child(_fight_key)
	_count = Label.new()
	_count.mouse_filter = MOUSE_FILTER_IGNORE
	_count.add_theme_font_override("font", Lettering.BOLD)
	_count.add_theme_color_override("font_color", UiSigns.GOLD)
	row.add_child(_count)


## left — доля времени, что ещё можно повторить; fight — есть бой, к которому можно сразу.
func offer(left: float, fight: bool, waiting: bool) -> void:
	_left = clampf(left, 0.0, 1.0)
	_running = false
	_key.show()
	_fight.visible = fight
	_fight_key.visible = fight
	_count.hide()
	modulate.a = 0.6 if waiting else 1.0  # сперва карта, потом повтор
	_ring.queue_redraw()


## Повтор идёт: turn — ход боя, 0 — путь.
func running(turn: int) -> void:
	_running = true
	_key.hide()
	_fight.hide()
	_fight_key.hide()
	_count.visible = turn > 0
	_count.text = str(turn)
	modulate.a = 1.0


func _retell() -> void:
	tooltip_text = text if about == "" else text + "\n" + about


func _process(_delta: float) -> void:
	if _running and is_visible_in_tree():
		_ring.queue_redraw()


func _draw_ring() -> void:
	var at: Vector2 = _ring.size * 0.5
	var turn: float = float(Time.get_ticks_msec()) / 500.0 if _running else 0.0
	_ring.draw_arc(at, SIDE * 0.46, 0, TAU, 40, Color(UiSigns.PALE, 0.18), 3.0, true)
	if _running:
		_ring.draw_arc(at, SIDE * 0.46, turn, turn + 1.6, 20, UiSigns.GOLD, 3.0, true)
	elif _left > 0.0:
		_ring.draw_arc(at, SIDE * 0.46, -PI / 2.0, -PI / 2.0 + TAU * _left, 40, UiSigns.RED if _left < 0.2 else UiSigns.GOLD, 3.0, true)
	UiSigns.draw(_ring, "loop", at, SIDE * 0.58, UiSigns.PALE)
