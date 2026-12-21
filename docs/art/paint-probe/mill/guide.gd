extends SceneTree
## Накладываем готовые края на снимок до росписи. У земли восточная граница взята из площади.
func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var dir: String = args[0]
	var plaza: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/paint_probe/plaza.jpg"))
	plaza.convert(Image.FORMAT_RGB8)
	for key: String in args.slice(1):
		var tile: Image = Image.load_from_file(dir.path_join(key+".png"))
		tile.convert(Image.FORMAT_RGB8)
		var kind: String = key.left(-2)
		var pos: Vector2i = Vector2i(int(key[-2]),int(key[-1]))
		var stride: Vector2i = Vector2i(1152 if kind=="bank" else 1344,768)
		for step: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var other: Vector2i = pos+step
			var name: String = dir.path_join(kind+"%d%d-ink.png"%[other.x,other.y])
			if not FileAccess.file_exists(name):
				continue
			var img: Image = Image.load_from_file(name)
			img.convert(Image.FORMAT_RGB8)
			var delta: Vector2i = stride*step
			tile.blit_rect(img,Rect2i((-delta).max(Vector2i.ZERO),tile.get_size()-delta.abs()),delta.max(Vector2i.ZERO))
		if pos.x==1 and kind=="bank":
			tile.blit_rect(plaza,Rect2i(0,pos.y*768,384,1024),Vector2i(1152,0))
		tile.save_png(dir.path_join("guide"+key+".png"))
	quit()
