extends SceneTree

func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var border := Image.create_empty(384,6400,false,Image.FORMAT_RGB8)
	for id: String in ["squad/land_east","convoy/road"]:
		var tex := Image.load_from_file(ProjectSettings.globalize_path("res://assets/paint_probe/"+id+".jpg"))
		tex.convert(Image.FORMAT_RGB8)
		border.blit_rect(tex,Rect2i(tex.get_width()-384,0,384,tex.get_height()),Vector2i(0,3840 if id=="convoy/road" else 0))
	FileAccess.open(dir.path_join("border.rgb"),FileAccess.WRITE).store_buffer(border.get_data())
	for row: int in range(-2,6):
		var id := "land_4_%d"%row
		var cell := Image.load_from_file(dir.path_join(id+".png"))
		cell.convert(Image.FORMAT_RGB8)
		for step: int in [-1,1]:
			var path := dir.path_join("land_4_%d-ink.png"%(row+step))
			if FileAccess.file_exists(path):
				var near := Image.load_from_file(path)
				near.convert(Image.FORMAT_RGB8)
				near.resize(1536,1024)
				cell.blit_rect(near,Rect2i(0,768 if step<0 else 0,1536,256),Vector2i(0,0 if step<0 else 768))
		cell.blit_rect(border,Rect2i(0,(row+2)*768,384,1024),Vector2i.ZERO)
		cell.save_png(dir.path_join("ref"+id+".png"))
	quit()
