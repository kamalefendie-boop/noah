extends SceneTree
## Подготовка деталей художником. В игре этот скрипт не запускается.
## godot --headless --script res://scenes/portrait_parts/bake.gd
const ROOT: String = "res://art/portraits/parts/"
var data: Dictionary
var size_px: int
var box: Rect2i
var originals: Dictionary = {}
var faces: Array[Image] = []


func _initialize() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/portrait_parts.json"))
	size_px = int(data["size"])
	box = Rect2i(0, 0, size_px, size_px)
	for d: Array in data.donors:
		var key: String = str(d[0])
		if not originals.has(key):
			originals[key] = Image.load_from_file(ROOT + "source/" + key + ".png")
		var crop: Image = originals[key].get_region(Rect2i(int(d[1]), int(d[2]), int(d[3]), int(d[4])))
		crop.convert(Image.FORMAT_RGBA8)
		crop.resize(size_px, size_px, Image.INTERPOLATE_LANCZOS)
		# Сдвиг по линии глаз и основанию носа, края остаются заполнены.
		var plate: Image = crop.duplicate()
		plate.blit_rect(crop, box, Vector2i(int(d[5]), int(d[6])))
		faces.append(plate)
	for part: String in data.parts:
		if part != "color":
			_strip(part)
	for rig: String in data.rigs:
		_frame(rig, data.rigs[rig])
	quit()


func _save(img: Image, key: String) -> void:
	var err: Error = img.save_png(ProjectSettings.globalize_path(ROOT + key + ".png"))
	if err != OK:
		printerr(key, " ", error_string(err))
		quit(1)


func _blank(w: int, h: int) -> Image:
	return Image.create_empty(w, h, false, Image.FORMAT_RGBA8)


## Мягкая граница по многоугольнику. Маска строится с небольшим разрешением, затем сглаживается.
func _mask(coords: Array, step_px: int, w: int, h: int) -> Image:
	var p: PackedVector2Array = PackedVector2Array()
	for i: int in range(0, coords.size(), 2):
		p.append(Vector2(float(coords[i]), float(coords[i + 1])))
	var mask: Image = Image.create_empty(ceili(float(w) / step_px), ceili(float(h) / step_px), false, Image.FORMAT_L8)
	for y: int in mask.get_height():
		for x: int in mask.get_width():
			var point: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.5)) * Vector2(w, h) / Vector2(mask.get_size())
			if Geometry2D.is_point_in_polygon(point, p):
				mask.set_pixel(x, y, Color.WHITE)
	mask.resize(w, h, Image.INTERPOLATE_BILINEAR)
	return mask


## Маска обрезки по конкретному шлему, кожа шеи и тень челюсти — отдельные каналы.
func _frame(rig: String, desc: Array) -> void:
	var src: Texture2D = load("res://art/portraits/%s/calm.png" % rig)
	var w: int = src.get_width()
	var h: int = src.get_height()
	var geom: Dictionary = data.sculpt[rig]
	var mask: Image = _mask(desc[4], 8, w, h)
	var throat: Image = _mask(geom.throat, 9, w, h)
	var shade: Image = _mask(geom.shade, 20, w, h)
	var map: Image = Image.create_empty(w, h, false, Image.FORMAT_RGB8)
	for y: int in h:
		for x: int in w:
			map.set_pixel(x, y, Color(mask.get_pixel(x,y).r, throat.get_pixel(x,y).r, shade.get_pixel(x,y).r))
	_save(map, rig)


## Веки, зрачки и направление взгляда остаются на авторском портрете.
func _safe_area() -> Image:
	var guard: Image = Image.create_empty(size_px, size_px, false, Image.FORMAT_L8)
	guard.fill(Color.WHITE)
	for eye: Array in data.eye_guards:
		for y: int in size_px:
			for x: int in size_px:
				var delta: Vector2 = Vector2(x - float(eye[0]), y - float(eye[1]))
				var distance: float = (delta / Vector2(float(eye[2]), float(eye[3]))).length()
				var opacity: float = minf(guard.get_pixel(x, y).r, smoothstep(0.93, 1.31, distance))
				guard.set_pixel(x, y, Color(opacity, opacity, opacity))
	return guard


func _strip(part: String) -> void:
	var rows: Array = data.parts[part]
	var columns: int = mini(5, rows.size())
	var height: int = ceili(float(rows.size()) / columns)
	var sheet: Image = _blank(columns * size_px, height * size_px)
	var tint: bool = part in ["hair", "beard"]
	var tone: Image = _blank(sheet.get_width(), sheet.get_height()) if tint else null
	var mask: Image
	var pigment: Dictionary = data.pigment
	var front: Array = pigment.forehead
	var temple: Array = pigment.temple
	var safe: Image = _safe_area() if data.masks.has(part) else null
	var side: Image = _mask(data.sideburn, 12, size_px, size_px)
	if data.masks.has(part):
		mask = _mask(data.masks[part], 9 if part in ["hair","nose"] else 17, size_px, size_px)
	for i: int in rows.size():
		var tile: Image = _blank(size_px, size_px)
		var offset: Vector2i = Vector2i(i % columns, floori(float(i) / columns)) * size_px
		if mask != null:
			var donor: int = int(rows[i][0]) if part == "face" else int(rows[i])
			if donor < 0:
				continue  # Оставить вид этой детали с авторской основы.
			var src: Image = faces[donor]
			var area: Image
			if tint:
				var points: Array = data.facial_hair[i] if part == "beard" else data.masks.hair
				area = _mask(points, 11, size_px, size_px)
			for y: int in size_px:
				for x: int in size_px:
					var a: float = mask.get_pixel(x, y).r * safe.get_pixel(x,y).r
					if part == "hair":
						a *= smoothstep(38, 70, x) * smoothstep(20, 48, y)
					elif part == "face":
						a *= 0.33
					elif part == "nose":
						a *= 0.34
					elif part == "beard":
						a *= smoothstep(42, 85, x) * (1.0 - smoothstep(314, 353, y))
					if a <= 0.0:
						continue
					var c: Color = src.get_pixel(x, y)
					if part == "brow":
						a *= 1.0 - smoothstep(0.33, 0.64, c.r)
					c.a = a
					tile.set_pixel(x, y, c)
					if tint:
						var f: float = area.get_pixel(x, y).r
						if part == "beard" and rows[i] in pigment.sideburns:
							f = maxf(f, side.get_pixel(x, y).r)
						if part == "hair" and (rows[i] in pigment.bare or (x > front[0] and x < front[1] and y > front[2])):
							f = 0.0
						# Красим полутона волос. Контуры, блики и кожа сохраняются.
						if part == "hair" and rows[i] in pigment.curls and x < front[0]:
							f = 1.0
						f *= smoothstep(0.065, 0.24, c.r) * (1.0 - smoothstep(0.60, 0.81, c.r))
						if part == "beard" and rows[i] in pigment.copper and x < temple[0] and y < temple[1]:
							f = maxf(f, side.get_pixel(x, y).r * smoothstep(0.055, 0.13, c.r))
						if part == "beard":
							# Полоса губ, щека и кожа под нижней губой не окрашиваются вместе с волосами.
							var lips: float = (Vector2(x - 264, y - 225) / Vector2(49, 16)).length()
							f *= smoothstep(0.88, 1.29, lips)
							if x > 110 and x < 194 and y < 229:
								f *= smoothstep(188, 229, y)
						tone.set_pixelv(offset + Vector2i(x, y), Color(f, f, f))
		elif part == "age":
			for j: int in int(data.wrinkle_counts[i]):
				_line(tile, data.wrinkles[j], 1.2, 0.38)
		elif part == "scar":
			_line(tile, rows[i], 2.7, 0.85)
		elif part == "mark":
			for dot: Array in rows[i]:
				_dab(tile, Vector2(float(dot[0]), float(dot[1])), float(dot[2]), Color("432116cf"))
		sheet.blit_rect(tile, box, offset)
	_save(sheet, part)
	if tint:
		tone.convert(Image.FORMAT_L8)
		_save(tone, part + "_tone")


func _dab(tile: Image, at: Vector2, radius: float, ink: Color) -> void:
	var r: int = ceili(radius)
	for y: int in range(-r, r + 1):
		for x: int in range(-r, r + 1):
			var pos: Vector2i = Vector2i(at) + Vector2i(x, y)
			var c: Color = ink
			c.a *= clampf(radius - Vector2(pos).distance_to(at), 0.0, 1.0)
			if c.a > tile.get_pixelv(pos).a:
				tile.set_pixelv(pos, c)


func _line(tile: Image, points: Array, width: float, opacity: float) -> void:
	for i: int in range(2, points.size(), 2):
		var a: Vector2 = Vector2(float(points[i - 2]), float(points[i - 1]))
		var b: Vector2 = Vector2(float(points[i]), float(points[i + 1]))
		var n: int = ceili(a.distance_to(b))
		for k: int in n:
			var t: float = float(k) / n
			var pos: Vector2 = a.lerp(b, t)
			var along: float = (i - 2.0 + 2.0 * t) / (points.size() - 2.0)
			var r: float = width * (0.4 + 0.6 * sin(PI * along))
			_dab(tile, pos + Vector2(0, 1.6), r + 0.8, Color(0.20, 0.096, 0.064, opacity))
			_dab(tile, pos - Vector2(0, 0.9), r, Color(0.94, 0.74, 0.57, opacity * 0.84))
