class_name NoahFace
extends TextureRect
## Портрет Ноя в нижней полоске (вынесено из main.gd, #198): лицо по стадии и фантомной боли,
## полоска дела над портретом, знак «на грани», копилка (#120) и подсказка J. Щелчок — страница
## «Ной» в журнале. Вздрагивает от мысли группы со style.flinch (#123) и вспыхивает от раны. Только
## показ.

## Щелчок по лицу.
signal opened
## Щелчок по перу — страница «Люди».
signal people_opened

var busy_bar: ProgressBar
## Последнее предупреждение: знак на портрете, пока следующая смерть может довести до предела.
var edge_mark: Control
## Копилка у портрета (#120): очки — кружками, путь к следующему — четвертью круга.
var bank: Label
## Перо у портрета (#249): в «Людях» есть узнанное, которого игрок ещё не видел.
var feather: Feather
var _recognition: Tween
var _flinch: Tween
var _home: Vector2 = Vector2.ZERO
## Щелчок заберёт последние силы Ноя (#646): красная рамка заранее.
var warned: bool = false:
	set(on):
		if warned != on:
			warned = on
			queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size).grow(1), Color("e7c480"), false, 1)
	draw_rect(Rect2(Vector2.ZERO, size).grow(4), Color("795633"), false, 1)
	if warned:
		draw_rect(Rect2(Vector2.ZERO, size).grow(2.5), UiSigns.RED, false, 4)


func _init() -> void:
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = 14.0
	offset_top = -149.0
	offset_right = 122.0  # 108×135 — 4:5, как портреты
	offset_bottom = -14.0
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			opened.emit())
	busy_bar = ProgressBar.new()
	busy_bar.show_percentage = false
	busy_bar.max_value = 1.0
	busy_bar.step = 0.0
	busy_bar.position = Vector2(0, -12)
	busy_bar.size = Vector2(108, 7)
	busy_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	busy_bar.visible = false
	add_child(busy_bar)
	edge_mark = Portraits.edge_mark(0)
	edge_mark.visible = false
	add_child(edge_mark)
	bank = Label.new()
	bank.position = Vector2(2, -28)
	bank.add_theme_font_size_override("font_size", 18)
	bank.add_theme_color_override("font_color", Color(0.92, 0.78, 0.5))
	bank.mouse_filter = Control.MOUSE_FILTER_PASS
	bank.tooltip_text = "Копилка: кружок за бой с новым противником и за пережитое, ½ — если просто сбежал. На смерти — по карте навыка на кружок. Подробно — щелчок по лицу, «Ной»."
	add_child(bank)
	feather = Feather.new()
	feather.position = Vector2(84, -34)
	feather.visible = false
	feather.tooltip_text = "Узнал о людях новое. Щелчок — журнал, «Люди»."
	feather.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			people_opened.emit())
	add_child(feather)


## Лицо по стадии и боли, знак «на грани», копилка, оттенок дня (DayTasks.portrait_tint).
func show_state(day: DayTasks, pain: float, journal_noah_open: bool) -> void:
	var remembers: bool = _recognition != null and _recognition.is_running()
	texture = Portraits.texture("noah", DeathShow.noah_face(str(Growth.stage()["id"]), 1.0 if remembers else pain))
	edge_mark.visible = Growth.on_edge()
	bank.text = LifeWords.bank_marks(Head.skill_points, Growth.has_half())
	feather.visible = Faces.has_news()
	self_modulate = day.portrait_tint(DeathShow.phantom_tint(pain), edge_mark.visible,
			journal_noah_open, Time.get_ticks_msec() / 1000.0)


## Узнал убийцу. Меняется только выражение, без изменения состояния Ноя.
func recognize() -> void:
	if _recognition != null and _recognition.is_valid():
		_recognition.kill()
	_recognition = create_tween()
	_recognition.tween_interval(float(DeathTrace.data()["memory"]["recognize_s"]))


## Вздрагивает: вспышка оттенка и короткая дрожь (при «спокойном флешбеке» — только оттенок).
func flinch() -> void:
	if _flinch != null and _flinch.is_valid():
		_flinch.kill()
		position = _home
	_home = position
	modulate = Color(1.35, 0.82, 0.78)
	_flinch = create_tween()
	if not Settings.calm_flashback_on():
		for dx: float in [5.0, -4.0, 3.0, -2.0, 0.0]:
			_flinch.tween_property(self, "position", _home + Vector2(dx, -absf(dx) * 0.3), 0.05)
	_flinch.tween_property(self, "modulate", Color.WHITE, 0.45)


## Ною досталось в бою — лицо вспыхивает красным.
func flash() -> void:
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate", Color(1.0, 0.35, 0.3), 0.08)
	tw.tween_property(self, "modulate", Color.WHITE, 0.45)


## Перо: стержень и опахало штрихами, цвет копилки. Только показ.
class Feather:
	extends Control

	const INK: Color = Color(0.92, 0.78, 0.5)

	func _init() -> void:
		custom_minimum_size = Vector2(22, 26)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _draw() -> void:
		var tip: Vector2 = Vector2(4, 24)
		var top: Vector2 = Vector2(19, 2)
		draw_line(tip, top, INK, 1.6, true)
		for i: int in range(1, 7):
			var p: Vector2 = tip.lerp(top, 0.25 + 0.11 * i)
			draw_line(p, p + Vector2(-5, -2), INK, 1.2, true)
			draw_line(p, p + Vector2(2, 4), INK, 1.2, true)
