class_name InventoryLine
extends Control
## Нижняя строка между портретом и краем экрана. Ширина каждой части зависит
## только от окна. Длинные названия целиком видны при наведении.

var body: Label
var items: Label
var modes: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = 132.0
	offset_right = -14.0
	offset_top = -48.0
	offset_bottom = -25.0
	body = _slot(0.0, 0.33, HORIZONTAL_ALIGNMENT_LEFT)
	body.resized.connect(_fit_body)
	items = _slot(0.33, 0.74, HORIZONTAL_ALIGNMENT_CENTER)
	modes = _slot(0.74, 1.0, HORIZONTAL_ALIGNMENT_RIGHT)


func _slot(start: float, end: float, alignment: HorizontalAlignment) -> Label:
	var label: Label = Label.new()
	label.anchor_left = start
	label.anchor_right = end
	label.anchor_bottom = 1.0
	label.offset_left = 4.0
	label.offset_right = -4.0
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(label)
	return label


func refresh(wounds: String, throwing: String) -> void:
	var signs: Array[String] = ["Раны: " + wounds]
	for icon: String in [Body.hunger_icon(), Body.sleep_icon()]:
		if not icon.is_empty():
			signs.append(icon)
	if WorldState.noah_poison > 0:
		signs.append("яд")
	var tired: String = Combat.noah_tired_icon()
	if tired != "":
		signs.append(tired)
	var full: String = "  ".join(signs)
	if full != body.tooltip_text:
		body.tooltip_text = full
		_fit_body()

	var hands: String = str(WorldState.items["hands"])
	var pockets: Array[String] = []
	for item: Variant in WorldState.items["pockets"]:
		pockets.append(ArcData.item_name(str(item)))
	_set_line(items, "Руки: %s  ·  Карманы: %s  ·  Ножи: %d" % [
			ArcData.item_name(hands) if hands != "" else "—",
			", ".join(pockets) if not pockets.is_empty() else "—", int(WorldState.items["knives"])])

	var active: Array[String] = []
	if WorldState.sneak:
		active.append("крадётся")
	if Clock.speed > 1:
		active.append("x%d" % Clock.speed)
	if WorldState.hidden:
		active.append("в укрытии")
	if WorldState.follow != "":
		active.append("следит: " + ArcData.npc_name(WorldState.follow))
	if WorldState.busy_action != "":
		active.append("занят: " + Actions.label_of(WorldState.busy_action))
	if throwing != "":
		active.append(throwing)
	_set_line(modes, " · ".join(active))


func _fit_body() -> void:
	var line: String = body.tooltip_text
	var width: float = body.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT,
			-1, body.get_theme_font_size("font_size")).x
	if width > body.size.x:
		if Body.hungry():
			line = line.replace(Body.hunger_icon(), "◔")
		if not Body.sleep_icon().is_empty():
			var sleep: String = "☾☾" if Body.tiredness() == Body.COLLAPSING else "☾"
			line = line.replace(Body.sleep_icon(), "спит" if Body.asleep() else sleep)
	body.text = line


func _set_line(label: Label, line: String) -> void:
	label.text = line
	label.tooltip_text = line
