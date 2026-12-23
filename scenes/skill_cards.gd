class_name SkillCards extends HBoxContainer
## Раздача меняет только переворачиваемую колонку: кнопки и фокус остальных остаются на месте.

const ART_WIDTH: float = 168.0
## Колонка шире рисунка: описание приёма помещается целиком (#514).
const COLUMN_WIDTH: float = 244.0
const ART_HEIGHT: float = ART_WIDTH * 610.0 / 400.0
const BUTTON_HEIGHT: float = 32.0

signal picked(index: int)

var _font: Font
var _make_art: Callable
var _revealed: int = 0
var _hovered: Column


## На высоком экране оставляем кнопки рядом с описаниями. Полоса R остаётся внизу окна.
static func fit_panel(panel: PanelContainer, available: Vector2) -> void:
	var anchors: Vector2 = Vector2(panel.anchor_right - panel.anchor_left,
			panel.anchor_bottom - panel.anchor_top)
	var inset: Vector2 = (available * anchors - Vector2(850.0, 660.0)).max(Vector2.ZERO) / 2.0
	panel.offset_left = inset.x
	panel.offset_right = -inset.x
	panel.offset_top = inset.y
	panel.offset_bottom = -inset.y


func setup(font: Font, make_art: Callable) -> void:
	_font = font
	_make_art = make_art
	alignment = BoxContainer.ALIGNMENT_CENTER
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 20)


func start_deal(count: int) -> void:
	_hovered = null
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_revealed = 0
	for index: int in range(count):
		var column: Column = Column.new()
		column.setup(index, _font)
		add_child(column)
		column.mouse_entered.connect(func() -> void: _hover(column, true))
		column.mouse_exited.connect(func() -> void: _hover(column, false))
		column.set_art(_make_art.call("", true, false, ART_WIDTH) as Control, false)


## Скрытые карты до переворота не получают ни рисунка лицевой стороны, ни текста навыка.
func reveal(deal: Array[Dictionary], count: int) -> void:
	for index: int in range(_revealed, mini(count, get_child_count())):
		var column: Column = get_child(index) as Column
		var entry: Dictionary = deal[index]
		var closed: bool = bool(entry["closed"])
		var cracked: bool = bool(entry["blot"])
		var skill: String = "" if closed else str(entry["skill"])
		column.set_art(_make_art.call(skill, closed, cracked, ART_WIDTH) as Control, true)
		if cracked:
			column.add_text("Треснута. Не взять.", 14, Color("b9a995"))
		elif closed:
			column.add_text("Закрыта. Только вслепую.", 14, Color("c0b39f"))
		else:
			_add_skill_text(column, skill)
		if not cracked:
			var take: Button = column.set_button("Взять вслепую" if closed else "Взять")
			take.pressed.connect(func() -> void: picked.emit(index))
			take.focus_entered.connect(_refresh_highlight)
			take.focus_exited.connect(_refresh_highlight)
	_revealed = count


func can_pick(index: int) -> bool:
	return index >= 0 and index < get_child_count() and (get_child(index) as Column).take != null


func _hover(column: Column, entered: bool) -> void:
	if entered:
		_hovered = column
	elif _hovered == column:
		_hovered = null
	_refresh_highlight()


func _refresh_highlight() -> void:
	for column: Column in get_children():
		var active: bool = column == _hovered if _hovered != null else column.has_button_focus()
		column.highlight(active)


func _add_skill_text(column: Column, skill: String) -> void:
	var definition: Dictionary = Development.skills.get(skill, {})
	column.add_name(str(definition.get("name", skill)))
	var rank: int = Head.skill_rank(skill)
	var ranks: Array = definition.get("ranks", [])
	if rank < ranks.size():
		column.add_effect("Новый приём", str(ranks[rank]), Color("f0b48f"))
	var each_rank: String = str(definition.get("each_rank", ""))
	if not each_rank.is_empty():
		column.add_effect("С каждой ступенью", each_rank, Color("bccb9f"))


class Column extends VBoxContainer:
	const TEXT_LOW: float = 42.0
	const TEXT_HIGH: float = 196.0
	var take: Button
	var art: Control
	var description: ScrollContainer
	var _text: VBoxContainer
	var _font: Font
	var _footer: Control
	var _number: String
	var _active: bool = false
	var _frame: StyleBoxFlat = StyleBoxFlat.new()


	func setup(index: int, font: Font) -> void:
		_font = font
		custom_minimum_size.x = SkillCards.COLUMN_WIDTH
		mouse_filter = Control.MOUSE_FILTER_PASS
		add_theme_constant_override("separation", 5)
		_frame.set_corner_radius_all(5)
		_frame.set_border_width_all(2)

		_number = str(index + 1)

		description = ScrollContainer.new()
		description.size_flags_vertical = Control.SIZE_EXPAND_FILL
		description.custom_minimum_size.y = TEXT_LOW
		description.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		description.mouse_filter = Control.MOUSE_FILTER_PASS
		description.mouse_force_pass_scroll_events = false
		add_child(description)
		_text = VBoxContainer.new()
		_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_text.add_theme_constant_override("separation", 4)
		description.add_child(_text)
		_text.minimum_size_changed.connect(_fit_description)

		_footer = Control.new()
		_footer.custom_minimum_size.y = SkillCards.BUTTON_HEIGHT
		_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_footer)


	## Описание видно целиком (#514); крутить — только если текст длиннее места на низком экране.
	func _fit_description() -> void:
		description.custom_minimum_size.y = clampf(_text.get_combined_minimum_size().y, TEXT_LOW, TEXT_HIGH)


	func set_art(next: Control, animate: bool) -> void:
		if art != null:
			art.free()
		art = next
		art.custom_minimum_size = Vector2(SkillCards.ART_WIDTH, SkillCards.ART_HEIGHT)
		art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(art)
		move_child(art, 0)
		# Номер — сбоку от карты: над ней он забирал строку у описания.
		var number: Label = Label.new()
		number.name = "number"
		number.text = _number
		number.add_theme_font_override("font", Lettering.TITLE)
		number.add_theme_font_size_override("font_size", 24)
		number.add_theme_color_override("font_color", Color("d9b777"))
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		number.position = Vector2(-26, -2)
		art.add_child(number)
		if animate:
			art.pivot_offset = art.custom_minimum_size / 2.0
			art.scale = Vector2(0.05, 1.0)
			create_tween().tween_property(art, "scale", Vector2.ONE, 0.18)


	func add_name(line: String) -> void:
		add_text(line, Lettering.HEAD, Color("f1d9a4"))
		var label: Label = _text.get_child(-1) as Label
		label.add_theme_font_override("font", Lettering.BOLD)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


	## Что это — цветом, само действие — светлым текстом: читают его.
	func add_effect(lead: String, words: String, color: Color) -> void:
		var line: RichTextLabel = RichTextLabel.new()
		line.bbcode_enabled = true
		line.fit_content = true
		line.scroll_active = false
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_font_override("normal_font", _font)
		line.add_theme_font_size_override("normal_font_size", Lettering.NOTE)
		line.add_theme_color_override("default_color", Color("e9dfca"))
		line.text = "[color=#%s]%s:[/color] %s" % [color.to_html(false), lead, words.replace("[", "[lb]")]
		_text.add_child(line)


	func add_text(line: String, font_size: int, color: Color) -> void:
		var label: Label = Label.new()
		label.text = line
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_override("font", _font)
		label.add_theme_font_size_override("font_size", font_size)
		label.add_theme_color_override("font_color", color)
		_text.add_child(label)


	func set_button(caption: String) -> Button:
		_footer.free()
		take = Button.new()
		take.text = caption
		take.custom_minimum_size.y = SkillCards.BUTTON_HEIGHT
		take.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(take)
		return take


	func has_button_focus() -> bool:
		return take != null and take.has_focus()


	func highlight(active: bool) -> void:
		_active = active
		queue_redraw()


	func _draw() -> void:
		_frame.bg_color = Color("33291f") if _active else Color("211e1b")
		_frame.border_color = Color("e0b571") if _active else Color("45372a")
		draw_style_box(_frame, Rect2(Vector2(-7.0, -4.0), size + Vector2(14.0, 8.0)))
