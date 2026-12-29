extends SceneTree
## Лист контроля в user://. Применяет тот же код, что и портреты в игре.
## godot --headless --script res://scenes/portrait_parts/preview.gd

func _initialize() -> void:
	_show.call_deferred()


func _show() -> void:
	load("res://tests/kit.gd").reset()
	var identity: Script = load("res://core/portrait_identity.gd")
	var layers: Script = load("res://scenes/portrait_parts/assemble.gd")
	var listing: Array = []
	var sheet: Image = Image.create_empty(1440, 1350, false, Image.FORMAT_RGBA8)
	var strip: Image = Image.create_empty(1440, 600, false, Image.FORMAT_RGBA8)
	var models: Array = ["knight", "spearman", "archer"]
	var four: Image = Image.create_empty(1440, 450, false, Image.FORMAT_RGBA8)
	var comparison: Image = Image.create_empty(1080, 1350, false, Image.FORMAT_RGBA8)
	var detail: Image = Image.create_empty(1500, 1200, false, Image.FORMAT_RGBA8)
	for i: int in range(20):
		var recipe: Dictionary = identity.recipe("review/" + str(i), 712)
		var model: String = str(models[floori(float(i) / 4) % models.size()])
		var face: Image = layers.compose(model, recipe)
		if face == null:
			quit(1)
			return
		listing.append([model, recipe])
		if i < 3:
			strip.blit_rect(face, Rect2i(0, 0, 480, 600), Vector2i(i * 480, 0))
		detail.blit_rect(face, Rect2i(98, 76, 300, 300), Vector2i(i % 5, floori(float(i) / 5)) * 300)
		if i < 12:
			face.resize(360, 450, Image.INTERPOLATE_LANCZOS)
			if i >= 4 and i < 8:
				four.blit_rect(face, Rect2i(0, 0, 360, 450), Vector2i((i - 4) * 360, 0))
			var row: int = floori(float(i) / 4)
			if i % 4 == 0:
				var archive: Image = (load("res://art/portraits/%s/calm.png" % model) as Texture2D).get_image()
				archive.clear_mipmaps()
				archive.convert(Image.FORMAT_RGBA8)
				archive.resize(360, 450, Image.INTERPOLATE_LANCZOS)
				comparison.blit_rect(archive, Rect2i(0, 0, 360, 450), Vector2i(0, row * 450))
			if i % 4 in [1, 2]:
				comparison.blit_rect(face, Rect2i(0, 0, 360, 450), Vector2i(i % 4 * 360, row * 450))
			sheet.blit_rect(face, Rect2i(0, 0, 360, 450), Vector2i(i % 4 * 360, floori(float(i) / 4) * 450))
	var out: String = OS.get_user_data_dir() + "/"
	print(out)
	# Один и тот же исходный человек. На каждом следующем шаге меняется только одна группа.
	var changes: Image = Image.create_empty(1200, 750, false, Image.FORMAT_RGBA8)
	var pick: Dictionary = identity.recipe("layers", 712)
	for part: String in pick:
		pick[part] = 0
	var steps: Array = [["scar",-1], ["hair",3], ["beard",11], ["color",5],
			["brow",5], ["nose",4], ["age",3], ["scar",0]]
	for j: int in steps.size():
		pick[steps[j][0]] = steps[j][1]
		var sample: Image = layers.compose("knight", pick)
		sample.resize(300, 375, Image.INTERPOLATE_LANCZOS)
		changes.blit_rect(sample, Rect2i(0, 0, 300, 375), Vector2i(j % 4 * 300, floori(float(j) / 4) * 375))
	changes.save_png(out + "steps.png")
	four.save_png(out + "spearmen.png")
	comparison.save_png(out + "comparison.png")
	strip.save_png(out + "knights.png")
	detail.save_png(out + "detail.png")
	sheet.save_png(out + "roster.png")
	var file: FileAccess = FileAccess.open(out + "roster.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(listing, "  "))
	file.close()
	quit()
