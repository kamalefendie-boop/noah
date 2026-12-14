extends Container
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
	var tint: Color = Color("80683f")
	_rule.draw_line(Vector2(0, c.y), c - Vector2(11, 0), tint)
	_rule.draw_line(c + Vector2(11, 0), Vector2(_rule.size.x, c.y), tint)
	_rule.draw_colored_polygon(PackedVector2Array([c + Vector2.UP * 4, c + Vector2.RIGHT * 4,
			c + Vector2.DOWN * 4, c + Vector2.LEFT * 4]), GOLD)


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


func _style(fill: Color, border: Color, top: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.border_width_bottom = 1
	style.content_margin_left = 37
	style.content_margin_right = 7
	style.content_margin_top = top
	style.content_margin_bottom = 10
	return style


func add_reply(index: int, option: Dictionary, tags: Array[String], action: Callable) -> void:
	var heard: bool = option.get("heard", false)
	var risky: bool = option.get("risky", false)
	if risky:
		tags.append("РИСКОВАННО")
	if heard:
		tags.append("УЖЕ СЛЫШАЛ")
	var emphasis: Color = WARNING if risky else GOLD
	var b: Button = Button.new()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 18)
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
		# Четыре пометки вместе могут оказаться шире строки даже до переноса ответа.
		if tags.size() == 4:
			caption.text = "  ·  ".join(tags.slice(0, 2)) + "\n" + "  ·  ".join(tags.slice(2))
		top = 48 if tags.size() == 4 else 27
	b.add_theme_stylebox_override("normal", _style(BACKGROUND, Color("443b29"), top))
	b.add_theme_stylebox_override("hover", _style(HOVER, emphasis, top))
	b.add_theme_stylebox_override("pressed", _style(HOVER, emphasis, top))
	var focus: StyleBoxFlat = _style(Color.TRANSPARENT, emphasis, top)
	focus.set_border_width_all(1)
	b.add_theme_stylebox_override("focus", focus)
	b.text = str(option["text"])
	if option.get("impossible", false):
		b.text += "  — спросит, откуда знаю"
	if str(option.get("prev", "")) != "":
		b.text += "  [в прошлый раз: %s — пробел]" % option["prev"]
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
	b.accessibility_name = " ".join([badge.text, ", ".join(tags), b.text])
	b.pressed.connect(action)
	choices.add_child(b)
