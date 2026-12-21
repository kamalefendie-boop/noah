extends SceneTree
## Готовые края площади и соседних квадратов служат ориентиром перед рисованием.
const STEP: Vector2i = Vector2i(1152,768)
const FRAME: Vector2i = Vector2i(1536,1024)

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var dir: String = args[0]
	var plaza: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/paint_probe/plaza.jpg"))
	plaza.convert(Image.FORMAT_RGB8)
	FileAccess.open(dir.path_join("plaza.rgb"),FileAccess.WRITE).store_buffer(plaza.get_data())
	var bank: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/paint_probe/bank.jpg"))
	bank.convert(Image.FORMAT_RGB8)
	FileAccess.open(dir.path_join("bank.rgb"),FileAccess.WRITE).store_buffer(bank.get_data())
	var north: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/paint_probe/squad/land_north.jpg"))
	north.convert(Image.FORMAT_RGB8)
	FileAccess.open(dir.path_join("northband.rgb"),FileAccess.WRITE).store_buffer(north.get_data())
	for key: String in args.slice(1):
		var id: PackedStringArray = key.split("_")
		var pos: Vector2i = Vector2i(int(id[1]),int(id[2]))
		var tile: Image = Image.load_from_file(dir.path_join(key+".png"))
		tile.convert(Image.FORMAT_RGB8)
		for step: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var other: Vector2i = pos+step
			var file: String = dir.path_join("land_%d_%d-ink.png"%[other.x,other.y])
			if not FileAccess.file_exists(file):
				continue
			var art: Image = Image.load_from_file(file)
			art.convert(Image.FORMAT_RGB8)
			if art.get_size()!=FRAME:
				art.resize(FRAME.x,FRAME.y,Image.INTERPOLATE_LANCZOS)
			var delta: Vector2i = step*STEP
			tile.blit_rect(art,Rect2i((-delta).max(Vector2i.ZERO),FRAME-delta.abs()),delta.max(Vector2i.ZERO))
		for neighbor: Image in [bank,north]:
			var first := Vector2i(-3,-1) if neighbor==bank else Vector2i(-1,-2)
			var panel := Rect2i((pos-first)*STEP,FRAME)
			var clip := panel.intersection(Rect2i(Vector2i.ZERO,neighbor.get_size()))
			if clip.has_area():
				tile.blit_rect(neighbor,clip,clip.position-panel.position)
		tile.save_png(dir.path_join("guide"+key+".png"))
	quit()
