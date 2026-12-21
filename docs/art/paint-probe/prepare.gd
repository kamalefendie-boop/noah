extends SceneTree
const DIR: String = "res://assets/paint_probe/"
func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var root_dir: String = args[0]
	if not root_dir.ends_with("/"):
		root_dir+="/"
	if "save" in args:
		var file: FileAccess = FileAccess.open(root_dir+"land.rgb",FileAccess.READ)
		var tex: Image = Image.create_from_data(7296,4864,false,Image.FORMAT_RGB8,file.get_buffer(file.get_length()))
		tex.save_jpg(DIR+"east.jpg",.968)
		quit()
		return
	for name: String in DirAccess.get_files_at(root_dir):
		if not name.ends_with(".png"):
			continue
		var img: Image = Image.load_from_file(root_dir+name)
		if name.begins_with("floor") or name=="short.png":
			img.convert(Image.FORMAT_RGB8)
			var file: FileAccess = FileAccess.open(root_dir+name.get_basename()+".rgb",FileAccess.WRITE)
			file.store_buffer(img.get_data())
			continue
		if not name.ends_with("-ink.png"):
			continue
		img.resize(1280,1024,Image.INTERPOLATE_LANCZOS)
		var key: String = name.trim_suffix("-ink.png")
		if key!="inside":
			var base: Image = Image.load_from_file(root_dir+key+".png")
			_align(img,base,key,root_dir)
		img.save_png(DIR+key+".png")
	for id: String in ["cart_3","cheval_2"]:
		var pic: Image = Image.load_from_file("res://docs/art/paint-probe/"+id+".png")
		pic.fix_alpha_edges()
		pic.save_png(DIR+id+".png")
	quit()


func _bg(c: Color) -> bool:
	return c.g8>92 and c.r8<c.g8+1 and c.b8>85


func _align(img: Image,base: Image,key: String,dir: String) -> void:
	img.convert(Image.FORMAT_RGBA8)
	var overlay: Image = img.duplicate()
	var offsets: PackedInt32Array = []
	offsets.resize(11)
	var outside: int = 0
	var inside: int = 0
	for y: int in 1024:
		for x: int in 1280:
			var empty: bool = _bg(base.get_pixel(x,y))
			var painted: bool = not _bg(img.get_pixel(x,y))
			if empty==painted:
				var other: Image = base if empty else img
				var best: int = 100
				for j: int in range(-9,10):
					for i: int in range(-9,10):
						if i*i+j*j<best and not _bg(other.get_pixel(x+i,y+j)):
							best = i*i+j*j
				offsets[ceili(sqrt(best))]+=1
				if best>36:
					if empty:
						outside+=1
					else:
						inside+=1
					overlay.set_pixel(x,y,Color.RED)
			if empty:
				img.set_pixel(x,y,Color(0,0,0,0))
				continue
			var edge: bool = _bg(base.get_pixel(x+1,y)) or _bg(base.get_pixel(x-1,y)) or _bg(base.get_pixel(x,y+1)) or _bg(base.get_pixel(x,y-1))
			if edge:
				overlay.set_pixel(x,y,Color.CYAN)
			if edge or not painted or img.get_pixel(x,y).g8>img.get_pixel(x,y).r8:
				img.set_pixel(x,y,Color("1b110a"))
	print(key," distances ",offsets," >6 out/in ",outside,"/",inside)
	overlay.save_png(dir+key+"-edge.png")
	img.fix_alpha_edges()
