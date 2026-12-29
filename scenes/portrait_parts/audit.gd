extends SceneTree
## Контактные листы и проверка сочетаний. Все пары вариантов в пределах каждой модели,
## все тройки волос, бровей и носа. Проверяем охват по факту, включая пустые отметины.
const AXES: Array[String] = ["hair","brow","nose","beard","face","color","age","scar","mark"]
const TILE: int = 136


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	load("res://tests/kit.gd").reset()
	var layers: Script = load("res://scenes/portrait_parts/assemble.gd")
	var data: Dictionary = load("res://core/portrait_identity.gd").catalog()
	var out: String = OS.get_user_data_dir() + "/"
	var log_file: FileAccess = FileAccess.open(out + "audit.jsonl", FileAccess.WRITE)
	var total: int = 0
	var faults: int = 0
	for model: String in data.rigs:
		var book: Dictionary = {}
		var reference: Image = (load("res://art/portraits/%s/calm.png" % model) as Texture2D).get_image()
		reference.clear_mipmaps()
		reference.convert(Image.FORMAT_RGBA8)
		var eyes: Array = data.sculpt[model].eyes
		var area: Rect2i = Rect2i(int(eyes[0]) - 111, int(eyes[1]) - 71, 248, 248)
		var sets: Array[Image] = []
		for n: int in 2:
			sets.append(Image.create_empty(TILE * 15, TILE * 12, false, Image.FORMAT_RGBA8))
		for h: int in 12:
			for j: int in 30:
				var k: int = floori(float(j) / 6)
				var row: Array = [h, j % 6, k, (h+j)%15, (h+2*j+k)%8, (h+2*j+k)%7, (h+j+2*k)%4, (h+j*4)%11-1, (h+j*2)%9-1]
				var choice: Dictionary = {}
				for a: int in AXES.size():
					choice[AXES[a]] = row[a]
					for b: int in a:
						book[Vector4i(a, b, row[a], row[b])] = true
				var face: Image = layers.compose(model, choice)
				var ok: bool = face != null and face.get_size() == reference.get_size() and face.detect_alpha() == Image.ALPHA_NONE
				for e: int in [0,2]:
					var guard: Rect2i = Rect2i(int(eyes[e]) - 7, int(eyes[e + 1]) - 3, 14, 7)
					ok = ok and face.get_region(guard).get_data() == reference.get_region(guard).get_data()
				var edge: Rect2i = Rect2i(0, 380, 480, 220)
				ok = ok and face.get_region(edge).get_data() == reference.get_region(edge).get_data()
				var page: int = floori(float(j) / 15)
				if not ok:
					faults += 1
				log_file.store_line(JSON.stringify([model, page, h, choice.beard, ok, choice]))
				var portrait: Image = face.get_region(area)
				portrait.resize(TILE, TILE, Image.INTERPOLATE_LANCZOS)
				sets[page].blit_rect(portrait, Rect2i(0, 0, TILE, TILE), Vector2i(choice.beard, h) * TILE)
				total += 1
			log_file.flush()
			print(model, " ", h + 1, "/12, errors ", faults)
		var expected: int = 0
		for a: int in AXES.size():
			for b: int in a:
				expected += _count(data, AXES[a]) * _count(data, AXES[b])
		if expected != book.size():
			faults += 1
		print(model, " pairs ", book.size(), "/", expected)
		for page: int in sets.size():
			if sets[page].save_png(out + model + str(page) + ".png") != OK:
				faults += 1
			sets[page].resize(1200, 960, Image.INTERPOLATE_LANCZOS)
			sets[page].save_png(out + model + str(page) + "-small.png")
	log_file.close()
	print("CHECKED ", total, ", ERRORS ", faults)
	quit(0 if faults == 0 else 1)


func _count(data: Dictionary, key: String) -> int:
	return data.parts[key].size() + int(data.chance.has(key))
