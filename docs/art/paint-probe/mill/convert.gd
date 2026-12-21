extends SceneTree

func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	for file: String in DirAccess.get_files_at(dir):
		var target: String = dir.path_join(file)
		if file.ends_with(".png") and not OS.get_cmdline_user_args().has("jpg") and not file.begins_with("guide") and not file.contains(","):
			var img: Image = Image.load_from_file(target)
			var size: Vector2i = Vector2i(1728,1152) if file.begins_with("kitchen") else Vector2i(1536,1024)
			if img.get_size()!=size:
				img.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
			img.convert(Image.FORMAT_RGB8)
			FileAccess.open(target.get_basename()+".rgb",FileAccess.WRITE).store_buffer(img.get_data())
		if file.ends_with(".check") and OS.get_cmdline_user_args().has("jpg"):
			var size: Vector2i = Vector2i(1728,1152) if file.begins_with("kitchen") else Vector2i(1536,1024)
			var overlay: Image = Image.create_from_data(size.x,size.y,false,Image.FORMAT_RGB8,FileAccess.get_file_as_bytes(target))
			overlay.save_jpg(target+".jpg",.96)
		if file.ends_with(".out") and OS.get_cmdline_user_args().has("jpg"):
			var dims: Vector2i = Vector2i(2880,2560)
			if file.begins_with("kitchen"):
				dims = Vector2i(1728,1152)
			if file.begins_with("mill_drive"):
				dims = Vector2i(1536,1024)
			if file.begins_with("bank"):
				dims = Vector2i(3072,2560)
			var data: PackedByteArray = FileAccess.get_file_as_bytes(target)
			assert(data.size()==dims.x*dims.y*3)
			var sheet: Image = Image.create_from_data(dims.x,dims.y,false,Image.FORMAT_RGB8,data)
			sheet.save_jpg(target.get_basename()+".jpg",.975)
	var plaza: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/paint_probe/plaza.jpg"))
	plaza.convert(Image.FORMAT_RGB8)
	FileAccess.open(dir.path_join("edge.rgb"),FileAccess.WRITE).store_buffer(plaza.get_region(Rect2i(0,0,384,2560)).get_data())
	FileAccess.open(dir.path_join("plaza.rgb"),FileAccess.WRITE).store_buffer(plaza.get_region(Rect2i(0,0,768,2560)).get_data())
	quit()
