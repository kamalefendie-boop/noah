extends RefCounted
## Палитра и оправа интерфейса исследования.

const Print = preload("res://scenes/engraving.gd")
const GOLD: Color = Color("e6bf79")
const PAPER: Color = Color("ffefd1")
const RISK: Color = Color("ffa082")
const INK: Color = Color("171713")


## Шрифт для чтения — файлом из проекта (#348, scenes/lettering.gd): у всех игроков одинаковый.
static func font() -> Font:
	return Lettering.TEXT


static func panel(fill: Color, edge: Color, margin: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_content_margin_all(margin)
	return box


static func style(b: Button, risk: bool = false) -> void:
	Print.button(b, risk)


static func line(parent: Node, text: String, pixels: int, color: Color = PAPER) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color("080704"))
	label.add_theme_constant_override("shadow_outline_size", 3)
	parent.add_child(label)
	return label
