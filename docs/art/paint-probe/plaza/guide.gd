extends SceneTree
## Накладываем четверть уже готового кадра на соседний снимок до отрисовки.
func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var dir: String = args[0]
	for cell: String in args.slice(1):
		var tile: Image = Image.load_from_file(dir.path_join("soil"+cell+".png"))
		tile.convert(Image.FORMAT_RGB8)
		var pos: Vector2i = Vector2i(int(cell[0]),int(cell[1]))
		for step: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var next: Vector2i = pos+step
			var file: String = dir.path_join("soil%d%d-ink.png" % [next.x,next.y])
			if not FileAccess.file_exists(file):
				continue
			var other: Image = Image.load_from_file(file)
			other.convert(Image.FORMAT_RGB8)
			var delta: Vector2i = step*Vector2i(1152,768)
			var src: Vector2i = (-delta).max(Vector2i.ZERO)
			tile.blit_rect(other,Rect2i(src,tile.get_size()-delta.abs()),delta.max(Vector2i.ZERO))
		tile.save_png(dir.path_join("guide"+cell+".png"))
	quit()
