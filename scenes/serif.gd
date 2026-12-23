class_name Serif
extends RefCounted
## Шрифт с засечками интерфейса (вынесено из hud.gd, #198): строка-надпись нужной ширины, наклонный
## вариант («рукой Ноя») и жирный (тяжёлая смерть в списке). Без состояния.


## Надпись с переносом по словам: шрифт, размер, цвет, ширина.
static func label(font: Font, text: String, font_size: int, color: Color, width: float = 760.0) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size = Vector2(width, 0)
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l
