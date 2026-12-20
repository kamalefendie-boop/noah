extends Container
const Print = preload("res://scenes/engraving.gd")
## Колонка разговора. При нехватке места история и ответы прокручиваются раздельно.
const PAPER: Color = Color("f6ebd5")
const GOLD: Color = Color("edc784")
const WARNING: Color = Color("ff9e80")
const HEARD_HEX: String = "#b8b3a9"
const HEARD: Color = Color(HEARD_HEX)
const BACKGROUND: Color = Color("1a1915")
const HOVER: Color = Color("383125")
const GAP: float = 14.0
const RULE: float = 25.0
const MIN_HISTORY: float = 84.0
## Сколько меток видно над ответом (#337).
const MAX_TAGS: int = 2

var head: HBoxContainer
var history: RichTextLabel
var choices: VBoxContainer
var scroll: ScrollContainer
var _rule: Control
var _font: Font
var _previous: Array[Dictionary] = []


func setup(header: HBoxContainer, text: RichTextLabel, options: VBoxContainer, font: Font) -> void:
	head = header
	history = text
	choices = options
	_font = font
	add_child(head)
	add_child(history)
	_rule = Control.new()
	_rule.mouse_filter = MOUSE_FILTER_IGNORE
	_rule.draw.connect(_draw_rule)
	_rule.resized.connect(_rule.queue_redraw)
	add_child(_rule)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	choices.size_flags_horizontal = SIZE_EXPAND_FILL
	choices.add_theme_constant_override("separation", 0)
	scroll.add_child(choices)
	choices.minimum_size_changed.connect(queue_sort)
	# После изменения ширины переносы пересчитываются позже самой рамки.
	history.get_v_scroll_bar().changed.connect(queue_sort)


func _draw_rule() -> void:
	var c: Vector2 = _rule.size * 0.5
	var gap: float = minf(c.x*0.65, 65.0)
	Print.rule(_rule, Vector2(3,c.y), c.x-gap-3)
	Print.rule(_rule, c + Vector2(gap,0), c.x-gap-3)
	Print.seal(_rule,c,gap*1.6,GOLD)


func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN or scroll == null:
		return
	var portrait: float = head.get_combined_minimum_size().y
	var room: float = maxf(0, size.y - portrait - GAP - RULE)
	var answers: float = minf(choices.get_combined_minimum_size().y, maxf(0, room - MIN_HISTORY))
	var lines: float = minf(history.get_content_height() + 2.0, room - answers)
	var top: float = portrait + GAP
	fit_child_in_rect(head, Rect2(0, 0, size.x, portrait))
	fit_child_in_rect(history, Rect2(0, top, size.x, lines))
	fit_child_in_rect(_rule, Rect2(0, top + lines, size.x, RULE))
	fit_child_in_rect(scroll, Rect2(0, top + lines + RULE, size.x, answers))
	queue_redraw()


func _draw() -> void:
	if scroll == null:
		return
	var available: float = size.y - scroll.get_rect().end.y
	if available < 106:
		return
	var w: float = minf(size.x * 0.85, available * 1.35)
	var p: Vector2 = Vector2(size.x * 0.5, size.y - available * 0.46)
	Print.seal(self, p, w, Color("d3a15e45"))
	Print.rule(self, Vector2(8, size.y-6), size.x - 16, Color("c6945291"))


## Обновление лагеря и подсказок не сбрасывает прокрутку, фокус или нажатие.
func update_text(text: String) -> void:
	if history.text == text:
		return
	history.text = text
	history.scroll_to_line(maxi(0, history.get_line_count() - 1))
	queue_sort()


func replace_options(options: Array[Dictionary]) -> bool:
	if _previous == options:
		return false
	_previous = options.duplicate(true)
	for child: Node in choices.get_children():
		choices.remove_child(child)
		child.queue_free()
	scroll.scroll_vertical = 0
	return true


func _style(fill: Color, border: Color, top: int, bottom: int = 10) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.border_width_bottom = 1
	style.content_margin_left = 37
	style.content_margin_right = 7
	style.content_margin_top = top
	style.content_margin_bottom = bottom
	return style


func add_reply(index: int, option: Dictionary, tags: Array[String], action: Callable) -> void:
	var heard: bool = option.get("heard", false)
	var risky: bool = option.get("risky", false)
	# Не больше двух меток на виду (#337; ревью UX 17.12, N15): «рискованно» — первой, «уже слышал» —
	# только цветом ответа. Все метки — в имени для чтения с экрана.
	var all_tags: Array[String] = tags.duplicate()
	if risky:
		tags.push_front("РИСКОВАННО")
		all_tags.push_front("РИСКОВАННО")
	if heard:
		all_tags.append("УЖЕ СЛЫШАЛ")
	tags = tags.slice(0, MAX_TAGS)
	var emphasis: Color = WARNING if risky else GOLD
	var b: Button = Button.new()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", Settings.reading_size(18))
	b.add_theme_color_override("font_color", HEARD if heard else PAPER)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", GOLD)
	var top: int = 10
	if not tags.is_empty():
		var caption: Label = Label.new()
		caption.mouse_filter = MOUSE_FILTER_IGNORE
		caption.text = "  ·  ".join(tags)
		caption.add_theme_font_size_override("font_size", 12)
		caption.add_theme_color_override("font_color", HEARD if heard and not risky else emphasis)
		caption.position = Vector2(37, 7)
		b.add_child(caption)
		top = 27
	var prev: String = str(option.get("prev", ""))
	var bottom: int = 30 if prev != "" else 10
	b.add_theme_stylebox_override("normal", _style(BACKGROUND, Color("443b29"), top, bottom))
	b.add_theme_stylebox_override("hover", _style(HOVER, emphasis, top, bottom))
	b.add_theme_stylebox_override("pressed", _style(HOVER, emphasis, top, bottom))
	var focus: StyleBoxFlat = _style(Color.TRANSPARENT, emphasis, top, bottom)
	focus.set_border_width_all(1)
	b.add_theme_stylebox_override("focus", focus)
	b.text = str(option["text"])
	if option.get("impossible", false):
		b.text += "  — спросит, откуда знаю"
	if prev != "":
		# «В прошлый раз» — отдельной тусклой строкой под ответом, не в тексте ответа.
		var last: Label = Label.new()
		last.mouse_filter = MOUSE_FILTER_IGNORE
		last.text = "в прошлый раз: %s — пробел" % prev
		last.add_theme_font_size_override("font_size", 13)
		last.add_theme_color_override("font_color", HEARD)
		last.set_anchors_preset(PRESET_BOTTOM_LEFT)
		last.offset_left = 37
		last.offset_top = -25
		last.offset_bottom = -7
		b.add_child(last)
	var badge: Label = Label.new()
	badge.text = str(index + 1)
	badge.mouse_filter = MOUSE_FILTER_IGNORE
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", 13)
	badge.add_theme_color_override("font_color", emphasis)
	var frame: StyleBoxFlat = StyleBoxFlat.new()
	frame.bg_color = Color("12110e")
	frame.border_color = Color("897047")
	frame.set_border_width_all(1)
	badge.add_theme_stylebox_override("normal", frame)
	badge.position = Vector2(4, 10)
	badge.size = Vector2(21, 21)
	b.add_child(badge)
	b.accessibility_name = " ".join([badge.text, ", ".join(all_tags), b.text] + (["в прошлый раз: " + prev] if prev != "" else []))
	b.pressed.connect(action)
	choices.add_child(b)
