extends RefCounted
## Палитра и оправа интерфейса исследования.

const GOLD: Color = Color("e6bf79")
const PAPER: Color = Color("ffefd1")
const RISK: Color = Color("ffa082")
const INK: Color = Color("171713")


static func font() -> SystemFont:
	var face: SystemFont = SystemFont.new()
	face.font_names = PackedStringArray(["Georgia", "Cambria", "PT Serif", "Liberation Serif", "DejaVu Serif"])
	return face


static func panel(fill: Color, edge: Color, margin: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_content_margin_all(margin)
	return box


static func style(b: Button, risk: bool = false) -> void:
	var gold: Color = RISK if risk else GOLD
	b.add_theme_color_override("font_color", RISK if risk else PAPER)
	b.add_theme_color_override("font_hover_color", gold)
	b.add_theme_color_override("font_pressed_color", gold)
	b.add_theme_stylebox_override("normal", panel(Color("151511ee"), Color("675639"), 6))
	b.add_theme_stylebox_override("hover", panel(Color("382f20"), gold, 6))
	b.add_theme_stylebox_override("pressed", panel(INK, gold, 6))
	b.add_theme_font_size_override("font_size", 16)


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
