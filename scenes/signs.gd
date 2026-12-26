class_name UiSigns
extends RefCounted
## Знаки вместо слов (#548): белый рисунок, цвет даёт тот, кто рисует. Значки туши (art/ui/glyphs) и
## вещи (art/ui/items) уже в проекте, недостающее — контуром здесь. Слова к знаку — по Alt и подсказкой.

const GOLD: Color = Color("ffdc86")
const PALE: Color = Color("f0dfb4")
const RED: Color = Color("ff8a6a")
const BLOOD: Color = Color("d8452f")
const JADE: Color = Color("9ee5da")
## Вещи нарисованы тёмными: на тёмной плашке чуть светлее.
const THING: Color = Color(1.5, 1.45, 1.4)
const DIM: Color = Color("f0dfb455")
const INK: Color = Color("1c140ee6")
const RIM: Color = Color("b98d4c")

## Что показано значком туши.
const GLYPHS: Dictionary[String, String] = {
	"death": "danger", "strike": "intent_strike", "shoot": "intent_shoot", "walk": "intent_move",
	"watch": "fact", "note": "new_knowledge", "free": "angry", "sleepy": "asleep", "poison": "danger", "grab": "intent_grab",
}
const SHAPES: Dictionary[String, String] = {
	"leg": '<path d="M11 2h8l-1 13q0 4 4 6l6 3v5H10q-2-7 0-13z"/>',
	"aim": '<circle cx="16" cy="16" r="9" fill="none" stroke-width="2.8"/><circle cx="16" cy="16" r="2.4"/><path d="M16 2v8M16 22v8M2 16h8M22 16h8" fill="none" stroke-width="2.8" stroke-linecap="round"/>',
	"right_click": '<rect x="7" y="3" width="18" height="26" rx="9" fill="none" stroke-width="2.4"/><path d="M16 3h1q8 0 8 9v2h-9z"/>',
	"glass": '<path d="M7 3h18M7 29h18M9 3c0 8 5 9 5 13s-5 5-5 13h14c0-8-5-9-5-13s5-5 5-13" fill="none" stroke-width="2.4" stroke-linecap="round"/><path d="M12 27q4-7 8 0zM12 9h8l-4 5z"/>',
	"flag": '<path d="M8 3v26" fill="none" stroke-width="3" stroke-linecap="round"/><path d="M9 5h17l-5 6 5 6H9z"/>',
	"loop": '<path d="M25 10A11 11 0 1 0 27 18" fill="none" stroke-width="3.4" stroke-linecap="round"/><path d="M28 3v10H18z"/>',
	"noon": '<circle cx="16" cy="16" r="6.5"/><path d="M16 2v5M16 25v5M2 16h5M25 16h5M6 6l3.5 3.5M22.500 22.500L26 26M26 6l-3.500 3.500M9.500 22.500L6 26" fill="none" stroke-width="2.6" stroke-linecap="round"/>',
	"morning": '<path d="M7 24a9 9 0 0 1 18 0z"/><path d="M2 24h28M16 5v7M12.500 8.500L16 5l3.500 3.500M5 13l3 3M27 13l-3 3" fill="none" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>',
	"evening": '<path d="M7 24a9 9 0 0 1 18 0z"/><path d="M2 24h28M16 5v7M12.500 8.500L16 12l3.500-3.500M5 13l3 3M27 13l-3 3" fill="none" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>',
	"night": '<path d="M21 4a13 13 0 1 0 7 17A11 11 0 0 1 21 4z"/>',
	"deep_night": '<path d="M17 7a11 11 0 1 0 8 15A10 10 0 0 1 17 7z"/><path d="M25 3l1.300 3.200L29.500 7.500l-3.200 1.300L25 12l-1.300-3.200-3.200-1.300 3.200-1.300z"/>',
	"forbidden": '<circle cx="16" cy="16" r="11.500" fill="none" stroke-width="3.400"/><path d="M8 24L24 8" fill="none" stroke-width="3.400"/>',
	"flame": '<path d="M17 2q1 7 6 11 4 4 3 9-2 8-10 8T6 22q0-5 4-8 1 4 3 5 1-9 4-17z"/>',
	"cloud": '<path d="M8 26a6 6 0 0 1-1-12 8 8 0 0 1 15-3 7 7 0 0 1 3 15z"/>',
	"fall": '<path d="M3 27h26M6 23l9-3 4-8 7 2M12 13l7-1M21 8a3 3 0 1 0 .1 0" fill="none" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>',
	"end": '<path d="M5 6l11 10L5 26zM17 6l11 10-11 10z"/>',
	"drop": '<path d="M16 2c5 9 9 12 9 18a9 9 0 0 1-18 0c0-6 4-9 9-18z"/>',
	"shield": '<path d="M16 2l11 4v9c0 8-6 12-11 15C11 27 5 23 5 15V6z"/>',
	"open": '<path d="M14 3L5 6v9c0 8 5 11 8 13l2-8-4-5 4-4zM18 3l9 3v9c0 8-5 11-8 13l-1-7 4-6-5-4z"/>',
	"push": '<path d="M3 16h16M13 9l7 7-7 7M27 4v24" fill="none" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>',
	"hand": '<path d="M9 17V8q2-3 4 0v6-10q2-3 4 0v10-8q2-3 4 0v10-5q2-3 4 0v9q-1 9-9 9-6 0-9-7l-4-7q2-3 6 2z"/>',
	"pocket": '<path d="M7 7h18l3 19q-12 5-24 0z" fill="none" stroke-width="2.6" stroke-linejoin="round"/><path d="M8 13q8 5 16 0" fill="none" stroke-width="2.6" stroke-linecap="round"/>',
	"exit": '<path d="M4 4h12v4H8v16h8v4H4zM14 13h8V7l8 9-8 9v-6h-8z"/>',
	"hide": '<path d="M3 13q13 12 26 0M7 18l-3 5M13 20l-1 6M19 20l1 6M25 18l3 5" fill="none" stroke-width="2.8" stroke-linecap="round"/>',
	"unseen": '<path d="M3 16q13-14 26 0-13 14-26 0z" fill="none" stroke-width="2.6"/><circle cx="16" cy="16" r="4"/><path d="M5 27L27 5" fill="none" stroke-width="3.2" stroke-linecap="round"/>',
	"far": '<path d="M3 16h26M9 9l-6 7 6 7M23 9l6 7-6 7" fill="none" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>',
	"wall": '<path d="M3 7h26v5H3zM3 14h11v5H3zM17 14h12v5H17zM3 21h19v5H3zM25 21h4v5h-4z"/>',
	"friend": '<path d="M16 28C5 20 3 14 4 10c2-6 9-6 12-1 3-5 10-5 12 1 1 4-1 10-12 18z"/>',
	"miss": '<path d="M7 7l18 18M25 7L7 25" fill="none" stroke-width="3.4" stroke-linecap="round"/>',
	"oil": '<path d="M4 22q0-5 7-6-2-5 4-7 7-1 6 6 8 1 8 7-3 6-13 6T4 22z"/>',
	"action": '<path d="M16 3l13 13-13 13L3 16z"/>',
	"action_spent": '<path d="M16 4l12 12-12 12L4 16z" fill="none" stroke-width="2.8" stroke-linejoin="round"/>',
	"then": '<path d="M11 6l10 10-10 10" fill="none" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>',
	"retreat": '<path d="M14 6L4 16l10 10M27 6L17 16l10 10" fill="none" stroke-width="3.8" stroke-linecap="round" stroke-linejoin="round"/>',
	"breath": '<path d="M4 10h15q5 0 5-4t-5-3M4 16h21q4 1 3 5t-6 3M4 22h11q4 1 3 4t-5 2" fill="none" stroke-width="2.8" stroke-linecap="round"/>',
	"food": '<path d="M4 14h24q-1 12-12 12T4 14zM10 10q-2-3 0-6M16 10q-2-3 0-6M22 10q-2-3 0-6" stroke-width="2.2" stroke-linecap="round" fill-rule="evenodd"/>',
	"take": '<path d="M16 3v14M9 11l7 7 7-7" fill="none" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/><path d="M4 22v6h24v-6" fill="none" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>',
	"swap": '<path d="M5 11h20l-5-6M27 21H7l5 6" fill="none" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>',
}
## Отказ знаком: почему по цели или клетке сейчас нельзя. Слова — те же, что по Alt.
const WHY: Dictionary[String, String] = {
	"Цель вне поля зрения": "unseen", "Цели уже нет": "unseen", "Союзник": "friend", "Ноя держат": "grab",
	"Действие потрачено": "action_spent", "Второй удар — только по открытому": "action_spent", "Нет предмета для броска": "hand", "Слишком далеко": "far",
	"Не достать": "far", "Путь перекрыт": "wall", "Готового добивают вблизи": "far",
	"Нож не возьмёт": "shield", "Туда не пройти": "wall", "Занято": "wall", "Туда не дойти": "wall",
	"Подойди вплотную": "far", "Крупный: спереди не сдвинуть": "shield", "Не подойти для удара": "wall", "Шагов не осталось": "walk",
}
## Что случилось с бойцом — знаком над ним. Слова нет здесь — остаётся словом.
## Кровь и искры уже видны в точке удара. Не показываем над ними ни значок, ни текст.
const EVENTS: Dictionary[String, Array] = {
	"ранен": ["drop", Color.TRANSPARENT], "убит": ["death", RED],
	"броня": ["shield", Color.TRANSPARENT], "не берёт": ["shield", Color.TRANSPARENT],
	"отскочил": ["shield", Color.TRANSPARENT], "мимо": ["miss", PALE],
	"обернулся": ["open", JADE], "без сил": ["breath", GOLD],
	"отдышался": ["breath", JADE], "отступил": ["retreat", PALE],
	"хватает": ["grab", RED], "вырвался": ["free", JADE], "прикрыл": ["shield", JADE],
	"открыт": ["open", JADE], "увернулся": ["miss", JADE],
}
const SIDE: int = 96
static var _cache: Dictionary[String, Texture2D] = {}


## Белый знак по имени. Нет такого — null.
static func tex(name: String) -> Texture2D:
	if not _cache.has(name):
		_cache[name] = _outline(name) if SHAPES.has(name) else _whitened(UiArt.glyph_texture(str(GLYPHS.get(name, ""))))
	return _cache[name]


static func _outline(name: String) -> Texture2D:
	var image: Image = Image.new()
	var svg: String = '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32"><g fill="#fff" stroke="#fff" stroke-width="0">%s</g></svg>' % SHAPES[name]
	if image.load_svg_from_string(svg, float(SIDE) / 32.0) != OK:
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## Тушь нарисована чёрным: для тёмного фона нужен белый силуэт с той же прозрачностью.
static func _whitened(source: Texture2D) -> Texture2D:
	var image: Image = source.get_image() if source != null else null
	if image == null or image.is_empty():
		return source
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(SIDE, SIDE, Image.INTERPOLATE_LANCZOS)
	var bytes: PackedByteArray = image.get_data()
	for i: int in range(0, bytes.size(), 4):
		bytes[i] = 255
		bytes[i + 1] = 255
		bytes[i + 2] = 255
	image = Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGBA8, bytes)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func why(text: String) -> String:
	return "walk" if text.begins_with("Далеко: ") else str(WHY.get(text, ""))


static func draw(canvas: CanvasItem, name: String, at: Vector2, side: float, color: Color) -> void:
	var t: Texture2D = tex(name)
	if t != null:
		canvas.draw_texture_rect(t, Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, color)


## Знак на поле: тёмный кружок, чтобы читался и на траве, и на песке.
static func stamp(canvas: CanvasItem, name: String, at: Vector2, side: float, color: Color) -> void:
	canvas.draw_circle(at, side * 0.72, INK, true, -1, true)
	canvas.draw_arc(at, side * 0.72, 0, TAU, 32, color, maxf(1.4, side * 0.07), true)
	draw(canvas, name, at, side, color)


## Короткая стрелка по полю: кто куда бьёт, уходит, отлетает.
static func arrow(canvas: CanvasItem, from: Vector2, to: Vector2, tint: Color) -> void:
	var dir: Vector2 = from.direction_to(to)
	var end: Vector2 = to - dir * 12.0
	canvas.draw_line(from + dir * 14.0, end, INK, 6.0, true)
	canvas.draw_line(from + dir * 14.0, end, tint, 3.0, true)
	canvas.draw_colored_polygon(PackedVector2Array([to - dir * 2.0, end + dir.orthogonal() * 7.0, end - dir.orthogonal() * 7.0]), tint)


## Клавиша. Пробел — скобкой, как на клавиатуре.
static func cap(key: String, pixels: int = 13) -> Label:
	var label: Label = Label.new()
	label.name = "Key"
	label.text = "␣" if key == "Space" else key
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.add_theme_font_override("font", Lettering.BOLD)
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", Color("1c140e"))
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color("ecdfc0")
	box.set_corner_radius_all(3)
	box.content_margin_left = 5
	box.content_margin_right = 5
	label.add_theme_stylebox_override("normal", box)
	return label


## Клавиша в правом нижнем углу кнопки.
static func key_cap(button: Control, key: String) -> Label:
	var label: Label = cap(key)
	label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	label.offset_left = 0
	label.offset_right = 5
	label.offset_top = -13
	label.offset_bottom = 6
	button.add_child(label)
	return label


static func slot_box(edge: Color, fill: Color = INK, width: int = 2) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_content_margin_all(5)
	box.shadow_color = Color("0a0705a0")
	box.shadow_size = 3
	return box


## Квадратная кнопка со знаком: рамка говорит о состоянии, слова — в подсказке.
static func square(button: Button, icon: Texture2D, side: float) -> void:
	button.text = ""
	button.icon = icon
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 0)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		button.add_theme_color_override("icon_%s_color" % state, PALE)
	button.add_theme_color_override("icon_disabled_color", Color(PALE, 0.3))
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2.ONE * side
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_stylebox_override("normal", slot_box(Color("8c6b3c")))
	button.add_theme_stylebox_override("hover", slot_box(GOLD, Color("3a2918f0")))
	button.add_theme_stylebox_override("pressed", slot_box(GOLD, Color("51371ff0")))
	button.add_theme_stylebox_override("hover_pressed", slot_box(GOLD, Color("51371ff0")))
	button.add_theme_stylebox_override("disabled", slot_box(Color("5a4630")))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


## Включённый режим (крадётся): рамка и заливка светлее, пока не выключат.
static func press(button: Button, on: bool) -> void:
	button.add_theme_stylebox_override("normal", slot_box(JADE, Color("17312bf0")) if on else slot_box(Color("8c6b3c")))
	button.add_theme_color_override("icon_normal_color", JADE if on else PALE)


## Строка знаков над целью: чем › что будет. Каждый — {tex, color, side}; раны цели — {life: [было, снимет, всего]}.
class Row extends Control:
	const GAP: float = 5.0
	var items: Array[Dictionary] = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func show_items(list: Array[Dictionary]) -> void:
		visible = not list.is_empty()
		if list == items:
			return
		items = list
		var w: float = 0.0
		for it: Dictionary in items:
			w += _width(it) + GAP
		custom_minimum_size = Vector2(maxf(0.0, w - GAP), 30)
		queue_redraw()

	func names() -> Array[String]:
		var out: Array[String] = []
		for it: Dictionary in items:
			out.append(str(it.get("sign", "life")))
		return out

	func _width(it: Dictionary) -> float:
		return 17.0 * int(it["life"][2]) if it.has("life") else float(it["side"])

	func _process(_delta: float) -> void:
		if is_visible_in_tree() and items.any(func(it: Dictionary) -> bool: return it.has("life") and int(it["life"][1]) > 0):
			queue_redraw()

	func _draw() -> void:
		var x: float = (size.x - custom_minimum_size.x) * 0.5
		var y: float = size.y * 0.5
		for it: Dictionary in items:
			var w: float = _width(it)
			if it.has("life"):
				_draw_life(x, y, it["life"])
			elif it.get("tex") != null:
				draw_texture_rect(it["tex"], Rect2(x, y - w * 0.5, w, w), false, it["color"])
			x += w + GAP

	## Целые раны — каплями, те, что снимет этот удар, мигают и перечёркнуты.
	func _draw_life(x: float, y: float, life: Array) -> void:
		var left: int = int(life[2]) - int(life[0])
		var beat: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) / 130.0)
		for i: int in int(life[2]):
			var at: Vector2 = Vector2(x + 17.0 * i + 8.5, y)
			if i < left - int(life[1]):
				UiSigns.draw(self, "drop", at, 20, BLOOD)
			elif i < left:
				UiSigns.draw(self, "drop", at, 20, Color("7d2018").lerp(RED, beat))
				draw_line(at + Vector2(-7, 8), at + Vector2(7, -8), Color.WHITE, 2.0, true)
			else:
				UiSigns.draw(self, "drop", at, 20, Color("f0dfb42e"))


static func item(name: String, color: Color = PALE, side: float = 26.0) -> Dictionary:
	return {"sign": name, "tex": tex(name), "color": color, "side": side}


## Картинка вещи в строке знаков; нет картинки — рука.
static func thing(id: String) -> Dictionary:
	var t: Texture2D = UiArt.item_texture(id)
	return {"sign": "item:" + id, "tex": t, "color": THING, "side": 32.0} if t != null else item("hand")
