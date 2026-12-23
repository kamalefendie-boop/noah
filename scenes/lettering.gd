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
