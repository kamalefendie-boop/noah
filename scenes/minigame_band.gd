class_name MinigameBand
extends PanelContainer
## Полоса мини-игры (вынесено из hud.gd, #198): бросок, хватка и доза. Стрелка ходит ровно, игрок
## останавливает (пробел или клик); результат — командой мира через сигнал. Только интерфейс: время
## мира на полосе стоит (LoopManager.open_strip / close_strip).

## Команда мира: cthrow:…, cgrab:…, action:<доза>.
signal command(cmd: String)
## Короткое сообщение игроку.
signal notice(text: String)

## Сколько секунд идёт стрелка дозы от нуля до конца при обычной скорости (Settings.needle_speed).
const POUR_SPAN: float = 12.0
## Замах перед стрелкой (U16): стрелка стоит у края столько секунд; нажатие в замахе не считается.
const WINDUP_THROW: float = 0.35
const WINDUP_GRAB: float = 0.5
## Сколько промахов броска подряд — и предложить «медленную стрелку» (U16; раз за запуск игры).
const MISSES_FOR_SLOW_HINT: int = 3
const WIDTH: float = 400.0

var label: Label
var bar: ColorRect
var zone_rect: ColorRect
var precise_rect: ColorRect
var lethal_rect: ColorRect
## Чем остановить — клавишей под полосой, а не строкой (#576): бледная в замахе, бьётся, когда пора.
var press: Label
var _leg: TextureRect
var marker: ColorRect
## Цель броска и часть тела.
var target: String = ""
var part: String = "body"
## Полоса идёт за хватку (щит из мяса), а не за бросок.
var grab: bool = false
## Полоса дозы (концепт, «Навыки» → «Доза»): какое действие сыплют; пусто — полоса броска/хватки.
var pour: String = ""
var zone: float = 0.0
var t: float = 0.0
var speed: float = 4.0
var opened_ms: int = 0
var throw_misses: int = 0
var slow_hint_given: bool = false


func _init() -> void:
	# Нижняя треть экрана, над кнопками боя: полоса не закрывает цель (#224, ревью UX 17.12).
	anchor_left = 0.3
	anchor_top = 0.64
	anchor_right = 0.7
	anchor_bottom = 0.78
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.08, 0.09, 0.94)
	sb.set_content_margin_all(14)
	sb.set_corner_radius_all(4)
	add_theme_stylebox_override("panel", sb)
	var mv: VBoxContainer = VBoxContainer.new()
	add_child(mv)
	label = Label.new()
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.visible = false
	mv.add_child(label)
	_leg = TextureRect.new()
	_leg.texture = UiSigns.tex("leg")
	_leg.modulate = UiSigns.PALE
	_leg.custom_minimum_size = Vector2(26, 26)
	_leg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_leg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_leg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_leg.visible = false
	mv.add_child(_leg)
	bar = ColorRect.new()
	# Ширина полосы та же, по которой расставлены зоны и вычисляется стоп.
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.color = Color(0.15, 0.15, 0.17)
	bar.custom_minimum_size = Vector2(0, 26)
	mv.add_child(bar)
	zone_rect = ColorRect.new()
	zone_rect.color = Color(0.6, 0.6, 0.55)
	bar.add_child(zone_rect)
	precise_rect = ColorRect.new()
	precise_rect.color = Color(0.95, 0.9, 0.6)
	bar.add_child(precise_rect)
	lethal_rect = ColorRect.new()
	lethal_rect.color = Color(0.55, 0.1, 0.1)
	lethal_rect.visible = false
	bar.add_child(lethal_rect)
	marker = ColorRect.new()
	marker.color = Color(1, 0.3, 0.25)
	bar.add_child(marker)
	press = UiSigns.cap("Space", 20)
	press.custom_minimum_size = Vector2(110, 28)
	press.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	press.tooltip_text = "Остановить: пробел или щелчок"
	mv.add_theme_constant_override("separation", 9)
	mv.add_child(press)
	visible = false


## Бросок или хватка. Стрелка ходит ровно: стресс только сужает полосу (это видно до броска),
## дрожь — только в анимации. Скорость — Settings.needle_speed() («медленная стрелка», F8), берётся
## на весь бросок.
func show_band(width: float) -> void:
	zone = width
	pour = ""
	t = -(WINDUP_GRAB if grab else WINDUP_THROW)
	speed = Settings.needle_speed()
	opened_ms = Time.get_ticks_msec()
	visible = true
	label.visible = false
	_leg.visible = not grab and part == "leg"
	press.modulate.a = 0.35
	marker.position = Vector2.ZERO
	marker.color = Color("ad9979")
	zone_rect.visible = true
	lethal_rect.visible = false
	bar.custom_minimum_size = Vector2(WIDTH, 26)
	zone_rect.position = Vector2(WIDTH * (0.5 - width / 2.0), 0)
	zone_rect.size = Vector2(WIDTH * width, 26)
	# Центр полосы нужен только хватке; точный бросок объявляется до броска.
	var pw: float = width * Combat.GRAB_CENTER_SHARE
	precise_rect.visible = grab
	precise_rect.position = Vector2(WIDTH * (0.5 - pw / 2.0), 0)
	precise_rect.size = Vector2(WIDTH * pw, 26)
	marker.size = Vector2(4, 26)


## Доза: Ной сыплет, стрелка идёт от нуля, игрок останавливает (пробел или клик). Деления —
## только с «Травами и ранами» 2 и когда сыплют одному человеку (Actions.dose_marks):
## в самый раз — светлое, много — жёлтое, слишком много — тёмно-красное. Дошла до конца — высыпал всё.
func start_pour(id: String) -> void:
	grab = false
	pour = id
	marker.color = Color("ff795d")
	t = 0.0
	speed = Settings.needle_speed() * Growth.pour_speed_factor()  # «Кухня»: за ступень медленнее
	LoopManager.open_strip("action:%s%s0" % [id, Actions.DOSE_SEP])
	opened_ms = Time.get_ticks_msec()
	visible = true
	var marks: Array = Actions.dose_marks(id)
	zone = 0.0
	_leg.visible = false
	label.visible = true
	label.text = "0%" if not marks.is_empty() else "?"  # без «Трав и ран» — сколько, не знаешь
	press.modulate.a = 1.0
	bar.custom_minimum_size = Vector2(WIDTH, 26)
	zone_rect.visible = not marks.is_empty()
	precise_rect.visible = not marks.is_empty()
	lethal_rect.visible = not marks.is_empty()
	if not marks.is_empty():
		var r: float = float(marks[0]) / 100.0
		var h: float = float(marks[1]) / 100.0
		var l: float = float(marks[2]) / 100.0
		zone = h - r
		zone_rect.position = Vector2(WIDTH * r, 0)
		zone_rect.size = Vector2(WIDTH * (h - r), 26)
		precise_rect.position = Vector2(WIDTH * h, 0)
		precise_rect.size = Vector2(WIDTH * (l - h), 26)
		lethal_rect.position = Vector2(WIDTH * l, 0)
		lethal_rect.size = Vector2(WIDTH * (1.0 - l), 26)
	marker.size = Vector2(4, 26)
	marker.position = Vector2(-2, 0)


func pour_pos() -> float:
	return clampf(t * speed / POUR_SPAN, 0.0, 1.0)


## След остановки исчезает сам. Управление миром и команда не ждут анимации.
func _show_stop() -> void:
	if not is_inside_tree() or not is_visible_in_tree():
		return
	var trace: ColorRect = ColorRect.new()
	trace.color = Color("1c1610eb")
	trace.mouse_filter = MOUSE_FILTER_IGNORE
	get_parent().add_child(trace)
	trace.position = bar.global_position
	trace.size = bar.size
	for rect: ColorRect in [zone_rect, precise_rect, lethal_rect, marker]:
		if rect.visible:
			var mark: ColorRect = ColorRect.new()
			mark.mouse_filter = MOUSE_FILTER_IGNORE
			mark.size = rect.size
			mark.position = rect.position
			mark.color = rect.color
			trace.add_child(mark)
	var fade: Tween = trace.create_tween()
	fade.tween_property(trace, "modulate:a", 0.0, 0.32).set_delay(0.18)
	fade.tween_callback(trace.queue_free)


func stop() -> void:
	if not visible or (pour == "" and t < 0.0):
		return  # в замахе нажатие не считается
	_show_stop()
	var elapsed_ms: int = Time.get_ticks_msec() - opened_ms
	visible = false
	LoopManager.close_strip()
	if pour != "":
		var dose: int = roundi(pour_pos() * 100.0)
		SessionLog.minigame("dose", zone, dose, 1, elapsed_ms)
		command.emit("action:%s%s%d" % [pour, Actions.DOSE_SEP, dose])
		pour = ""
		return
	var phase: float = t * speed
	var pass_number: int = floori(phase / PI) + 1
	var pos: float = 0.5 - 0.5 * cos(phase)
	var off: float = absf(pos - 0.5)
	if grab:
		var hold: String = "miss"
		if off <= zone * Combat.GRAB_CENTER_SHARE / 2.0:
			hold = "center"
		elif off <= zone / 2.0:
			hold = "band"
		SessionLog.minigame("grab", zone, hold, pass_number, elapsed_ms)
		command.emit("cgrab:" + hold)
		return
	# Промах по таймингу — обычный результат, как без мини-игры.
	var result: String = "hit" if zone > 0.0 and off <= zone / 2.0 else "miss"
	throw_misses = throw_misses + 1 if result == "miss" else 0
	if throw_misses >= MISSES_FOR_SLOW_HINT and not Settings.slow_needle and not slow_hint_given:
		slow_hint_given = true
		notice.emit("Не успеваешь за стрелкой? F8 — медленная стрелка (есть и в паузе)")
	SessionLog.minigame("throw", zone, result, pass_number, elapsed_ms)
	command.emit("cthrow:%s,%s,%s" % [target, part, result])


## Ход стрелки (вызывает Hud._process, чтобы порядок кадра не менялся).
func tick(delta: float) -> void:
	if not visible:
		return
	var winding: bool = t < 0.0
	t += delta
	if winding and t >= 0.0 and pour == "":
		marker.color = Color("ff795d")
	var w: float = bar.size.x
	if t >= 0.0:
		press.modulate.a = 0.75 + 0.25 * sin(t * 9.0)
	if pour != "":
		if zone_rect.visible:
			label.text = "%d%%" % roundi(pour_pos() * 100)
		marker.position = Vector2(pour_pos() * w - 2.0, 0)
		if pour_pos() >= 1.0:
			stop()  # высыпал всё
	else:
		# Стрелка стартует с края шкалы, а не из центра зоны (ревью Fable 11.12, П5).
		marker.position = Vector2((0.5 - 0.5 * cos(maxf(t, 0.0) * speed)) * w - 2.0, 0)
