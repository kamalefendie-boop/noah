extends RefCounted
## Оттиски для интерфейса. Векторные формы растеризуем один раз на размер
## оригинала, затем рисуем в нужном масштабе. Рисунок не участвует во вводе.
const GOLD: Color = Color("e7c480")
const PALE: Color = Color("ffe7b2")
const LINE: Color = Color("996e43")
const BLACK: Color = Color("181510")
const IVORY: Color = Color("fff0ce")
const RUBY: Color = Color("812f22")
const FONT: Font = preload("res://fonts/PTSerif-Regular.ttf")
const BOLD: Font = preload("res://fonts/PTSerif-Bold.ttf")
static var _cache: Dictionary = {}


static func _print(key: String, w: int, h: int, shapes: String, native: bool = false) -> Texture2D:
	if not _cache.has(key):
		var svg: String = '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">' % [w, h, w, h]
		var image: Image = Image.new()
		if image.load_svg_from_string(svg + shapes + "</svg>", 3.0) != OK:
			push_error("Не удалось собрать оттиск " + key)
			return null
		if native:
			image.resize(w, h, Image.INTERPOLATE_LANCZOS)
		image.generate_mipmaps()
		_cache[key] = ImageTexture.create_from_image(image)
	return _cache[key]


## Гравированный лист с прорезями вдоль жилки. Мелкие побеги обращены к центру разворота.
static func sprig() -> Texture2D:
	if _cache.has("sprig"):
		return _cache.sprig
	var s: String = '<g fill="#fff" stroke="none"><path d="M2 32 Q41 30 62 20 T138 18 Q103 7 62 22 Q24 36 2 32Z"/>'
	var leaf: String = '<path d="M0 0 Q6 -7 13 -7 Q21 -7 28 -12 Q22 -2 10 -1 L19 -5 L8 -2 L14 -5 L4 -1 L8 -4Z M2 1 Q12 0 28 -12 Q21 -2 14 0 L21 -5 L12 0 L15 -3Z"/>'
	for v: Array in [[4,32,-47,1.1],[13,31,-18,1.1],[26,30,-48,1.0],[36,28,-15,0.8],[53,24,-43,0.87],[65,20,-14,0.83],[89,15,-19,0.66],[103,15,12,0.76],[11,32,37,0.95],[31,30,28,0.92],[47,26,34,0.85],[64,21,36,0.82],[80,17,36,0.78],[102,15,35,0.73]]:
		s += '<g transform="translate(%s %s) rotate(%s) scale(%s)">%s</g>' % [v[0],v[1],v[2],v[3],leaf]
	s += '<path d="M78 18 C93 -8 111 5 102 11 C97 15 92 9 97 8 Q94 12 101 10 C109 5 91 -3 78 18Z M46 26 C62 48 90 41 78 32 C73 28 67 34 73 35 Q71 31 76 33 C86 40 60 45 46 26Z"/>'
	for v: Vector2 in [Vector2(39, 9),Vector2(88, 31),Vector2(119, 8),Vector2(128, 22)]:
		s += '<circle cx="%s" cy="%s" r="1.6"/>' % [v.x, v.y]
	return _print("sprig", 140, 44, s + "</g>")


## Перо с разрывами опахала и тонкими бородками.
static func feather() -> Texture2D:
	if _cache.has("feather"):
		return _cache.feather
	var s: String = '<g fill="#fff"><path d="M3 55 Q16 23 42 2 Q17 29 5 56Z M10 36 Q8 30 16 19 L16 25 Q19 11 41 2 Q24 15 10 36Z M12 37 Q27 18 42 3 Q41 17 34 22 L28 23 L34 24 L25 29 L19 29 L23 31Z"/></g>'
	s += '<path fill="none" stroke="#38251b" stroke-width=".6" d="M17 26l4 -9 M21 21l4 -8 M26 16l3 -6 M21 29l7 -3 M26 23l9 -5 M30 19l7 -5 M35 14l4 -5"/>'
	return _print("feather", 45, 58, s)


## Солнце и глаз повторяют мотив рубашки карты навыка.
static func eye() -> Texture2D:
	if _cache.has("eye"):
		return _cache.eye
	var s: String = '<g fill="#fff">'
	for i: int in 80:
		var length: float = 63.0 + (22.0 if i % 10 == 0 else (10.0 if i % 2 == 0 else 1.0))
		s += '<path transform="translate(90 90) rotate(%s)" d="M-1 51 L0 %s L1 51Z"/>' % [i * 4.5, length]
	s += '</g><g fill="none" stroke="#fff"><circle cx="90" cy="90" r="48"/><circle cx="90" cy="90" r="43" stroke-width="2"/><circle cx="90" cy="90" r="40"/>'
	s += '<path stroke-width="2" d="M53 90Q90 54 127 90Q90 126 53 90Z M59 82Q90 54 121 82"/><path d="M60 99Q90 122 120 99"/><circle cx="90" cy="89" r="16"/>'
	for i: int in 30:
		s += '<path transform="rotate(%s 90 89)" d="M90 75v5"/>' % (i * 12)
	return _print("eye", 180, 180, s + '</g><circle cx="90" cy="89" r="8" fill="#fff"/>')


static func stamp(canvas: CanvasItem, tex: Texture2D, rect: Rect2, tint: Color = GOLD, mirror: bool = false) -> void:
	if mirror:
		rect.size.x *= -1.0
	canvas.draw_texture_rect(tex, rect, false, tint)


static func jewel(canvas: CanvasItem, p: Vector2, r: float, tint: Color = GOLD) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([p + Vector2.UP*r, p + Vector2.RIGHT*r*0.74,
			p + Vector2.DOWN*r, p + Vector2.LEFT*r*0.74]), tint)


static func rule(canvas: CanvasItem, p: Vector2, length: float, tint: Color = GOLD) -> void:
	canvas.draw_line(p, p + Vector2(length, 0), Color(tint, tint.a * 0.6), 1, true)
	for end: Vector2 in [p, p + Vector2(length, 0)]:
		jewel(canvas, end, 3.5, tint)
		var d: Vector2 = Vector2.RIGHT if end == p else Vector2.LEFT
		canvas.draw_line(end + d*6 + Vector2.DOWN*2, end + d*minf(30,length*0.3) + Vector2.DOWN*2, tint, 0.7, true)


## Фигурный срез переплёта, двойная линейка, диагональная штриховка и четыре латунных уголка.
## Края девятичастной рамки сохраняют толщину при растяжении.
static func plate(kind: String = "black", margin: float = 5.0) -> StyleBoxTexture:
	var box: StyleBoxTexture = StyleBoxTexture.new()
	if not _cache.has(kind):
		var colors: Array = {
			"black": ["#332a22","#161412","#987247","#e4bb77"],
			"hover": ["#62422a","#2a201b","#e2aa58","#ffe2a5"],
			"wax": ["#8f3827","#481817","#df9343","#ffdf94"],
			"page": ["#ffebbc","#ddbd86","#8b5a2f","#592b1e"],
			"cover": ["#292421","#151415","#ae8855","#f5cd80"],
			"muted": ["#292624","#171615","#62594b","#a38b67"]}[kind]
		var s: String = '<defs><linearGradient id="paper" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient></defs>' % [colors[0],colors[1]]
		s += '<path fill="url(#paper)" stroke="#100c0a" stroke-width="2" d="M1 8L8 1H88L95 8V40L88 47H8L1 40Z"/>'
		s += '<g fill="none" stroke="%s" stroke-width="1"><path d="M2 9L9 2H87L94 9V39L87 46H9L2 39Z"/>' % colors[2]
		s += '<path stroke-width=".6" d="M5 13Q13 13 13 5H83Q83 13 91 13V35Q83 35 83 43H13Q13 35 5 35Z"/></g>'
		for i: int in range(14, 83, 3):
			s += '<path stroke="%s" stroke-width=".55" d="M%d 4l1 -1 M%d 45l1 -1"/>' % [colors[3],i,i]
		for transform_code: String in ["","translate(96 0) scale(-1 1)","translate(0 48) scale(1 -1)","translate(96 48) scale(-1 -1)"]:
			s += '<path transform="%s" fill="%s" d="M4 10L10 4L9 9Z M2 18L4 13V26Z M12 3L19 4H12Z"/>' % [transform_code,colors[3]]
		_print(kind,96,48,s,true)
	box.texture = _cache[kind]
	box.set_texture_margin_all(14.0)
	box.set_content_margin_all(margin)
	return box


static func button(b: Button, danger: bool = false, font_size: int = 16, margin: float = 5) -> void:
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color("ffb491") if danger else IVORY)
	b.add_theme_color_override("font_hover_color", PALE)
	b.add_theme_color_override("font_pressed_color", PALE)
	b.add_theme_color_override("font_hover_pressed_color", IVORY)
	b.add_theme_color_override("font_disabled_color", Color("b5a58e"))
	b.add_theme_stylebox_override("normal", plate("wax" if danger else "black", margin))
	b.add_theme_stylebox_override("hover", plate("hover", margin))
	b.add_theme_stylebox_override("pressed", plate("wax", margin))
	b.add_theme_stylebox_override("hover_pressed", plate("wax", margin))
	b.add_theme_stylebox_override("disabled", plate("muted", margin))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var skin: StyleBox = b.get_theme_stylebox(state)
		skin.content_margin_left = 11
		skin.content_margin_right = 11
	var focus: StyleBoxFlat = StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = PALE
	focus.set_corner_radius_all(7)
	focus.set_content_margin_all(0)
	b.add_theme_stylebox_override("focus", focus)


## Переплёт и торцы листов лежат за содержимым и не забирают место у прокрутки.
static func binding(book: Control) -> void:
	var r: Rect2 = Rect2(Vector2.ZERO, book.size)
	var paper: Texture2D = UiArt.page_texture()
	if paper != null:
		book.draw_texture_rect_region(paper, r.grow(-4), Rect2(paper.get_size()*0.12, paper.get_size()*0.76),Color("332e30"))
	for inset: int in [4, 8, 11]:
		book.draw_rect(r.grow(-inset), Color("9b7649") if inset != 8 else Color("5d4028"), false, 1.0)
	for side: float in [7.0, book.size.x-7.0]:
		for y: int in range(25,int(book.size.y)-22,7):
			book.draw_line(Vector2(side-2,y),Vector2(side+2,y-3),Color("c797568c"),0.9,true)
	for p: Vector2 in [Vector2(10,10), Vector2(book.size.x-10,10), book.size-Vector2(10,10), Vector2(10,book.size.y-10)]:
		book.draw_circle(p, 8, BLACK, true, -1, true)
		jewel(book, p, 8)
		jewel(book, p, 4, RUBY)
	var center: Vector2 = Vector2(book.size.x*0.5,book.size.y-28)
	stamp(book,sprig(),Rect2(center-Vector2(121,17),Vector2(105,31)),GOLD,true)
	stamp(book,sprig(),Rect2(center+Vector2(16,-17),Vector2(105,31)),GOLD)
	stamp(book,eye(),Rect2(center-Vector2(19,19),Vector2(38,38)),PALE)


static func leaf_page(sheet: Control) -> void:
	var sepia: Color = Color("532c18a8")
	var rect: Rect2 = Rect2(Vector2.ZERO,sheet.size)
	sheet.draw_rect(rect.grow(-4), sepia, false, 1)
	sheet.draw_rect(rect.grow(-7), Color("63371b61"), false, 1)
	for at: Vector2 in [Vector2(7,7),Vector2(7,sheet.size.y-7),sheet.size-Vector2(7,7),Vector2(sheet.size.x-7,7)]:
		jewel(sheet,at,6,Color("702d16"))
	for x: float in [11, sheet.size.x - 11]:
		for y: int in range(18, int(sheet.size.y)-15, 5):
			sheet.draw_line(Vector2(x-2,y+2),Vector2(x+2,y-2),Color("6b451b68"),0.8,true)


static func seal(canvas: Control, center: Vector2, span: float, tint: Color) -> void:
	var side: Vector2 = Vector2(span*0.38,span*0.12)
	stamp(canvas,sprig(),Rect2(center-Vector2(span*0.5,side.y*0.5),side),tint,true)
	stamp(canvas,sprig(),Rect2(center+Vector2(span*0.12,-side.y*0.5),side),tint)
	stamp(canvas,eye(),Rect2(center-Vector2.ONE*span*0.18,Vector2.ONE*span*0.36),tint)
