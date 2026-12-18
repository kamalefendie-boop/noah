class_name UiArt
extends RefCounted
## Значки и иконки интерфейса (#109): тушь 256×256 в art/ui/glyphs, вещи в art/ui/items, лист журнала.
## Что каким значком показывать и размеры — data/ui_icons.json. Нет файла — null, остаётся слово.
## Только показ: мир значков не видит.

const GLYPH_PATH: String = "res://art/ui/glyphs/glyph_%s.png"
const ITEM_PATH: String = "res://art/ui/items/item_%s.png"
const PAGE_PATH: String = "res://art/ui/journal_page.png"
const DATA: String = "res://data/ui_icons.json"

## Общие данные, не арки: читаются один раз (значки спрашивают каждый кадр).
static var _data: Dictionary = {}
static var _tex: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var d: Variant = ArcData.load_json(DATA)
		_data = d if d is Dictionary else {}
	return _data


static func _load(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]


static func glyph_texture(code: String) -> Texture2D:
	return _load(GLYPH_PATH % code) if code != "" else null


## Иконка вещи по коду из items.json (ui_icons.json → items переводит код в имя картинки).
static func item_texture(item: String) -> Texture2D:
	if item == "":
		return null
	return _load(ITEM_PATH % str((data().get("items", {}) as Dictionary).get(item, item)))


static func page_texture() -> Texture2D:
	return _load(PAGE_PATH)


## Размер значка в пикселях (ui_icons.json → size: world, items, memory, tabs).
static func px(kind: String) -> int:
	return int((data().get("size", {}) as Dictionary).get(kind, 24))


## Значок по разделу ui_icons.json (states, intents, memory, tabs): код → имя значка, "" — нет.
static func glyph_for(section: String, key: String) -> String:
	return str((data().get(section, {}) as Dictionary).get(key, ""))


## Значок по разделу — сразу текстура (null — нет записи или файла).
static func glyph_of(section: String, key: String) -> Texture2D:
	return glyph_texture(glyph_for(section, key))


## Вещь строкой BBCode для RichTextLabel: иконка вместо слова, если она есть.
static func item_bbcode(item: String) -> String:
	var tex: Texture2D = item_texture(item)
	if tex == null:
		return ArcData.item_name(item)
	return "[img=%dx%d]%s[/img]" % [px("items"), px("items"), tex.resource_path]


## Проверка данных: каждый значок в ui_icons.json — существующий файл.
static func check(errors: Array[String]) -> void:
	var d: Dictionary = data()
	for section: String in ["states", "intents", "memory", "tabs"]:
		var map: Dictionary = d.get(section, {})
		for k: Variant in map:
			if not ResourceLoader.exists(GLYPH_PATH % str(map[k])):
				errors.append("ui_icons.json: %s.%s — нет картинки %s" % [section, k, GLYPH_PATH % str(map[k])])
	if not ResourceLoader.exists(GLYPH_PATH % str(d.get("fresh", ""))):
		errors.append("ui_icons.json: fresh — нет значка «%s»" % d.get("fresh", ""))
	var items: Dictionary = d.get("items", {})
	for k: Variant in items:
		if not ResourceLoader.exists(ITEM_PATH % str(items[k])):
			errors.append("ui_icons.json: items.%s — нет картинки %s" % [k, ITEM_PATH % str(items[k])])
	for kind: String in ["world", "items", "memory", "tabs"]:
		if int((d.get("size", {}) as Dictionary).get(kind, 0)) <= 0:
			errors.append("ui_icons.json: size.%s — нужен размер в пикселях" % kind)


## Иконки вещей слева в надписи (слово остаётся рядом, #109).
static func set_label_icons(label: Label, items: Array[String]) -> void:
	var textures: Array[Texture2D] = []
	for it: String in items:
		var tex: Texture2D = item_texture(it)
		if tex != null:
			textures.append(tex)
	set_label_textures(label, textures, px("items"), true)


## Картинки слева в надписи: дети-TextureRect и отступ текста. left — с картинками текст влево.
## Повторный вызов с теми же картинками ничего не пересоздаёт.
static func set_label_textures(label: Label, textures: Array[Texture2D], size: int, left: bool) -> void:
	var key: String = "#" + ",".join(textures.map(func(t: Texture2D) -> String: return str(t.get_instance_id())))
	if str(label.get_meta("ui_icons", "")) == key:
		return
	label.set_meta("ui_icons", key)
	for ch: Node in label.get_children():
		if ch.has_meta("ui_icon"):
			label.remove_child(ch)
			ch.queue_free()
	var base: StyleBox = label.get_theme_stylebox("normal")
	var margin: StyleBox = base.duplicate() if base != null and label.has_theme_stylebox_override("normal") \
			else StyleBoxEmpty.new()
	if not label.has_meta("ui_margin"):
		label.set_meta("ui_margin", margin.content_margin_left)
	margin.content_margin_left = float(label.get_meta("ui_margin")) + textures.size() * (size + 3)
	label.add_theme_stylebox_override("normal", margin)
	if left:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if not textures.is_empty() \
				else HORIZONTAL_ALIGNMENT_CENTER
	for i: int in range(textures.size()):
		var icon: TextureRect = TextureRect.new()
		icon.set_meta("ui_icon", true)
		icon.texture = textures[i]
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.anchor_top = 0.5
		icon.anchor_bottom = 0.5
		icon.offset_left = float(label.get_meta("ui_margin")) + i * (size + 3)
		icon.offset_right = icon.offset_left + size
		icon.offset_top = -size * 0.5
		icon.offset_bottom = size * 0.5
		label.add_child(icon)


## Значок тушью светлым: чёрная тушь с прозрачностью → белая (цвет задаёт modulate). Для тёмного
## фона (вкладки журнала). Без графики картинки нет — отдаётся исходник.
static func light_glyph(code: String) -> Texture2D:
	var key: String = "light:" + code
	if _tex.has(key):
		return _tex[key]
	var src: Texture2D = glyph_texture(code)
	var out: Texture2D = src
	var img: Image = src.get_image() if src != null else null
	if img != null and not img.is_empty():
		img = img.duplicate()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		for y: int in range(img.get_height()):
			for x: int in range(img.get_width()):
				img.set_pixel(x, y, Color(1, 1, 1, img.get_pixel(x, y).a))
		img.generate_mipmaps()
		out = ImageTexture.create_from_image(img)
	_tex[key] = out
	return out
