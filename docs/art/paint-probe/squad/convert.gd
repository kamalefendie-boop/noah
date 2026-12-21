extends SceneTree

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var dir: String = args[0]
	for file: String in DirAccess.get_files_at(dir):
		var path: String = dir.path_join(file)
		var land: bool = file.begins_with("land")
		var tent: bool = file.begins_with("shell") or file.begins_with("room")
		if not (tent or land):
			continue
		var size: Vector2i = Vector2i(1536,1024) if land else Vector2i(1280,1024)
		if file.ends_with(".png") and not args.has("jpg"):
			var img: Image = Image.load_from_file(path)
			if img.get_size()!=size:
				img.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
			img.convert(Image.FORMAT_RGB8)
			FileAccess.open(path.get_basename()+".rgb",FileAccess.WRITE).store_buffer(img.get_data())
		elif file.ends_with(".out") or file.ends_with(".check"):
			var dims: Vector2i = size
			if land:
				dims = Vector2i(2688,4096) if file=="land_east.out" else Vector2i(3840,1024)
			var buf: PackedByteArray = FileAccess.get_file_as_bytes(path)
			assert(buf.size()==dims.x*dims.y*3)
			var tile: Image = Image.create_from_data(dims.x,dims.y,false,Image.FORMAT_RGB8,buf)
			tile.save_jpg(path+".jpg",.97)
	quit()
