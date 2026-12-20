extends SceneTree

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var dir: String = args[0]
	for file: String in DirAccess.get_files_at(dir):
		var path: String = dir.path_join(file)
		if args.has("fringe") and not file.begins_with("fringe") and not file.begins_with("grove") and not file.begins_with("ridge"):
			continue
		if args.has("wagons") and not file.begins_with("cart_") and not file.begins_with("convoy_tent_1.") and not file.begins_with("convoy_tent_1-"):
			continue
		var tent: bool = file.begins_with("convoy_") or file.begins_with("drivers_") or file.begins_with("cart_")
		var size: Vector2i = Vector2i(1280,1024) if tent else Vector2i(1536,1024)
		if file.ends_with(".png") and not args.has("jpg"):
			var img: Image = Image.load_from_file(path)
			if img.get_size()!=size:
				img.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
			img.convert(Image.FORMAT_RGB8)
			FileAccess.open(path.get_basename()+".rgb",FileAccess.WRITE).store_buffer(img.get_data())
		elif args.has("jpg") and (file.ends_with(".out") or file.ends_with(".check")):
			var dims: Vector2i = size
			if file=="road.out":
				dims = Vector2i(3840,1792)
			elif file=="ridge.out" or file=="woodland.out":
				dims = Vector2i(3840,1024)
			elif file=="land_horst.out":
				dims = Vector2i(4096,1792)
			elif file=="ford.out":
				dims = Vector2i(2688,1792)
			elif file.begins_with("land_south") or file.begins_with("land_north"):
				dims = Vector2i(3840,1024)
			elif file.begins_with("land_east"):
				dims = Vector2i(2688,4096)
			var buf: PackedByteArray = FileAccess.get_file_as_bytes(path)
			if buf.size()!=dims.x*dims.y*3:
				push_error("Не совпал размер "+file)
				quit(1)
				return
			var tile: Image = Image.create_from_data(dims.x,dims.y,false,Image.FORMAT_RGB8,buf)
			tile.save_jpg(path+".jpg",.97)
	quit()
