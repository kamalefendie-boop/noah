extends Control
## Подписи и обрамление мирного кадра. Позы, портрет, время и состояния остаются у сцены.
const Ink = preload("ink.gd")

signal sneak_pressed

var _task: Label
var _caption: Label
var _time: Label
var _status: Label
var _light: Label
var _extra: Label
var _gear: Label
var _mode: Button
var _eye: Control
var _activity: Label
var _em: Font = Ink.font()


func setup(source: Label, eye: Control) -> void:
	_eye = eye
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Theme.new()
	theme.default_font = _em
	_caption = Ink.line(self, "П О Р У Ч Е Н И Е", 12, Ink.GOLD)
	_caption.position = Vector2(64, 20)
	_task = source
	_task.add_theme_font_override("font", _em)
	_task.add_theme_font_size_override("font_size", 19)
	_task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_task.mouse_filter = MOUSE_FILTER_STOP
	_task.position = Vector2(64, 40)
	_time = Ink.line(self, "", 16)
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time.set_anchors_preset(PRESET_TOP_RIGHT)
	_time.grow_horizontal = GROW_DIRECTION_BEGIN
	_time.size.x = 226
	_time.position = Vector2(size.x - 225, 67)
	var nameplate: Label = Ink.line(self, "Ной", 24)
	nameplate.set_anchors_preset(PRESET_BOTTOM_LEFT)
	nameplate.position = Vector2(131, size.y - 115)
	_status = Ink.line(self, "", 16)
	_light = Ink.line(self, "", 16)
	_extra = Ink.line(self, "", 15, Ink.GOLD)
	_gear = Ink.line(self, "", 16)
	for l: Label in [_status, _light, _extra, _gear]:
		l.set_anchors_preset(PRESET_BOTTOM_LEFT)
		l.mouse_filter = MOUSE_FILTER_STOP
	_status.position = Vector2(160, size.y - 72)
	_light.position = Vector2(160, size.y - 44)
	_extra.position = Vector2(131, size.y - 21)
	_gear.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gear.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_gear.clip_text = true
	_activity = Ink.line(self, "", 14, Ink.GOLD)
	_activity.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	_activity.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_activity.grow_horizontal = GROW_DIRECTION_BEGIN
	_activity.position = Vector2(size.x - 244, size.y - 80)
	_activity.size.x = 220
	for label: Label in [_activity, _extra]:
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.mouse_filter = MOUSE_FILTER_STOP
	_mode = Button.new()
	_mode.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	_mode.focus_mode = FOCUS_NONE
	Ink.style(_mode)
	_mode.add_theme_font_size_override("font_size", 17)
	_mode.pressed.connect(func() -> void: sneak_pressed.emit())
	add_child(_mode)
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	_task.size.x = clampf(size.x * 0.35, 240, 520)
	_gear.size = Vector2(clampf(size.x - 620, 180, 420), 31)
	_gear.position = Vector2((size.x - _gear.size.x) * 0.5, size.y - 55)
	_extra.size.x = maxf(120, _gear.position.x - 143)
	_mode.size = Vector2(154, 36)
	_mode.position = Vector2(size.x - 177, size.y - 57)
	queue_redraw()


func refresh(words: String) -> void:
	var task: String = _task.text.trim_prefix("Поручение: ")
	if task != _task.text:
		_task.text = task
		_task.size.y = 0
	if _caption.visible != (task != ""):
		_caption.visible = task != ""
		queue_redraw()
	_task.mouse_filter = MOUSE_FILTER_IGNORE if task.is_empty() else MOUSE_FILTER_STOP
	_time.text = words
	_status.text = "Без ран" if WorldState.noah_wounds == 0 else "Раны  " + Hud.wounds_text(WorldState.noah_wounds)
	var level: int = _eye.get("level")
	_light.text = "Спрятался" if level < 0 else ["В темноте", "В полумраке", "На свету"][level]
	var body: Array[String] = []
	for icon: String in [Combat.noah_tired_icon(), Body.hunger_icon(), Body.sleep_icon()]:
		if icon != "":
			body.append(icon)
	if WorldState.noah_poison > 0:
		body.append("Рана отравлена")
	_extra.text = " · ".join(body)
	_extra.tooltip_text = _extra.text
	var hands: String = str(WorldState.items["hands"])
	var pockets: Array[String] = []
	for item: Variant in WorldState.items["pockets"]:
		pockets.append(ArcData.item_name(str(item)))
	var contents: String = ", ".join(pockets) if not pockets.is_empty() else "Пусто"
	var carry: String = ArcData.item_name(hands) if hands != "" else "Руки свободны"
	carry = carry.left(1).to_upper() + carry.substr(1)
	var knives: int = int(WorldState.items["knives"])
	_gear.text = "%s    /    %s    /    Ножи  %d" % [carry, contents, knives]
	_gear.tooltip_text = "В руках — %s\nКарманы — %s\nНожи — %d" % [carry, contents, knives]
	var action: String = "Крадусь" if WorldState.sneak else "Красться"
	if Clock.speed > 1:
		action += "  ×%d" % Clock.speed
	_mode.text = action + ("   Ctrl" if Settings.needs_hint("Ctrl") else "")
	_mode.tooltip_text = "Ctrl — переключить скрытность"
	_mode.disabled = WorldState.noah_frozen()
	var doing: Array[String] = []
	if WorldState.hidden:
		doing.append("В укрытии")
	if WorldState.follow != "":
		doing.append("Слежу за целью")
	if WorldState.busy_action != "":
		doing.append(Actions.label_of(WorldState.busy_action))
	_activity.text = "  ·  ".join(doing)
	_activity.tooltip_text = _activity.text


func _draw() -> void:
	var h: float = size.y
	for i: int in range(72):
		var fade: float = pow(1.0 - float(i) / 72, 1.7)
		draw_rect(Rect2(0, i * 2, size.x, 2), Color(0.035, 0.035, 0.03, 0.75 * fade))
		draw_rect(Rect2(0, h - (i + 1) * 2.5, size.x, 2.5), Color(0.025, 0.03, 0.03, 0.97 * fade))
	var gold: Color = Ink.GOLD
	var faint: Color = Color("bf995476")
	draw_rect(Rect2(19, h - 124, 86, 106), Ink.INK)
	draw_rect(Rect2(19, h - 124, 86, 106), gold, false, 1)
	draw_rect(Rect2(16, h - 127, 92, 112), faint, false, 1)
	draw_line(Vector2(131, h - 80), Vector2(249, h - 80), faint)
	var p: Vector2 = Vector2(141, h - 62)
	draw_polyline(PackedVector2Array([p + Vector2(-8,-2), p + Vector2(-6,-6), p + Vector2(-3,-6), p + Vector2(0,-3), p + Vector2(3,-6), p + Vector2(6,-6), p + Vector2(8,-2), p + Vector2(0,7), p + Vector2(-8,-2)]), gold, 1.3, true)
	for y: float in [h - 57, h - 22]:
		draw_line(Vector2(_gear.position.x, y), Vector2(_gear.position.x + _gear.size.x, y), faint)
	var tray: Vector2 = Vector2(size.x * 0.5 - _em.get_string_size(_gear.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x * 0.5 - 23, h - 40)
	if tray.x > _gear.position.x + 10:
		draw_line(tray + Vector2(-10, 6), tray + Vector2(10, 6), gold, 1.2, true)
		draw_line(tray + Vector2(-9, -2), tray + Vector2(9, -2), gold, 1.2, true)
		draw_arc(tray + Vector2(0, -4), 8, 0.3, PI - 0.3, 24, gold, 1.3, true)
		for dx: int in [-3, 2]:
			draw_polyline(PackedVector2Array([tray + Vector2(dx,-5), tray + Vector2(dx-1,-7), tray + Vector2(dx+1,-10)]), gold, 1.0, true)
	if _caption.visible:
		draw_line(Vector2(32, 23), Vector2(32, 46), gold, 1.5, true)
		draw_polyline(PackedVector2Array([Vector2(32,23), Vector2(42,21), Vector2(52,24), Vector2(48,29), Vector2(52,34), Vector2(42,31), Vector2(32,33)]), gold, 1.4, true)
		draw_line(Vector2(194, 28), Vector2(262, 28), faint)
