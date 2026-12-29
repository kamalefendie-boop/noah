class_name PortraitParts
extends RefCounted
## Сборка готовых слоёв на CPU. Вход — рецепт из индексов, выход — обычный портрет 480×600.
const LIMIT: int = 64
const ROOT: String = "res://art/portraits/parts/"
const ORDER: Array[String] = ["face", "age", "mark", "scar", "brow", "hair", "beard", "nose"]
static var _sheets: Dictionary = {}
static var _cache: Dictionary = {}
static var _seed: int = -1


static func sheet_path(part: String) -> String:
	if part.begins_with("original/"):
		return "res://art/portraits/%s/calm.png" % part.get_file()
	return ROOT + part + ".png"


static func read_sheet(part: String, tex: Texture2D) -> Image:
	if not _sheets.has(part) and tex != null:
		var img: Image = tex.get_image()
		if img == null:
			return null
		if img.is_compressed():
			img.decompress()
		img.clear_mipmaps()
		img.convert(Image.FORMAT_RGBA8)
		_sheets[part] = img
	return _sheets.get(part)


static func _sheet(part: String) -> Image:
	if _sheets.has(part):
		return _sheets[part]
	var path := sheet_path(part)
	return read_sheet(part, load(path) as Texture2D) if ResourceLoader.exists(path) else null


static func cached(key: String) -> Texture2D:
	if _seed != Head.playthrough_seed:
		_seed = Head.playthrough_seed
		_cache.clear()
	return _cache.get(key)


static func publish(key: String, image: Image) -> Texture2D:
	# За время подготовки то же лицо мог открыть журнал.
	var ready := cached(key)
	if ready != null or image == null:
		return ready
	if _cache.size() >= LIMIT:
		_cache.erase(_cache.keys()[0])
	_cache[key] = ImageTexture.create_from_image(image)
	return _cache[key]


static func texture(model: String, person: String) -> Texture2D:
	if not PortraitIdentity.catalog().rigs.has(model) or person.is_empty():
		return null
	var key := model + "/" + person
	var ready := cached(key)
	if ready != null:
		return ready
	var result := compose(model, PortraitIdentity.recipe(person, _seed))
	if result != null:
		result.generate_mipmaps()
	return publish(key, result)


static func layers(model: String, choice: Dictionary) -> Array[String]:
	var required: Array[String] = ["original/" + model, model]
	for part: String in ORDER:
		if choice[part] >= 0:
			required.append(part)
			if part in ["beard", "hair"]:
				required.append(part + "_tone")
	return required


static func compose(model: String, choice: Dictionary) -> Image:
	var book := PortraitIdentity.catalog()
	if not book.rigs.has(model):
		return null
	for part: String in layers(model, choice):
		if _sheet(part) == null:
			return null
	return _compose(model, choice, book, _sheets)


static func render(model: String, choice: Dictionary, book: Dictionary, sheets: Dictionary) -> Image:
	var image := _compose(model, choice, book, sheets)
	image.generate_mipmaps()
	return image


## Только переданные данные. Исходные листы доступны лишь для чтения.
static func _compose(model: String, choice: Dictionary, book: Dictionary, sheets: Dictionary) -> Image:
	var sz: int = int(book["size"])
	var face: Image = Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	var parts: Dictionary = book.parts
	var geom: Dictionary = book.sculpt[model]
	var dye: Color = Color(str(parts.color[choice.color]))
	dye = dye.lerp(Color(str(book.pigment.grey)), float(parts.age[choice.age]))
	for part: String in ORDER:
		var i: int = int(choice[part])
		if i < 0:
			continue
		var sheet: Image = sheets[part]
		var cols: int = floori(float(sheet.get_width()) / sz)
		var rect: Rect2i = Rect2i(i % cols * sz, floori(float(i) / cols) * sz, sz, sz)
		if part in ["beard", "hair"]:
			var tone: Image = sheets[part + "_tone"]
			var layer: Image = sheet.get_region(rect)
			_pigment(layer, tone.get_region(rect), dye)
			var shift: Array = geom.get(part + "_offset", [0, 0])
			face.blend_rect(layer, Rect2i(0, 0, sz, sz), Vector2i(int(shift[0]), int(shift[1])))
		elif part in ["mark", "scar"]:
			# Отметины на щеке должны остаться внутри нового контура виска.
			face.blend_rect(sheet, rect, Vector2i(int(book.cheek_blend.mark_dx), 0))
		else:
			face.blend_rect(sheet, rect, Vector2i.ZERO)
	var rig: Array = book.rigs[model]
	var shape: Array = parts.face[choice.face]
	var original: Image = sheets["original/" + model]
	var mask: Image = sheets[model]
	var canvas: Image = original.duplicate()
	var size_px: Vector2i = Vector2i(int(rig[2]), int(rig[3]))
	face.resize(size_px.x, size_px.y, Image.INTERPOLATE_LANCZOS)
	var offset: Vector2i = Vector2i(int(rig[0]), int(rig[1]))
	var depth: float = float(book.beard_depth[choice.beard])
	_print_layer(canvas, face, offset, mask, geom, book.cheek_blend, depth)
	_fit_nose(canvas, offset, size_px, book.nose_profile[choice.nose])
	_fit_neck(canvas, mask, geom.axes, shape, depth, float(choice.age))
	return canvas


## Интенсивность печати берём с местного рисунка. Яркость под шлемом, пятна грязи и
## глубина складок отличаются у каждой модели. Глаза в маске деталей прозрачны.
static func _print_layer(canvas: Image, layer: Image, offset: Vector2i, mask: Image,
		geom: Dictionary, edge: Dictionary, depth: float) -> void:
	var eyes: Array = geom.eyes
	var tone: Array = geom.tone
	var light: Image = canvas.get_region(Rect2i(offset, layer.get_size()))
	light.resize(16, 16, Image.INTERPOLATE_LANCZOS)
	light.resize(layer.get_width(), layer.get_height(), Image.INTERPOLATE_BILINEAR)
	# Висок и прядь остаются с исходного рисунка. Переход на скуле отсчитываем
	# от ближнего глаза. Выше он уходит под шлем, ниже растворяется в бороде.
	var eye_x: int = int(eyes[0]) - offset.x
	var eye_y: int = int(eyes[1]) - offset.y
	# На дальней стороне не печатаем чёрный фон детали поверх шлема.
	var far_edge: float = float(geom.axes[2][4]) - offset.x
	var thickness: float = smoothstep(edge.depth[0], edge.depth[1], depth)
	var jaw_start: float = far_edge - lerpf(edge.far_inset[0], edge.far_inset[1], thickness)
	var jaw_end: float = far_edge + float(edge.overhang)
	for y: int in layer.get_height():
		var row: float = float(y - eye_y)
		var cheek: float = smoothstep(edge.brow_y[0], edge.brow_y[1], row)
		var temple: float = eye_x - lerpf(edge.temple_inset[0], edge.temple_inset[1], cheek)
		var temple_end: float = temple + lerpf(edge.feather[0], edge.feather[1], cheek)
		var fade: float = 1.0 - smoothstep(edge.beard_y[0], edge.beard_y[1], row)
		var jaw: float = smoothstep(edge.far_y[0], edge.far_y[1], row)
		for x: int in layer.get_width():
			var ink: Color = layer.get_pixel(x, y)
			if ink.a < 0.01:
				continue
			var px: Vector2i = offset + Vector2i(x, y)
			var a: float = mask.get_pixelv(px).r * ink.a
			if x < temple_end and fade > 0.0:
				a *= 1.0 - fade * (1.0 - smoothstep(temple, temple_end, x))
			elif x > jaw_start and jaw > 0.0:
				a *= 1.0 - jaw * smoothstep(jaw_start, jaw_end, x)
			if a <= 0.01:
				continue
			var paper: Color = canvas.get_pixelv(px)
			var local: Color = light.get_pixel(x, y)
			var mid: float = local.r
			var density: float = clampf(0.56 + mid * 0.82, 0.52, 1.08)
			var value: float = ink.r * 0.84 + ink.g * 0.16
			var pigment: Color = Color(value * float(tone[0]), value * float(tone[1]), value * float(tone[2]))
			pigment = pigment.lerp(ink, 0.22) * density
			# Кожа под усами и над скулами следует локальному тону конкретного портрета.
			var skin: float = smoothstep(0.20, 0.6, value) * smoothstep(0.12, 0.34, mid)
			var warm: Color = local * (pigment.r / maxf(0.10, mid))
			pigment = pigment.lerp(warm, 0.60 * skin)
			# Сохраняем прерывистый штрих старой печати на скулах и у виска.
			var hatch: float = clampf((paper.r - mid) * 0.26, -0.095, 0.064)
			pigment += Color(hatch, hatch * 0.85, hatch * 0.66, 0)
			pigment.a = 1.0
			canvas.set_pixelv(px, paper.lerp(pigment, a))


## Меняем профиль носа вместе с исходной штриховкой. Граница ниже обоих глаз.
static func _fit_nose(canvas: Image, offset: Vector2i, dims: Vector2i, profile: Array) -> void:
	var half: Vector2i = Vector2i(Vector2(dims) * Vector2(0.167, 0.098))
	var center: Vector2i = offset + Vector2i(Vector2(dims) * Vector2(0.72, 0.47))
	var patch: Image = canvas.get_region(Rect2i(center - half, half * 2))
	for y: int in patch.get_height():
		for x: int in patch.get_width():
			var delta: Vector2 = Vector2(Vector2i(x, y) - half)
			var k: float = 1.0 - smoothstep(0.42, 1.0, (delta / Vector2(half)).length())
			if k <= 0.0:
				continue
			var pos: Vector2 = Vector2(x, y) + delta * (Vector2.ONE - Vector2(float(profile[0]), float(profile[1]))) * k
			var coord: Vector2i = Vector2i(pos).max(Vector2i.ZERO).min(patch.get_size() - Vector2i(2, 2))
			var c: Color = patch.get_pixelv(coord).lerp(patch.get_pixelv(coord + Vector2i.RIGHT), pos.x - coord.x)
			var d: Color = patch.get_pixelv(coord + Vector2i.DOWN).lerp(patch.get_pixelv(coord + Vector2i.ONE), pos.x - coord.x)
			canvas.set_pixelv(center - half + Vector2i(x, y), c.lerp(d, pos.y - coord.y))


## Сечения от скул к воротнику. Внешние точки неподвижны, две внутренние ведут
## контур челюсти и шеи. Изменение длины лица сходит на нет у воротника.
static func _fit_neck(canvas: Image, mask: Image, axes: Array, shape: Array, beard: float, age: float) -> void:
	var src: Image = canvas.duplicate()
	var breadth: float = float(shape[1])
	var length_px: float = float(shape[2])
	var row: PackedFloat32Array = PackedFloat32Array()
	row.resize(8)
	for n: int in range(1, axes.size()):
		var first: Array = axes[n - 1]
		var last: Array = axes[n]
		for y: int in range(int(first[0]), int(last[0])):
			var t: float = inverse_lerp(float(first[0]), float(last[0]), float(y))
			for k: int in range(1, 8):
				row[k] = lerpf(float(first[k]), float(last[k]), t)
			for x: int in range(ceili(row[1]), floori(row[5])):
				var side: bool = x < row[3]
				var dx: float = -breadth * row[6] if side else breadth * row[7]
				var center: float = (row[2] if side else row[4]) + dx
				var start: float = row[1] if side else row[3]
				var end: float = row[3] if side else row[5]
				var weight: float = smoothstep(start, center, x) * (1.0 - smoothstep(center, end, x))
				var sx: float = x - dx * weight
				var sy: float = y - length_px * row[6] * smoothstep(row[1], row[2], x) * (1.0 - smoothstep(row[4], row[5], x))
				var u: int = floori(sx)
				var v: int = floori(sy)
				var above: Color = src.get_pixel(u, v).lerp(src.get_pixel(u + 1, v), sx - u)
				var below: Color = src.get_pixel(u, v + 1).lerp(src.get_pixel(u + 1, v + 1), sx - u)
				var c: Color = above.lerp(below, sy - v)
				var field: Color = mask.get_pixel(u, v)
				var shade: float = field.g * (field.b * (0.18 + beard * 0.026) + age * 0.014)
				c *= 1.0 - shade
				c.a = 1.0
				canvas.set_pixel(x, y, c)


static func _pigment(layer: Image, mask: Image, dye: Color) -> void:
	for y: int in layer.get_height():
		for x: int in layer.get_width():
			var amount: float = mask.get_pixel(x, y).r
			if amount < 0.01:
				continue
			var c: Color = layer.get_pixel(x, y)
			var ink: Color = dye * (0.08 + c.r * 1.35)
			ink.a = c.a
			# Заменяем оттенок, сохраняя тёплый полутон кожи в просветах щетины.
			layer.set_pixel(x, y, c.lerp(ink, amount * 0.69))
