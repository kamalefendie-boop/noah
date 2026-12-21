extends SceneTree
const FILES := {"roof":"mill_shell","kitchen":"kitchen_shell","sivy":"convoy/sivy_tent",
	"room":"convoy/sivy_tent_in","horst":"horst/outside","verge":"ford/verge"}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var dir := args[0]
	for key: String in FILES:
		var file := dir.path_join(key)
		var src := "res://docs/art/paint-probe/author/source/"+key+".png"
		if !FileAccess.file_exists(src):
			continue
		var art := Image.load_from_file(src)
		var base := Image.load_from_file(file+".png") if key!="roof" else Image.create(2880,2560,false,Image.FORMAT_RGB8)
		if key=="roof":
			for j: int in 3:
				for i: int in 2:
					var plate := Image.load_from_file(dir.path_join("mill%d%d.png"%[i,j]))
					plate.convert(Image.FORMAT_RGB8)
					base.blit_rect(plate,Rect2i(0,0,1536,1024),Vector2i(i*1344,j*768))
		var size := base.get_size()
		if args.has("jpg"):
			for ext: String in [".out",".check"]:
				if !FileAccess.file_exists(file+ext):
					continue
				var img := Image.create_from_data(size.x,size.y,false,Image.FORMAT_RGB8,FileAccess.get_file_as_bytes(file+ext))
				if ext==".check":
					img.save_jpg(file+".check.jpg",.94)
				else:
					var result := img.save_jpg("res://assets/paint_probe/"+FILES[key]+".jpg",.97 if key=="verge" else .977)
					assert(result==OK)
			continue
		print(key," ",art.get_size()," -> ",size)
		if art.get_size()!=size:
			art.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
		_write(file,base)
		_write(file+"-ink",art)
		if key in ["roof","kitchen"]:
			_write(file+"-old",Image.load_from_file(dir.path_join(FILES[key]+".jpg")))
	quit()


func _write(file: String,img: Image) -> void:
	img.convert(Image.FORMAT_RGB8)
	FileAccess.open(file+".rgb",FileAccess.WRITE).store_buffer(img.get_data())
