class_name Lettering
extends RefCounted
## Шрифты игры по ролям. Больше нигде файлов шрифтов не называть.
## Файлы собирает tools/build_fonts.py: одинаковый рост строчных, цифры в рост заглавных, знаки ✦ и ●.

## Всё, что читают: реплики, записи, кнопки, подсказки.
const TEXT: Font = preload("res://fonts/text.ttf")
## Имена, подзаголовки, важное в строке.
const BOLD: Font = preload("res://fonts/bold.ttf")
## Голос Ноя: мысли, пометки, чувства собеседника.
const ITALIC: Font = preload("res://fonts/italic.ttf")
## Крупно и редко: название игры, имя в разговоре, заголовок экрана. Мельче TITLE_FROM — BOLD.
const TITLE: Font = preload("res://fonts/title.ttf")
const TITLE_FROM: int = 24

## Ступени размера. Соседние надписи — либо одной ступени, либо через одну: разница должна быть видна.
const NOTE: int = 14
const SMALL: int = 16
const BODY: int = 18
const HEAD: int = 21
const NAME: int = 30
const SCREEN: int = 42
const LOGO: int = 76


static var _caption: FontVariation = null


## Мелкая подпись заглавными («ПОРУЧЕНИЕ») — разрядкой шрифта, а не пробелами между буквами:
## пробелы рвут слово при чтении с экрана и поиске.
static func caption() -> Font:
	if _caption == null:
		_caption = FontVariation.new()
		_caption.base_font = BOLD
		_caption.spacing_glyph = 2
	return _caption


## Заголовок экрана: крупно, посередине.
static func title(text: String, pixels: int = NAME, color: Color = Color("f1d9a4")) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", TITLE)
	l.add_theme_font_size_override("font_size", pixels)
	l.add_theme_color_override("font_color", color)
	return l


## Пустая страница журнала: голос Ноя, курсивом посередине.
static func empty_page(text: String, color: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(240, 260)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_override("font", ITALIC)
	l.add_theme_font_size_override("font_size", Settings.reading_size(HEAD))
	l.add_theme_color_override("font_color", color)
	return l
