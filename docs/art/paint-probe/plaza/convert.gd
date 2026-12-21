extends SceneTree

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var dir: String = args[0]
	for name: String in DirAccess.get_files_at(dir):
		var path: String = dir.path_join(name)
		if name.ends_with(".png") and (name.begins_with("props") or name.ends_with("-ink.png")):
			var img: Image = Image.load_from_file(path)
			if img.get_size()!=Vector2i(1536,1024):
				img.resize(1536,1024,Image.INTERPOLATE_LANCZOS)
			img.convert(Image.FORMAT_RGB8)
			var file: FileAccess = FileAccess.open(path.get_basename()+".rgb",FileAccess.WRITE)
			file.store_buffer(img.get_data())
		if name.ends_with(".rgba"):
			var file: FileAccess = FileAccess.open(path,FileAccess.READ)
			var img: Image = Image.create_from_data(1536,1024,false,Image.FORMAT_RGBA8,file.get_buffer(file.get_length()))
			img.fix_alpha_edges()
			img.save_png(path.get_basename()+".png")
		if name=="plaza.rgb":
			var file: FileAccess = FileAccess.open(path,FileAccess.READ)
			var img: Image = Image.create_from_data(3840,2560,false,Image.FORMAT_RGB8,file.get_buffer(file.get_length()))
			img.save_jpg(dir.path_join("plaza.jpg"),.975)
	quit()
