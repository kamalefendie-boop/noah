class_name HoverLine
extends Label
## Предсказание Ноя у кнопки (#337; ревью UX 17.12, N9): строкой сразу по наведению, курсивом, как
## мысль, — не стандартной подсказкой Godot с задержкой. Над кнопкой (ряд действий) или справа от неё
## (меню человека). Только показ.

const Ink = preload("res://scenes/exploration/ink.gd")
const COLOR: Color = Color(0.92, 0.84, 0.66)
const ABOVE: int = 0
const RIGHT: int = 1

var side: int = ABOVE
var _owner: Control
var _shown_for: Control


func _init(at: int = ABOVE) -> void:
	side = at
	top_level = true
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	custom_minimum_size.x = 260
	z_index = 10
	var face: FontVariation = FontVariation.new()
	face.base_font = Ink.font()
	face.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)  # курсив
	add_theme_font_override("font", face)
	add_theme_font_size_override("font_size", 16)
	add_theme_color_override("font_color", COLOR)
	add_theme_constant_override("outline_size", 4)
	add_theme_color_override("font_outline_color", Color.BLACK)


## Привязать строку к кнопке: при наведении — сразу, увёл мышь или кнопка ушла — гаснет.
func bind(c: Control, line: String) -> void:
	if line == "":
		return
	c.set_meta("hover_line", line)
	c.mouse_entered.connect(func() -> void: show_for(c))
	c.mouse_exited.connect(func() -> void: hide_for(c))
	c.tree_exiting.connect(func() -> void: hide_for(c))


func show_for(c: Control) -> void:
	_shown_for = c
	text = "«%s»" % str(c.get_meta("hover_line", ""))
	visible = true
	_place()


func hide_for(c: Control) -> void:
	if _shown_for == c:
		_shown_for = null
		visible = false


## Над какой кнопкой сейчас (для тестов).
func shown_for() -> Control:
	return _shown_for


func _process(_delta: float) -> void:
	if visible and (not is_instance_valid(_shown_for) or not _shown_for.is_visible_in_tree()):
		_shown_for = null
		visible = false
	elif visible:
		_place()


func _place() -> void:
	if not is_instance_valid(_shown_for):
		return
	size = Vector2(custom_minimum_size.x, 0)
	var r: Rect2 = _shown_for.get_global_rect()
	var area: Vector2 = get_viewport_rect().size
	var at: Vector2
	if side == RIGHT:
		horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		at = Vector2(r.end.x + 10, r.get_center().y - size.y * 0.5)
		if at.x + size.x > area.x - 4:
			at.x = r.position.x - size.x - 10
			horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	else:
		horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		at = Vector2(r.get_center().x - size.x * 0.5, r.position.y - size.y - 8)
	at.x = clampf(at.x, 4.0, maxf(4.0, area.x - size.x - 4.0))
	at.y = clampf(at.y, 4.0, maxf(4.0, area.y - size.y - 4.0))
	global_position = at
